#pragma once

#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QObject>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

class GrokClient : public QObject {
    Q_OBJECT

    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(QString errorText READ errorText NOTIFY errorTextChanged)
    Q_PROPERTY(QString model READ model NOTIFY configChanged)
    Q_PROPERTY(QString baseUrl READ baseUrl NOTIFY configChanged)
    Q_PROPERTY(bool hasApiKey READ hasApiKey NOTIFY configChanged)
    Q_PROPERTY(QVariantList messages READ messages NOTIFY messagesChanged)
    Q_PROPERTY(QString lastPayloadPreview READ lastPayloadPreview NOTIFY lastPayloadPreviewChanged)

public:
    explicit GrokClient(QObject *parent = nullptr);
    ~GrokClient() override;

    bool busy() const { return m_activeReply != nullptr; }
    QString errorText() const { return m_errorText; }
    QString model() const { return m_model; }
    QString baseUrl() const { return m_baseUrl; }
    bool hasApiKey() const { return !m_apiKey.isEmpty(); }
    QVariantList messages() const { return m_messages; }
    QString lastPayloadPreview() const { return m_lastPayloadPreview; }

    Q_INVOKABLE void applyConfig(const QVariantMap &cfg);
    Q_INVOKABLE void ask(const QString &userPrompt, const QVariantMap &contextPayload);
    Q_INVOKABLE void runPerformanceAudit(const QVariantMap &contextPayload);
    Q_INVOKABLE void generateSchema(const QString &schemaPrompt, const QString &targetLabel);
    Q_INVOKABLE void clearConversation();
    Q_INVOKABLE void cancel();

    // Pure helper exposed for unit testing
    static QVariantMap extractJsonFence(const QString &markdown, QString *cleanedMarkdown = nullptr);

signals:
    void busyChanged();
    void errorTextChanged();
    void configChanged();
    void messagesChanged();
    void lastPayloadPreviewChanged();
    void planExtracted(const QVariantMap &rawPlan);
    void schemaGenerated(const QVariantMap &rawSchemaPayload);

private:
    void sendChatRequest(const QVariantList &apiMessages, const QString &mode);
    void appendMessage(const QString &role, const QString &text,
                       const QVariantMap &plan = {}, const QVariantList &links = {});
    void setError(const QString &err);

    QNetworkAccessManager m_nam;
    QNetworkReply *m_activeReply = nullptr;
    QString m_activeMode;

    QString m_apiKey;
    QString m_baseUrl = QStringLiteral("https://api.x.ai/v1");
    QString m_model = QStringLiteral("grok-4-fast");
    QString m_errorText;
    QString m_lastPayloadPreview;
    QVariantList m_messages;
};
