#include <QtTest/QtTest>
#include <QDir>
#include <QFile>
#include <QSignalSpy>
#include <QTemporaryDir>

#include "AgentClient.h"
#include "CommandRunner.h"
#include "EngineClient.h"
#include "SingleInstance.h"
#include "ThemeController.h"

class OmadotsAppCoreTests : public QObject {
    Q_OBJECT

private slots:
    void testThemeControllerOmarchyColorsToml() {
        QTemporaryDir tmp;
        QVERIFY(tmp.isValid());
        QFile f(tmp.path() + "/colors.toml");
        QVERIFY(f.open(QIODevice::WriteOnly | QIODevice::Text));
        f.write(
            "mode = \"light\"\n"
            "accent = \"#1e66f5\"\n"
            "background = \"#eff1f5\"\n"
            "dark_background = \"#e3e4e8\"\n"
            "darker_background = \"#d7d8dc\"\n"
            "lighter_background = \"#dce0e8\"\n"
            "foreground = \"#4c4f69\"\n"
            "green = \"#40a02b\"\n"
            "red = \"#d20f39\"\n"
        );
        f.close();

        qputenv("OMARCHY_THEME_DIR", tmp.path().toUtf8());
        ThemeController theme;
        QVERIFY(!theme.isDark());
        QCOMPARE(theme.bg(), QColor("#eff1f5"));
        QCOMPARE(theme.darkBg(), QColor("#e3e4e8"));
        QCOMPARE(theme.accent(), QColor("#1e66f5"));
        QCOMPARE(theme.success(), QColor("#40a02b"));
        QCOMPARE(theme.danger(), QColor("#d20f39"));
        qunsetenv("OMARCHY_THEME_DIR");
    }

    void testThemeControllerFallbackAndHelpers() {
        ThemeController theme;
        QVERIFY(theme.bg().isValid());
        QVERIFY(theme.accent().isValid());
        const QColor c = theme.withAlpha(QColor("#7AA2F7"), 0.5);
        QVERIFY(qAbs(c.alphaF() - 0.5) < 0.02);
        QCOMPARE(theme.parseColorOr("not-a-color", QColor("#123456")), QColor("#123456"));
        QCOMPARE(theme.parseColorOr("#00D2FF", QColor("#123456")), QColor("#00D2FF"));
    }

    void testAgentFenceExtractionAndProcessRun() {
        const QString reply = QStringLiteral(
            "Disable animations for faster switching.\n\n"
            "```omadots-plan\n"
            "{\n"
            "  \"title\": \"Snappy Desktop\",\n"
            "  \"links\": [{\"configId\": \"hyprland-look\", \"key\": \"animations.enabled\", \"label\": \"Animations\"}],\n"
            "  \"changes\": [{\"configId\": \"hyprland-look\", \"key\": \"animations.enabled\", \"proposedValue\": false, \"type\": \"bool\"}]\n"
            "}\n"
            "```\n"
        );
        QString cleaned;
        const QVariantMap parsed = AgentClient::extractJsonFence(reply, &cleaned);
        QCOMPARE(parsed.value("title").toString(), QStringLiteral("Snappy Desktop"));
        QCOMPARE(parsed.value("changes").toList().size(), 1);
        QCOMPARE(parsed.value("links").toList().size(), 1);
        QVERIFY(!cleaned.contains("omadots-plan"));
        QVERIFY(cleaned.contains("Disable animations"));

        // End-to-end headless AgentClient subprocess test using python3 to simulate an Omarchy agent
        AgentClient agent;
        QSignalSpy planSpy(&agent, &AgentClient::planExtracted);
        const QString pyOut = QStringLiteral("print('''Turn off animations.\n```omadots-plan\n{\"title\":\"Fast\",\"changes\":[{\"configId\":\"hyprland-look\",\"key\":\"animations.enabled\",\"proposedValue\":false,\"type\":\"bool\"}]}\n```''')");
        agent.runResolved(QStringLiteral("chat"), QStringLiteral("Make it faster"),
                          QStringLiteral("MockAgent"), {QStringLiteral("python3"), QStringLiteral("-c"), pyOut});
        QVERIFY(planSpy.wait(4000));
        QCOMPARE(planSpy.count(), 1);
        const QVariantMap plan = planSpy.takeFirst().at(0).toMap();
        QCOMPARE(plan.value("title").toString(), QStringLiteral("Fast"));
        QCOMPARE(agent.messages().size(), 2);
    }

    void testEngineClientServeRoundtrip() {
        QTemporaryDir tmp;
        QVERIFY(tmp.isValid());
        qputenv("DOTFILES_MANAGER_REGISTRY", (tmp.path() + "/reg.json").toUtf8());
        qputenv("DOTFILES_MANAGER_SCHEMAS", (tmp.path() + "/sch.json").toUtf8());
        qputenv("DOTFILES_MANAGER_STATE_DIR", (tmp.path() + "/state").toUtf8());

        EngineClient client;
        QVERIFY(client.ready());

        QSignalSpy spy(&client, &EngineClient::responseReceived);
        const int reqId = client.call(QStringLiteral("list"), {QStringLiteral("list")});
        QVERIFY(reqId > 0);
        QVERIFY(spy.wait(5000));
        QCOMPARE(spy.count(), 1);
        const QList<QVariant> args = spy.takeFirst();
        QCOMPARE(args.at(0).toInt(), reqId);
        QCOMPARE(args.at(1).toString(), QStringLiteral("list"));
        const QVariantMap payload = args.at(2).toMap();
        QVERIFY(payload.value("ok").toBool());
        QVERIFY(payload.value("configs").toList().size() >= 4);
    }

    void testCommandRunnerExecutesAndCapturesOutput() {
        CommandRunner runner;
        QSignalSpy finishedSpy(&runner, &CommandRunner::finishedSignal);
        QVERIFY(runner.runCommand(QStringLiteral("Echo Test"), {QStringLiteral("echo"), QStringLiteral("omadots-ok")}));
        QVERIFY(finishedSpy.wait(4000));
        QCOMPARE(finishedSpy.count(), 1);
        QVERIFY(finishedSpy.at(0).at(1).toBool());
        QVERIFY(runner.outputText().contains("omadots-ok"));
    }

    void testSingleInstanceIpcDeepLink() {
        const QString sock = QStringLiteral("omadots-test-ipc-%1").arg(QCoreApplication::applicationPid());
        SingleInstance server(sock);
        QVERIFY(server.startListening());
        QSignalSpy linkSpy(&server, &SingleInstance::deepLinkReceived);

        SingleInstance client(sock);
        QVariantMap route;
        route.insert("page", "updates");
        route.insert("openAgent", true);
        QVERIFY(client.sendToRunningInstance(route));
        QVERIFY(linkSpy.wait(2000));
        QCOMPARE(linkSpy.count(), 1);
        const QVariantMap received = linkSpy.takeFirst().at(0).toMap();
        QCOMPARE(received.value("page").toString(), QStringLiteral("updates"));
        QVERIFY(received.value("openAgent").toBool());
    }
};

QTEST_MAIN(OmadotsAppCoreTests)
#include "test_app_core.moc"
