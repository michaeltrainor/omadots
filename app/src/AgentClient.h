#pragma once

#include <QObject>
#include <QProcess>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

// Native Omarchy Agent runner: executes any installed Omarchy coding agent
// (Grok, Antigravity, Claude Code, Codex, OpenCode, Pi, etc.) headlessly via
// QProcess using Omarchy's own agent accounts — zero manual API keys.
class AgentClient : public QObject {
    Q_OBJECT

    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(QString errorText READ errorText NOTIFY errorTextChanged)
    Q_PROPERTY(QString activeAgentId READ activeAgentId NOTIFY agentInfoChanged)
    Q_PROPERTY(QString activeAgentName READ activeAgentName NOTIFY agentInfoChanged)
    Q_PROPERTY(QString preferredAgent READ preferredAgent NOTIFY agentInfoChanged)
    Q_PROPERTY(bool omarchyAvailable READ omarchyAvailable NOTIFY agentInfoChanged)
    Q_PROPERTY(QVariantList availableAgents READ availableAgents NOTIFY agentInfoChanged)
    Q_PROPERTY(QVariantList messages READ messages NOTIFY messagesChanged)
    Q_PROPERTY(QString streamingPreview READ streamingPreview NOTIFY streamingPreviewChanged)
    Q_PROPERTY(QString lastPayloadPreview READ lastPayloadPreview NOTIFY lastPayloadPreviewChanged)

public:
    explicit AgentClient(QObject *parent = nullptr);
    ~AgentClient() override;

    bool busy() const { return m_proc.state() != QProcess::NotRunning; }
    QString errorText() const { return m_errorText; }
    QString activeAgentId() const { return m_activeAgentId; }
    QString activeAgentName() const { return m_activeAgentName; }
    QString preferredAgent() const { return m_preferredAgent; }
    bool omarchyAvailable() const { return m_omarchyAvailable; }
    QVariantList availableAgents() const { return m_availableAgents; }
    QVariantList messages() const { return m_messages; }
    QString streamingPreview() const { return m_streamingPreview; }
    QString lastPayloadPreview() const { return m_lastPayloadPreview; }

    Q_INVOKABLE void applyAgentInfo(const QVariantMap &info);
    Q_INVOKABLE QString composeChatPrompt(const QString &userPrompt, const QVariantMap &contextPayload);
    Q_INVOKABLE QString composeAuditPrompt(const QVariantMap &contextPayload);
    Q_INVOKABLE void runResolved(const QString &mode, const QString &displayUserText,
                                 const QString &agentName, const QStringList &headlessArgv,
                                 const QString &contextPreview = QString());
    Q_INVOKABLE void openInTerminal(const QString &prompt);
    Q_INVOKABLE void openAccountSignIn(const QString &provider);
    Q_INVOKABLE void clearConversation();
    Q_INVOKABLE void cancel();

    // Pure helper exposed for unit testing
    static QVariantMap extractJsonFence(const QString &markdown, QString *cleanedMarkdown = nullptr);
    static QString stripAnsi(const QString &raw);

signals:
    void busyChanged();
    void errorTextChanged();
    void agentInfoChanged();
    void messagesChanged();
    void streamingPreviewChanged();
    void lastPayloadPreviewChanged();
    void planExtracted(const QVariantMap &rawPlan);
    void schemaGenerated(const QVariantMap &rawSchemaPayload);

private:
    void appendMessage(const QString &role, const QString &sender, const QString &text,
                       const QVariantMap &plan = {}, const QVariantList &links = {});
    void setError(const QString &err);
    void handleFinished(int exitCode, QProcess::ExitStatus status);

    QProcess m_proc;
    QTimer m_timeoutTimer;
    QString m_activeMode;
    QString m_activeRunAgentName;
    QString m_stdoutAccum;
    QString m_stderrAccum;

    QString m_activeAgentId;
    QString m_activeAgentName = QStringLiteral("Omarchy Agent");
    QString m_preferredAgent = QStringLiteral("default");
    bool m_omarchyAvailable = false;
    QVariantList m_availableAgents;

    QString m_errorText;
    QString m_streamingPreview;
    QString m_lastPayloadPreview;
    QVariantList m_messages;
};
