// SPDX-License-Identifier: MIT
#pragma once

#include "ItemListModel.h"

#include <QFileSystemWatcher>

/// The files and folders starred to keep at hand, oldest first: one `file://` URI per line in
/// `$XDG_CONFIG_HOME/nyx-files/favorites`, the file and format legacy Files uses, so the two share
/// their favorites.
class FavoritesModel : public ItemListModel {
    Q_OBJECT
public:
    explicit FavoritesModel(QObject *parent = nullptr);

    Q_INVOKABLE void add(const QString &path);
    Q_INVOKABLE void remove(const QString &path);
    Q_INVOKABLE bool contains(const QString &path) const;
    Q_INVOKABLE void reload();

    static QString filePath();

private:
    QStringList read() const;
    void write(const QStringList &paths);

    QStringList m_paths;
    QFileSystemWatcher m_watch;
};
