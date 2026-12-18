#include "GrokClient.h"

#include <QDateTime>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkRequest>
#include <QRegularExpression>
#include <QUrl>

GrokClient::GrokClient(QObject *parent)
    : QObject(parent) {}

GrokClient::~GrokClient() {
    cancel();
}

void GrokClient::applyConfig(const QVariantMap &cfg) {
    if (cfg.contains(QStringLiteral("apiKey"))) {
        m_apiKey = cfg.value(QStringLiteral("apiKey")).toString().trimmed();
    }
    if (cfg.contains(QStringLiteral("baseUrl"))) {
        const QString u = cfg.value(QStringLiteral("baseUrl")).toString().trimmed();
        if (!u.isEmpty()) m_baseUrl = u;
    }
    if (cfg.contains(QStringLiteral("model"))) {
        const QString m = cfg.value(QStringLiteral("model")).toString().trimmed();
        if (!m.isEmpty()) m_model = m;
    }
    emit configChanged();
}

void GrokClient::setError(const QString &err) {
    if (m_errorText != err) {
        m_errorText = err;
        emit errorTextChanged();
    }
}

void GrokClient::appendMessage(const QString &role, const QString &text,
                               const QVariantMap &plan, const QVariantList &links) {
    QVariantMap entry;
    entry.insert(QStringLiteral("role"), role);
    entry.insert(QStringLiteral("content"), text);
    entry.insert(QStringLiteral("time"), QDateTime::currentDateTime().toString(QStringLiteral("HH:mm")));
    if (!plan.isEmpty()) entry.insert(QStringLiteral("plan"), plan);
    if (!links.isEmpty()) entry.insert(QStringLiteral("links"), links);
    m_messages.append(entry);
    emit messagesChanged();
}

void GrokClient::clearConversation() {
    cancel();
    m_messages.clear();
    setError(QString());
    emit messagesChanged();
}

void GrokClient::cancel() {
    if (m_activeReply) {
        m_activeReply->abort();
        m_activeReply->deleteLater();
        m_activeReply = nullptr;
        emit busyChanged();
    }
}

QVariantMap GrokClient::extractJsonFence(const QString &markdown, QString *cleanedMarkdown) {
    static const QRegularExpression fenceRe(
        QStringLiteral("```(?:omadots-plan|json)\\s*(\\{[\\s\\S]*?\\})\\s*```"),
        QRegularExpression::CaseInsensitiveOption
    );
    const auto match = fenceRe.match(markdown);
    if (!match.hasMatch()) {
        if (cleanedMarkdown) *cleanedMarkdown = markdown.trimmed();
        return {};
    }

    QJsonParseError err{};
    const QJsonDocument doc = QJsonDocument::fromJson(match.captured(1).toUtf8(), &err);
    if (err.error != QJsonParseError::NoError || !doc.isObject()) {
        if (cleanedMarkdown) *cleanedMarkdown = markdown.trimmed();
        return {};
    }
    if (cleanedMarkdown) {
        QString stripped = markdown;
        stripped.remove(match.capturedStart(0), match.capturedLength(0));
        *cleanedMarkdown = stripped.trimmed();
    }
    return doc.object().toVariantMap();
}

void GrokClient::ask(const QString &userPrompt, const QVariantMap &contextPayload) {
    const QString trimmed = userPrompt.trimmed();
    if (trimmed.isEmpty()) return;
    setError(QString());

    const QString systemPrompt = contextPayload.value(QStringLiteral("systemPrompt")).toString();
    const QVariantMap ctxObj = contextPayload.value(QStringLiteral("context")).toMap();
    const QString ctxCompact = QString::fromUtf8(
        QJsonDocument::fromVariant(ctxObj).toJson(QJsonDocument::Compact)
    );
    m_lastPayloadPreview = QString::fromUtf8(
        QJsonDocument::fromVariant(ctxObj).toJson(QJsonDocument::Indented)
    );
    emit lastPayloadPreviewChanged();

    appendMessage(QStringLiteral("user"), trimmed);

    QVariantList apiMessages;
    QVariantMap sysMsg;
    sysMsg.insert(QStringLiteral("role"), QStringLiteral("system"));
    sysMsg.insert(QStringLiteral("content"),
                  systemPrompt + QStringLiteral("\n\nLIVE REDACTED DESKTOP CONTEXT:\n") + ctxCompact);
    apiMessages.append(sysMsg);

    // Keep recent 8 turns of history for concise multi-turn context
    const int startIdx = qMax(0, m_messages.size() - 8);
    for (int i = startIdx; i < m_messages.size(); ++i) {
        const QVariantMap m = m_messages.at(i).toMap();
        QVariantMap msg;
        msg.insert(QStringLiteral("role"), m.value(QStringLiteral("role")).toString());
        msg.insert(QStringLiteral("content"), m.value(QStringLiteral("content")).toString());
        apiMessages.append(msg);
    }

    sendChatRequest(apiMessages, QStringLiteral("chat"));
}

void GrokClient::runPerformanceAudit(const QVariantMap &contextPayload) {
    const QString auditPrompt = QStringLiteral(
        "Audit my Omarchy Linux desktop setup using my real hardware profile and active settings. "
        "Identify the highest-impact performance, responsiveness, battery/thermal, and workflow improvements "
        "across Omarchy system modules and my installed apps. "
        "Explain each trade-off concisely and include a validated ```omadots-plan JSON block with concrete, safe changes."
    );
    ask(auditPrompt, contextPayload);
}

void GrokClient::generateSchema(const QString &schemaPrompt, const QString &targetLabel) {
    if (schemaPrompt.trimmed().isEmpty()) return;
    setError(QString());
    appendMessage(QStringLiteral("user"),
                  QStringLiteral("Generate curated visual controls for %1").arg(targetLabel));

    QVariantList apiMessages;
    QVariantMap sysMsg;
    sysMsg.insert(QStringLiteral("role"), QStringLiteral("system"));
    sysMsg.insert(QStringLiteral("content"),
                  QStringLiteral("You are Grok authoring a clean, strictly valid Omadots JSON schema. "
                                 "Output a single ```json fenced object with keys 'entry' and 'schema'."));
    apiMessages.append(sysMsg);

    QVariantMap userMsg;
    userMsg.insert(QStringLiteral("role"), QStringLiteral("user"));
    userMsg.insert(QStringLiteral("content"), schemaPrompt);
    apiMessages.append(userMsg);

    sendChatRequest(apiMessages, QStringLiteral("schema"));
}

void GrokClient::sendChatRequest(const QVariantList &apiMessages, const QString &mode) {
    const bool isLocalhost = m_baseUrl.contains(QStringLiteral("127.0.0.1"))
                             || m_baseUrl.contains(QStringLiteral("localhost"));
    if (m_apiKey.isEmpty() && !isLocalhost) {
        setError(QStringLiteral("Add your xAI Grok API key in Grok Settings (or export XAI_API_KEY) to ask Grok."));
        return;
    }

    cancel();
    m_activeMode = mode;

    QString endpoint = m_baseUrl;
    while (endpoint.endsWith('/')) endpoint.chop(1);
    if (!endpoint.endsWith(QStringLiteral("/chat/completions"))) {
        endpoint += QStringLiteral("/chat/completions");
    }

    QNetworkRequest req{QUrl(endpoint)};
    req.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("application/json"));
    req.setRawHeader("Accept", "application/json");
    if (!m_apiKey.isEmpty()) {
        req.setRawHeader("Authorization", QByteArray("Bearer ") + m_apiKey.toUtf8());
    }
    req.setTransferTimeout(45000);

    QJsonObject body;
    body.insert(QStringLiteral("model"), m_model);
    body.insert(QStringLiteral("temperature"), mode == QStringLiteral("schema") ? 0.15 : 0.35);
    body.insert(QStringLiteral("messages"), QJsonArray::fromVariantList(apiMessages));

    m_activeReply = m_nam.post(req, QJsonDocument(body).toJson(QJsonDocument::Compact));
    emit busyChanged();

    connect(m_activeReply, &QNetworkReply::finished, this, [this]() {
        QNetworkReply *reply = m_activeReply;
        m_activeReply = nullptr;
        emit busyChanged();
        if (!reply) return;

        const QByteArray raw = reply->readAll();
        const int statusCode = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        const auto netErr = reply->error();
        const QString errStr = reply->errorString();
        reply->deleteLater();

        if (netErr == QNetworkReply::OperationCanceledError) {
            return;
        }
        if (netErr != QNetworkReply::NoError || statusCode >= 400) {
            QString detail = errStr;
            const QJsonDocument errDoc = QJsonDocument::fromJson(raw);
            if (errDoc.isObject()) {
                const QJsonValue errVal = errDoc.object().value(QStringLiteral("error"));
                if (errVal.isObject()) {
                    const QString msg = errVal.toObject().value(QStringLiteral("message")).toString();
                    if (!msg.isEmpty()) detail = msg;
                } else if (errVal.isString()) {
                    detail = errVal.toString();
                }
            }
            setError(QStringLiteral("Grok request failed (%1): %2").arg(statusCode).arg(detail.left(200)));
            return;
        }

        const QJsonDocument doc = QJsonDocument::fromJson(raw);
        if (!doc.isObject()) {
            setError(QStringLiteral("Received invalid JSON from Grok API."));
            return;
        }
        const QJsonArray choices = doc.object().value(QStringLiteral("choices")).toArray();
        if (choices.isEmpty()) {
            setError(QStringLiteral("Grok returned an empty response."));
            return;
        }
        const QString replyText = choices.at(0).toObject()
            .value(QStringLiteral("message")).toObject()
            .value(QStringLiteral("content")).toString();

        QString cleaned;
        const QVariantMap extracted = extractJsonFence(replyText, &cleaned);

        if (m_activeMode == QStringLiteral("schema")) {
            if (!extracted.isEmpty() && extracted.contains(QStringLiteral("schema"))) {
                appendMessage(QStringLiteral("assistant"),
                              QStringLiteral("Generated visual controls schema — validating and ready to install."));
                emit schemaGenerated(extracted);
            } else {
                appendMessage(QStringLiteral("assistant"), replyText);
                setError(QStringLiteral("Grok did not return a valid schema JSON block."));
            }
            return;
        }

        QVariantList links;
        if (extracted.contains(QStringLiteral("links"))) {
            links = extracted.value(QStringLiteral("links")).toList();
        }
        appendMessage(QStringLiteral("assistant"),
                      cleaned.isEmpty() ? QStringLiteral("Here is a proposed optimization plan:") : cleaned,
                      extracted, links);
        if (!extracted.isEmpty() && !extracted.value(QStringLiteral("changes")).toList().isEmpty()) {
            emit planExtracted(extracted);
        }
    });
}
