// SPDX-License-Identifier: MIT
#include "Shots.h"

#include <QCoreApplication>
#include <QFileInfo>
#include <QIcon>
#include <QImage>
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
