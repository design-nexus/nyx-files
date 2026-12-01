// SPDX-License-Identifier: MIT
#include "Migration.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSettings>
#include <QStandardPaths>

namespace {

const QString Marker = QStringLiteral("migratedFromAsc");

/// Copies `from` to `to`, a folder with everything in it, leaving whatever `to` already has.
void copyMissing(const QString &from, const QString &to) {
    const QFileInfo source(from);
    if (source.isSymLink() || !source.exists()) {
        return;
    }
    if (source.isDir()) {
        QDir().mkpath(to);
        const QDir folder(from);
        for (const QString &name : folder.entryList(QDir::AllEntries | QDir::Hidden | QDir::System | QDir::NoDotAndDotDot)) {
            copyMissing(folder.filePath(name), QDir(to).filePath(name));
        }
    } else if (!QFileInfo::exists(to)) {
        QDir().mkpath(QFileInfo(to).path());
        QFile::copy(from, to);
    }
}

} // namespace

namespace Migration {

void fromAsc(const QString &configHome, const QString &stateHome) {
    const QString oldConfig = configHome + QStringLiteral("/asc-files");
    const QString newConfig = configHome + QStringLiteral("/nyx-files");
    const QString settingsFile = newConfig + QStringLiteral("/nyx-files.ini");
    if (QSettings(settingsFile, QSettings::IniFormat).value(Marker).toBool()) {
        return;
    }
    if (QFileInfo(oldConfig).isDir()) {
        const QDir folder(oldConfig);
        for (const QString &name : folder.entryList(QDir::AllEntries | QDir::Hidden | QDir::System | QDir::NoDotAndDotDot)) {
            const QString to = name == QLatin1String("asc-files.ini") ? QStringLiteral("nyx-files.ini") : name;
            copyMissing(folder.filePath(name), newConfig + QLatin1Char('/') + to);
        }
    }
    copyMissing(stateHome + QStringLiteral("/asc-files/visits.json"), stateHome + QStringLiteral("/nyx-files/visits.json"));
    QDir().mkpath(newConfig);
    QSettings settings(settingsFile, QSettings::IniFormat);
    settings.setValue(Marker, true);
    settings.sync();
}

void run() {
    fromAsc(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation),
            qEnvironmentVariable("XDG_STATE_HOME", QDir::homePath() + QStringLiteral("/.local/state")));
}

} // namespace Migration
