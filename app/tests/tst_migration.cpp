// SPDX-License-Identifier: MIT
#include "settings/Migration.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSettings>
#include <QTemporaryDir>
#include <QTest>

namespace {

void write(const QString &path, const QByteArray &data) {
    QDir().mkpath(QFileInfo(path).path());
    QFile file(path);
    QVERIFY(file.open(QIODevice::WriteOnly));
    file.write(data);
}

QByteArray read(const QString &path) {
    QFile file(path);
    return file.open(QIODevice::ReadOnly) ? file.readAll() : QByteArray();
}

} // namespace

class TestMigration : public QObject {
    Q_OBJECT
private slots:
    void copiesTheOldFolders() {
        QTemporaryDir home;
        const QString config = home.filePath("config"), state = home.filePath("state");
        write(config + "/asc-files/asc-files.ini", "[general]\nrestoreTabs=false\n");
        write(config + "/asc-files/folder-views.json", "{\"views\":1}");
        write(config + "/asc-files/actions/count/action.toml", "name = \"Count\"\n");
        write(state + "/asc-files/visits.json", "{\"visits\":[]}");

        Migration::fromAsc(config, state);

        QSettings settings(config + "/nyx-files/nyx-files.ini", QSettings::IniFormat);
        QCOMPARE(settings.value("general/restoreTabs").toBool(), false);
        QVERIFY(settings.value("migratedFromAsc").toBool());
        QVERIFY(!QFile::exists(config + "/nyx-files/asc-files.ini"));
        QCOMPARE(read(config + "/nyx-files/folder-views.json"), QByteArray("{\"views\":1}"));
        QCOMPARE(read(config + "/nyx-files/actions/count/action.toml"), QByteArray("name = \"Count\"\n"));
        QCOMPARE(read(state + "/nyx-files/visits.json"), QByteArray("{\"visits\":[]}"));
        // The old folders stay.
        QVERIFY(QFile::exists(config + "/asc-files/asc-files.ini"));
    }

    void keepsWhatIsAlreadyThere() {
        QTemporaryDir home;
        const QString config = home.filePath("config"), state = home.filePath("state");
        write(config + "/asc-files/favorites", "file:///old\n");
        write(config + "/asc-files/actions/count/action.toml", "old");
        // Legacy Files' own favorites and actions live in nyx-files.
        write(config + "/nyx-files/favorites", "file:///legacy\n");
        write(config + "/nyx-files/actions/count/action.toml", "legacy");
        write(config + "/nyx-files/settings.toml", "legacy");

        Migration::fromAsc(config, state);

        QCOMPARE(read(config + "/nyx-files/favorites"), QByteArray("file:///legacy\n"));
        QCOMPARE(read(config + "/nyx-files/actions/count/action.toml"), QByteArray("legacy"));
        QCOMPARE(read(config + "/nyx-files/settings.toml"), QByteArray("legacy"));
    }

    void runsOnce() {
        QTemporaryDir home;
        const QString config = home.filePath("config"), state = home.filePath("state");
        write(config + "/asc-files/folder-views.json", "{}");
        Migration::fromAsc(config, state);
        // Removed afterwards, it is not brought back.
        QVERIFY(QFile::remove(config + "/nyx-files/folder-views.json"));
        Migration::fromAsc(config, state);
        QVERIFY(!QFile::exists(config + "/nyx-files/folder-views.json"));
    }

    void nothingToCopy() {
        QTemporaryDir home;
        const QString config = home.filePath("config"), state = home.filePath("state");
        Migration::fromAsc(config, state);
        QVERIFY(QSettings(config + "/nyx-files/nyx-files.ini", QSettings::IniFormat).value("migratedFromAsc").toBool());
        QVERIFY(!QFile::exists(state + "/nyx-files"));
    }
};

QTEST_GUILESS_MAIN(TestMigration)
#include "tst_migration.moc"
