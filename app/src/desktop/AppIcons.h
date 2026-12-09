// SPDX-License-Identifier: MIT
#pragma once

#include <QDBusVariant>
#include <QObject>
#include <QQuickImageProvider>

/// Icons from the desktop's icon theme (Umbra in the suite).
/// - `image://appicon/<name>`: a program's icon, by the name its entry gives or a picture's path,
///   else a generic program's.
/// - `image://icon/<name>[/<rrggbb>]`: any theme icon; with a colour, a symbolic icon drawn in it
///   (as GTK recolours them). Nothing when the theme lacks it, so a caller can fall back.
class AppIconProvider : public QQuickImageProvider {
public:
    explicit AppIconProvider(bool programs = true) : QQuickImageProvider(QQuickImageProvider::Pixmap), m_programs(programs) {}
    QPixmap requestPixmap(const QString &id, QSize *size, const QSize &requestedSize) override;

    /// Uses the desktop's icon theme (IconTheme::follow), for code that has no IconTheme yet.
    static void useDesktopTheme();

private:
    bool m_programs;
};

/// The desktop's icon theme, followed live, and the icon an item takes, as legacy Files chose
/// them: special folders their own, a folder named for a theme icon that icon, files by type.
class IconTheme : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString name READ name NOTIFY changed)
    /// Changes with the theme, so icon URLs can ask again.
    Q_PROPERTY(int generation READ generation NOTIFY changed)
public:
    static IconTheme &shared();
    static void registerType();

    /// Reads the theme as the desktop keeps it (the portal's settings, dconf, GTK's settings
    /// file, gsettings; else Umbra when installed) and follows the portal's changes.
    void follow();

    QString name() const;
    int generation() const { return m_generation; }

    Q_INVOKABLE bool has(const QString &icon) const;
    /// The icon for the item at `path` (`name` is what it's called); `symbolic` for the sidebar.
    Q_INVOKABLE QString forItem(const QString &path, bool folder, bool symbolic = false) const;
    static QString folderIcon(const QString &path, bool symbolic = false);
    static QString fileIcon(const QString &name);

signals:
    void changed();

private slots:
    void settingChanged(const QString &group, const QString &key, const QDBusVariant &value);

private:
    explicit IconTheme(QObject *parent = nullptr) : QObject(parent) {}
    void use(const QString &theme);

    int m_generation = 0;
    bool m_following = false;
};
