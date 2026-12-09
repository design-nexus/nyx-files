// SPDX-License-Identifier: MIT
#include "AppIcons.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QIcon>
#include <QMimeDatabase>
#include <QPainter>
#include <QProcess>
#include <QQmlEngine>
#include <QRegularExpression>
#include <QSettings>
#include <QStandardPaths>
#include <QUrl>

namespace {
const QString PortalService = QStringLiteral("org.freedesktop.portal.Desktop");
const QString PortalPath = QStringLiteral("/org/freedesktop/portal/desktop");
const QString PortalSettings = QStringLiteral("org.freedesktop.portal.Settings");
const QString InterfaceGroup = QStringLiteral("org.gnome.desktop.interface");
const QString IconThemeKey = QStringLiteral("icon-theme");

/// Folder icon names that describe a state, not a folder's purpose.
const QStringList StateFolders = {QStringLiteral("open"),    QStringLiteral("drag-accept"), QStringLiteral("remote"),
                                  QStringLiteral("saved-search"), QStringLiteral("visiting"), QStringLiteral("recent")};

/// What a variant from the portal holds, unwrapped (it may come as a variant in a variant).
QString unwrapped(QVariant value) {
    while (value.canConvert<QDBusVariant>() && value.userType() == qMetaTypeId<QDBusVariant>()) {
        value = value.value<QDBusVariant>().variant();
    }
    return value.toString();
}

QString fromPortal() {
    QDBusMessage call = QDBusMessage::createMethodCall(PortalService, PortalPath, PortalSettings, QStringLiteral("ReadOne"));
    call << InterfaceGroup << IconThemeKey;
    const QDBusMessage reply = QDBusConnection::sessionBus().call(call, QDBus::Block, 1500);
    if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty()) {
        return {};
    }
    return unwrapped(reply.arguments().first());
}

QString fromProgram(const QString &program, const QStringList &arguments) {
    if (QStandardPaths::findExecutable(program).isEmpty()) {
        return {};
    }
    QProcess process;
    process.start(program, arguments);
    if (!process.waitForFinished(1500) || process.exitCode() != 0) {
        return {};
    }
    return QString::fromUtf8(process.readAllStandardOutput()).trimmed().remove(u'\'');
}

QString fromGtkSettings() {
    for (const char *gtk : {"/gtk-4.0/settings.ini", "/gtk-3.0/settings.ini"}) {
        const QString path = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QLatin1String(gtk);
        if (QFile::exists(path)) {
            const QString theme = QSettings(path, QSettings::IniFormat).value(QStringLiteral("Settings/gtk-icon-theme-name")).toString();
            if (!theme.isEmpty()) {
                return theme;
            }
        }
    }
    return {};
}

bool installed(const QString &theme) {
    for (const QString &dir : QIcon::themeSearchPaths()) {
        if (QFile::exists(dir + u'/' + theme + QStringLiteral("/index.theme"))) {
            return true;
        }
    }
    return false;
}

/// The XDG Public folder, which QStandardPaths doesn't know: from user-dirs.dirs.
QString publicFolder() {
    QFile file(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/user-dirs.dirs"));
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }
    static const QRegularExpression line(QStringLiteral(R"re(^XDG_PUBLICSHARE_DIR="(.*)"$)re"));
    for (const QString &text : QString::fromUtf8(file.readAll()).split(u'\n')) {
        const auto match = line.match(text.trimmed());
        if (match.hasMatch()) {
            QString path = match.captured(1);
            path.replace(QStringLiteral("$HOME"), QDir::homePath());
            return QDir::cleanPath(path) == QDir::homePath() ? QString() : QDir::cleanPath(path);
        }
    }
    return {};
}

QString specialFolder(const QString &path) {
    const QString clean = QDir::cleanPath(path);
    if (clean == QDir::homePath()) {
        return QStringLiteral("user-home");
    }
    static const QList<QPair<QStandardPaths::StandardLocation, QString>> special = {
        {QStandardPaths::DesktopLocation, QStringLiteral("user-desktop")},
        {QStandardPaths::DocumentsLocation, QStringLiteral("folder-documents")},
        {QStandardPaths::DownloadLocation, QStringLiteral("folder-download")},
        {QStandardPaths::MusicLocation, QStringLiteral("folder-music")},
        {QStandardPaths::PicturesLocation, QStringLiteral("folder-pictures")},
        {QStandardPaths::MoviesLocation, QStringLiteral("folder-videos")},
        {QStandardPaths::TemplatesLocation, QStringLiteral("folder-templates")},
    };
    for (const auto &[location, icon] : special) {
        const QString dir = QStandardPaths::writableLocation(location);
        // A location XDG leaves unset is Home itself.
        if (!dir.isEmpty() && dir != QDir::homePath() && QDir::cleanPath(dir) == clean) {
            return icon;
        }
    }
    static const QString publicDir = publicFolder();
    if (!publicDir.isEmpty() && publicDir == clean) {
        return QStringLiteral("folder-publicshare");
    }
    return {};
}

/// The symbolic glyph standing in for a folder icon the theme has no symbolic form of.
QString symbolicFallback(const QString &base) {
    static const QHash<QString, QStringList> fallbacks = {
        {QStringLiteral("folder-screenshots"), {QStringLiteral("camera-photo-symbolic"), QStringLiteral("folder-pictures-symbolic")}},
        {QStringLiteral("folder-code"), {QStringLiteral("folder-projects-symbolic"), QStringLiteral("applications-development-symbolic")}},
        {QStringLiteral("folder-development"), {QStringLiteral("folder-projects-symbolic")}},
        {QStringLiteral("folder-git"), {QStringLiteral("folder-projects-symbolic")}},
        {QStringLiteral("folder-books"), {QStringLiteral("accessories-dictionary-symbolic"), QStringLiteral("folder-documents-symbolic")}},
        {QStringLiteral("folder-backup"), {QStringLiteral("document-save-symbolic"), QStringLiteral("drive-harddisk-symbolic")}},
        {QStringLiteral("folder-backups"), {QStringLiteral("document-save-symbolic"), QStringLiteral("drive-harddisk-symbolic")}},
        {QStringLiteral("folder-audio"), {QStringLiteral("folder-music-symbolic")}},
        {QStringLiteral("folder-images"), {QStringLiteral("folder-pictures-symbolic")}},
        {QStringLiteral("folder-photos"), {QStringLiteral("folder-pictures-symbolic")}},
        {QStringLiteral("folder-movies"), {QStringLiteral("folder-videos-symbolic")}},
        {QStringLiteral("folder-public"), {QStringLiteral("folder-publicshare-symbolic")}},
        {QStringLiteral("folder-downloads"), {QStringLiteral("folder-download-symbolic")}},
    };
    for (const QString &name : fallbacks.value(base)) {
        if (QIcon::hasThemeIcon(name)) {
            return name;
        }
    }
    return {};
}
} // namespace

QPixmap AppIconProvider::requestPixmap(const QString &id, QSize *size, const QSize &requestedSize) {
    const QSize wanted = requestedSize.isValid() && !requestedSize.isEmpty() ? requestedSize : QSize(32, 32);
    const QString decoded = QUrl::fromPercentEncoding(id.toUtf8());
    // A path is a picture; else "<name>" or "<name>/<rrggbb>" (a query only asks again).
    QString name = decoded.section(u'?', 0, 0);
    QColor colour;
    if (!name.startsWith(u'/')) {
        const int slash = name.lastIndexOf(u'/');
        if (slash > 0) {
            colour = QColor(u'#' + name.mid(slash + 1));
            name = name.left(slash);
        }
    }
    QIcon icon = name.startsWith(u'/') ? QIcon(name) : QIcon::fromTheme(name);
    if (icon.isNull() && m_programs) {
        icon = QIcon::fromTheme(QStringLiteral("application-x-executable"));
    }
    QPixmap pixmap = icon.isNull() ? QPixmap() : icon.pixmap(wanted);
    if (!pixmap.isNull() && pixmap.size() != wanted) {
        pixmap = pixmap.scaled(wanted, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    }
    if (!pixmap.isNull() && colour.isValid()) {
        QPainter painter(&pixmap);
        painter.setCompositionMode(QPainter::CompositionMode_SourceIn);
        painter.fillRect(pixmap.rect(), colour);
    }
    if (size) {
        *size = pixmap.size();
    }
    return pixmap;
}

void AppIconProvider::useDesktopTheme() {
    IconTheme::shared().follow();
}

IconTheme &IconTheme::shared() {
    static IconTheme *theme = new IconTheme;
    return *theme;
}

void IconTheme::registerType() {
    qmlRegisterSingletonType<IconTheme>("NyxFiles.System", 1, 0, "IconTheme", [](QQmlEngine *engine, QJSEngine *) {
        engine->setObjectOwnership(&shared(), QQmlEngine::CppOwnership);
        return &shared();
    });
}

void IconTheme::follow() {
    if (m_following) {
        return;
    }
    m_following = true;
    // Without a platform theme Qt looks only in its resources: the freedesktop places, as GTK does.
    QStringList paths = QIcon::themeSearchPaths();
    const QStringList standard = {QDir::homePath() + QStringLiteral("/.icons")};
    for (const QString &dir : standard + QStandardPaths::locateAll(QStandardPaths::GenericDataLocation, QStringLiteral("icons"),
                                                                     QStandardPaths::LocateDirectory)) {
        if (!paths.contains(dir) && QFileInfo(dir).isDir()) {
            paths.append(dir);
        }
    }
    QIcon::setThemeSearchPaths(paths);
    QString theme = fromPortal();
    if (theme.isEmpty()) {
        theme = fromProgram(QStringLiteral("dconf"), {QStringLiteral("read"), QStringLiteral("/org/gnome/desktop/interface/icon-theme")});
    }
    if (theme.isEmpty()) {
        theme = fromGtkSettings();
    }
    if (theme.isEmpty()) {
        theme = fromProgram(QStringLiteral("gsettings"), {QStringLiteral("get"), InterfaceGroup, IconThemeKey});
    }
    if (theme.isEmpty() && installed(QStringLiteral("Umbra"))) {
        theme = QStringLiteral("Umbra");
    }
    QIcon::setFallbackThemeName(QStringLiteral("hicolor"));
    use(theme);
    QDBusConnection::sessionBus().connect(PortalService, PortalPath, PortalSettings, QStringLiteral("SettingChanged"), this,
                                          SLOT(settingChanged(QString, QString, QDBusVariant)));
}

void IconTheme::settingChanged(const QString &group, const QString &key, const QDBusVariant &value) {
    if (group == InterfaceGroup && key == IconThemeKey) {
        use(unwrapped(value.variant()));
    }
}

void IconTheme::use(const QString &theme) {
    if (theme.isEmpty() || theme == QIcon::themeName()) {
        return;
    }
    QIcon::setThemeName(theme);
    ++m_generation;
    emit changed();
}

QString IconTheme::name() const {
    return QIcon::themeName();
}

bool IconTheme::has(const QString &icon) const {
    return QIcon::hasThemeIcon(icon);
}

QString IconTheme::forItem(const QString &path, bool folder, bool symbolic) const {
    if (folder) {
        return folderIcon(path, symbolic);
    }
    const QString icon = fileIcon(path.section(u'/', -1));
    return symbolic ? QStringLiteral("text-x-generic-symbolic") : icon;
}

QString IconTheme::folderIcon(const QString &path, bool symbolic) {
    QString base;
    const QString special = specialFolder(path);
    if (!special.isEmpty() && QIcon::hasThemeIcon(special)) {
        base = special;
    } else {
        QString named = path.section(u'/', -1);
        while (named.startsWith(u'.')) {
            named.remove(0, 1);
        }
        named = named.toLower().replace(u' ', u'-').replace(u'_', u'-');
        if (!named.isEmpty() && !StateFolders.contains(named) && QIcon::hasThemeIcon(QStringLiteral("folder-") + named)) {
            base = QStringLiteral("folder-") + named;
        } else if (!special.isEmpty()) {
            base = special;
        } else {
            base = QStringLiteral("folder");
        }
    }
    if (!symbolic) {
        return base;
    }
    if (QIcon::hasThemeIcon(base + QStringLiteral("-symbolic"))) {
        return base + QStringLiteral("-symbolic");
    }
    const QString glyph = symbolicFallback(base);
    return glyph.isEmpty() ? QStringLiteral("folder-symbolic") : glyph;
}

QString IconTheme::fileIcon(const QString &name) {
    static QMimeDatabase mimes;
    const QMimeType type = mimes.mimeTypeForFile(name, QMimeDatabase::MatchExtension);
    for (const QString &icon : {type.iconName(), type.genericIconName()}) {
        if (!icon.isEmpty() && QIcon::hasThemeIcon(icon)) {
            return icon;
        }
    }
    return QStringLiteral("text-x-generic");
}
