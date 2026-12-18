#include <QCommandLineOption>
#include <QCommandLineParser>
#include <QGuiApplication>
#include <QIcon>
#include <QImage>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QTimer>
#include <QVariantMap>

#include <unistd.h>

#include "AgentClient.h"
#include "CommandRunner.h"
#include "EngineClient.h"
#include "SingleInstance.h"
#include "ThemeController.h"

int main(int argc, char *argv[]) {
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("omadots"));
    app.setApplicationDisplayName(QStringLiteral("Omadots"));
    app.setOrganizationName(QStringLiteral("Omarchy"));
    app.setDesktopFileName(QStringLiteral("omadots"));
    app.setApplicationVersion(QStringLiteral(OMADOTS_VERSION));
    app.setWindowIcon(QIcon(QStringLiteral(":/qt/qml/Omadots/assets/brand/app-icon.png")));

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("Omadots — One-stop Omarchy Settings Hub powered by Omarchy Agents"));
    parser.addHelpOption();
    parser.addVersionOption();

    QCommandLineOption optPage(QStringLiteral("page"), QStringLiteral("Open a page: overview|updates|discover|bundles"), QStringLiteral("page"));
    QCommandLineOption optConfig(QStringLiteral("config"), QStringLiteral("Open a specific Omarchy module or app config ID"), QStringLiteral("id"));
    QCommandLineOption optSearch(QStringLiteral("search"), QStringLiteral("Open global command/settings search with query"), QStringLiteral("query"));
    QCommandLineOption optAskAgent(QStringList{QStringLiteral("ask-agent"), QStringLiteral("ask-grok")},
                                   QStringLiteral("Open the built-in Omarchy Agent panel"));
    QCommandLineOption optAgentPrompt(QStringList{QStringLiteral("agent-prompt"), QStringLiteral("grok")},
                                      QStringLiteral("Open Omarchy Agent panel and send prompt"), QStringLiteral("prompt"));
    QCommandLineOption optRunUpdate(QStringLiteral("run-update"), QStringLiteral("Open Updates page and run omarchy update"));
    QCommandLineOption optNoSingle(QStringLiteral("no-single-instance"), QStringLiteral("Disable single-instance IPC (for testing)"));

    parser.addOption(optPage);
    parser.addOption(optConfig);
    parser.addOption(optSearch);
    parser.addOption(optAskAgent);
    parser.addOption(optAgentPrompt);
    parser.addOption(optRunUpdate);
    parser.addOption(optNoSingle);
    parser.process(app);

    QVariantMap initialRoute;
    if (parser.isSet(optPage)) initialRoute.insert(QStringLiteral("page"), parser.value(optPage));
    if (parser.isSet(optConfig)) initialRoute.insert(QStringLiteral("configId"), parser.value(optConfig));
    if (parser.isSet(optSearch)) initialRoute.insert(QStringLiteral("search"), parser.value(optSearch));
    if (parser.isSet(optAskAgent) || parser.isSet(optAgentPrompt)) {
        initialRoute.insert(QStringLiteral("openAgent"), true);
        if (!parser.value(optAgentPrompt).isEmpty()) {
            initialRoute.insert(QStringLiteral("agentPrompt"), parser.value(optAgentPrompt));
        }
    }
    if (parser.isSet(optRunUpdate)) {
        initialRoute.insert(QStringLiteral("page"), QStringLiteral("updates"));
        initialRoute.insert(QStringLiteral("runUpdate"), true);
    }

    const QString ipcName = QStringLiteral("omadots-ipc-%1").arg(static_cast<qulonglong>(getuid()));
    SingleInstance single(ipcName);
    if (!parser.isSet(optNoSingle)) {
        if (single.sendToRunningInstance(initialRoute)) {
            return 0;
        }
        single.startListening();
    }

    ThemeController theme;
    EngineClient engineClient;
    AgentClient agentClient;
    CommandRunner commandRunner;

    QQmlApplicationEngine qmlEngine;
    qmlEngine.rootContext()->setContextProperty(QStringLiteral("Theme"), &theme);
    qmlEngine.rootContext()->setContextProperty(QStringLiteral("Engine"), &engineClient);
    qmlEngine.rootContext()->setContextProperty(QStringLiteral("Agent"), &agentClient);
    qmlEngine.rootContext()->setContextProperty(QStringLiteral("Runner"), &commandRunner);
    qmlEngine.rootContext()->setContextProperty(QStringLiteral("InitialRoute"), initialRoute);
    qmlEngine.rootContext()->setContextProperty(QStringLiteral("AppVersion"), QStringLiteral(OMADOTS_VERSION));

    QObject::connect(&qmlEngine, &QQmlApplicationEngine::objectCreationFailed,
                     &app, []() { QCoreApplication::exit(1); }, Qt::QueuedConnection);

    qmlEngine.loadFromModule(QStringLiteral("Omadots"), QStringLiteral("Main"));

    // Support `omarchy agent look app` offscreen screenshot capture cleanly
    const QString shotPath = qEnvironmentVariable("OMARCHY_LOOK_SCREENSHOT");
    if (!shotPath.isEmpty() && !qmlEngine.rootObjects().isEmpty()) {
        if (auto *win = qobject_cast<QQuickWindow *>(qmlEngine.rootObjects().first())) {
            const int delayMs = qMax(350, qEnvironmentVariableIntValue("OMARCHY_LOOK_AFTER_MS"));
            QTimer::singleShot(delayMs, win, [win, shotPath, &app]() {
                const QImage img = win->grabWindow();
                img.save(shotPath);
                app.quit();
            });
        }
    }

    QObject::connect(&single, &SingleInstance::deepLinkReceived, &app, [&](const QVariantMap &payload) {
        if (!qmlEngine.rootObjects().isEmpty()) {
            QObject *root = qmlEngine.rootObjects().first();
            QMetaObject::invokeMethod(root, "handleDeepLink", Q_ARG(QVariant, QVariant::fromValue(payload)));
            if (auto *win = qobject_cast<QQuickWindow *>(root)) {
                win->show();
                win->raise();
                win->requestActivate();
            }
        }
    });

    return app.exec();
}
