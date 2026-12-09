// SPDX-License-Identifier: MIT
#include "Shots.h"

#include <QCoreApplication>
#include <QFileInfo>
#include <QIcon>
#include <QGuiApplication>
#include <QImage>
#include <QMouseEvent>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QUrl>

Shots::Shots(QQmlEngine *engine, QQuickWindow *window, const QString &scenario, QObject *parent)
    : QObject(parent), m_window(window), m_folder(QFileInfo(scenario).absolutePath()) {
    auto *component = new QQmlComponent(engine, QUrl::fromLocalFile(scenario), this);
    QObject *made = component->createWithInitialProperties({{QStringLiteral("window"), QVariant::fromValue(window)},
                                                           {QStringLiteral("shots"), QVariant::fromValue(this)}});
    if (!made) {
        qWarning().noquote() << "Shots:" << component->errorString();
        return;
    }
    made->setParent(this);
}

bool Shots::save(const QString &name) {
    if (!m_window) {
        return false;
    }
    const QString path = m_folder + u'/' + name + QStringLiteral(".png");
    const bool saved = m_window->grabWindow().save(path);
    qInfo().noquote() << "Shots:" << (saved ? "saved" : "could not save") << path;
    return saved;
}

QObject *Shots::find(const QString &name) const {
    return m_window ? m_window->findChild<QObject *>(name) : nullptr;
}

void Shots::mouse(const QString &what, qreal x, qreal y, int button) {
    if (!m_window) {
        return;
    }
    const QPointF at(x, y);
    const QPointF global = m_window->mapToGlobal(at);
    const auto pressed = Qt::MouseButton(button);
    QEvent::Type type = QEvent::MouseMove;
    Qt::MouseButton changed = Qt::NoButton;
    if (what == QLatin1String("press")) {
        type = QEvent::MouseButtonPress;
        changed = pressed;
        m_held |= pressed;
    } else if (what == QLatin1String("release")) {
        type = QEvent::MouseButtonRelease;
        changed = pressed;
        m_held &= ~pressed;
    } else if (what == QLatin1String("double")) {
        type = QEvent::MouseButtonDblClick;
        changed = pressed;
    }
    QMouseEvent event(type, at, at, global, changed, m_held | (type == QEvent::MouseButtonDblClick ? pressed : Qt::NoButton),
                      Qt::NoModifier, QPointingDevice::primaryPointingDevice());
    QGuiApplication::sendEvent(m_window, &event);
}

void Shots::done() {
    QCoreApplication::exit(0);
}

void Shots::startIfAsked(QQmlEngine *engine, QQuickWindow *window) {
    const QString scenario = qEnvironmentVariable("NYX_FILES_SHOTS");
    if (scenario.isEmpty() || !window) {
        return;
    }
    qInfo().noquote() << "Shots: icon theme" << QIcon::themeName() << "searched in" << QIcon::themeSearchPaths()
                      << "plugins" << qEnvironmentVariable("QT_PLUGIN_PATH").left(400);
    new Shots(engine, window, QFileInfo(scenario).absoluteFilePath(), window);
}
