// SPDX-License-Identifier: MIT
#pragma once

#include <QObject>
#include <QPointer>
#include <QQuickWindow>

class QQmlEngine;

/// Screenshots for checking the look against the reference (a development aid, off unless
/// NYX_FILES_SHOTS names a scenario). The scenario is a QML file given `window` (the first Files
/// window) and `shots` (this): it drives the window and calls `shots.save("name")`, which writes
/// the whole window, its menus and popups included, to <the scenario's folder>/name.png.
class Shots : public QObject {
    Q_OBJECT
public:
    Shots(QQmlEngine *engine, QQuickWindow *window, const QString &scenario, QObject *parent = nullptr);

    Q_INVOKABLE bool save(const QString &name);
    /// The window's object named `name` (a menu, a view), or null.
    Q_INVOKABLE QObject *find(const QString &name) const;
    /// Mouse input as the window would get it from the compositor, at window coordinates.
    Q_INVOKABLE void mouse(const QString &what, qreal x, qreal y, int button = Qt::LeftButton);
    /// Ends the app once the scenario is through.
    Q_INVOKABLE void done();

    /// Runs the scenario NYX_FILES_SHOTS names, if any, on `window`.
    static void startIfAsked(QQmlEngine *engine, QQuickWindow *window);

private:
    QPointer<QQuickWindow> m_window;
    QString m_folder;
    Qt::MouseButtons m_held;
};
