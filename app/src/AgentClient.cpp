#include "AgentClient.h"

#include <QDateTime>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QStandardPaths>

AgentClient::AgentClient(QObject *parent)
    : QObject(parent) {
    m_proc.setProcessChannelMode(QProcess::SeparateChannels);
    m_timeoutTimer.setSingleShot(true);
    m_timeoutTimer.setInterval(120000); // 120s generous limit for reasoning agents

    connect(&m_timeoutTimer, &QTimer::timeout, this, [this]() {
        if (busy()) {
            cancel();
            setError(QStringLiteral("Omarchy agent timed out after 120s. Try a more specific prompt or open in terminal."));
        }
    });

    connect(&m_proc, &QProcess::readyReadStandardOutput, this, [this]() {
        const QString chunk = stripAnsi(QString::fromUtf8(m_proc.readAllStandardOutput()));
        m_stdoutAccum.append(chunk);
        m_streamingPreview = m_stdoutAccum.right(3000);
        emit streamingPreviewChanged();
    });

    connect(&m_proc, &QProcess::readyReadStandardError, this, [this]() {
        m_stderrAccum.append(stripAnsi(QString::fromUtf8(m_proc.readAllStandardError())));
    });

    connect(&m_proc, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
            this, &AgentClient::handleFinished);

    connect(&m_proc, &QProcess::errorOccurred, this, [this](QProcess::ProcessError err) {
        if (err == QProcess::FailedToStart) {
            m_timeoutTimer.stop();
            setError(QStringLiteral("Failed to start Omarchy agent process: ") + m_proc.errorString());
            emit busyChanged();
        }
    });
}

AgentClient::~AgentClient() {
    cancel();
}

QString AgentClient::stripAnsi(const QString &raw) {
    static const QRegularExpression ansiRe(QStringLiteral("\\x1B\\[[0-9;?]*[ -/]*[@-~]"));
    QString out = raw;
    out.remove(ansiRe);
    return out;
}

void AgentClient::applyAgentInfo(const QVariantMap &info) {
    m_activeAgentId = info.value(QStringLiteral("effectiveAgent")).toString();
    const QString name = info.value(QStringLiteral("effectiveAgentName")).toString();
    m_activeAgentName = name.isEmpty() ? QStringLiteral("Omarchy Agent") : name;
    const QString pref = info.value(QStringLiteral("preferredAgent")).toString();
    m_preferredAgent = pref.isEmpty() ? QStringLiteral("default") : pref;
    m_omarchyAvailable = info.value(QStringLiteral("omarchyAvailable")).toBool();
    m_availableAgents = info.value(QStringLiteral("agents")).toList();
    emit agentInfoChanged();
}

void AgentClient::setError(const QString &err) {
    if (m_errorText != err) {
        m_errorText = err;
        emit errorTextChanged();
    }
}

void AgentClient::appendMessage(const QString &role, const QString &sender, const QString &text,
                                const QVariantMap &plan, const QVariantList &links) {
    QVariantMap entry;
    entry.insert(QStringLiteral("role"), role);
    entry.insert(QStringLiteral("sender"), sender);
    entry.insert(QStringLiteral("content"), text);
    entry.insert(QStringLiteral("time"), QDateTime::currentDateTime().toString(QStringLiteral("HH:mm")));
    if (!plan.isEmpty()) entry.insert(QStringLiteral("plan"), plan);
    if (!links.isEmpty()) entry.insert(QStringLiteral("links"), links);
    m_messages.append(entry);
    emit messagesChanged();
}

void AgentClient::clearConversation() {
    cancel();
    m_messages.clear();
    m_streamingPreview.clear();
    setError(QString());
    emit streamingPreviewChanged();
    emit messagesChanged();
}

void AgentClient::cancel() {
    m_timeoutTimer.stop();
    if (m_proc.state() != QProcess::NotRunning) {
        m_proc.terminate();
        if (!m_proc.waitForFinished(1000)) {
            m_proc.kill();
            m_proc.waitForFinished(400);
        }
        m_streamingPreview.clear();
        emit streamingPreviewChanged();
        emit busyChanged();
    }
}

QVariantMap AgentClient::extractJsonFence(const QString &markdown, QString *cleanedMarkdown) {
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

QString AgentClient::composeChatPrompt(const QString &userPrompt, const QVariantMap &contextPayload) {
    const QString systemPrompt = contextPayload.value(QStringLiteral("systemPrompt")).toString();
    const QVariantMap ctxObj = contextPayload.value(QStringLiteral("context")).toMap();
    const QString ctxCompact = QString::fromUtf8(
        QJsonDocument::fromVariant(ctxObj).toJson(QJsonDocument::Compact)
    );
    m_lastPayloadPreview = QString::fromUtf8(
        QJsonDocument::fromVariant(ctxObj).toJson(QJsonDocument::Indented)
    );
    emit lastPayloadPreviewChanged();

    QString history;
    const int startIdx = qMax(0, m_messages.size() - 4);
    for (int i = startIdx; i < m_messages.size(); ++i) {
        const QVariantMap m = m_messages.at(i).toMap();
        history += QStringLiteral("[%1]: %2\n")
            .arg(m.value(QStringLiteral("role")).toString(),
                 m.value(QStringLiteral("content")).toString().left(600));
    }

    QString full = systemPrompt
        + QStringLiteral("\nLIVE REDACTED DESKTOP CONTEXT:\n") + ctxCompact + QStringLiteral("\n\n");
    if (!history.isEmpty()) {
        full += QStringLiteral("RECENT CONVERSATION:\n") + history + QStringLiteral("\n");
    }
    full += QStringLiteral("USER REQUEST:\n") + userPrompt.trimmed();
    return full;
}

QString AgentClient::composeAuditPrompt(const QVariantMap &contextPayload) {
    const QString auditAsk = QStringLiteral(
        "Audit my Omarchy Linux desktop setup using my real hardware profile and active settings. "
        "Identify the highest-impact performance, responsiveness, battery/thermal, and workflow improvements "
        "across Omarchy system modules and my installed apps. "
        "Explain each trade-off concisely and include a validated ```omadots-plan JSON block with concrete, safe changes."
    );
    return composeChatPrompt(auditAsk, contextPayload);
}

void AgentClient::runResolved(const QString &mode, const QString &displayUserText,
                              const QString &agentName, const QStringList &headlessArgv,
                              const QString &contextPreview) {
    if (!contextPreview.isEmpty()) {
        m_lastPayloadPreview = contextPreview;
        emit lastPayloadPreviewChanged();
    }
    if (headlessArgv.isEmpty()) {
        setError(QStringLiteral("No Omarchy agent command available."));
        return;
    }
    cancel();
    setError(QString());

    m_activeMode = mode;
    m_activeRunAgentName = agentName.isEmpty() ? m_activeAgentName : agentName;
    m_stdoutAccum.clear();
    m_stderrAccum.clear();
    m_streamingPreview.clear();
    emit streamingPreviewChanged();

    if (!displayUserText.trimmed().isEmpty()) {
        appendMessage(QStringLiteral("user"), QStringLiteral("You"), displayUserText.trimmed());
    }

    m_proc.start(headlessArgv.first(), headlessArgv.mid(1));
    m_proc.closeWriteChannel();
    m_timeoutTimer.start();
    emit busyChanged();
}

void AgentClient::handleFinished(int exitCode, QProcess::ExitStatus status) {
    m_timeoutTimer.stop();
    m_streamingPreview.clear();
    emit streamingPreviewChanged();
    emit busyChanged();

    const QString rawOut = m_stdoutAccum.trimmed();
    const QString rawErr = m_stderrAccum.trimmed();

    if (status != QProcess::NormalExit || exitCode != 0) {
        const QString detail = !rawErr.isEmpty() ? rawErr.left(260)
                             : (!rawOut.isEmpty() ? rawOut.left(260)
                                : QStringLiteral("Exited with code %1").arg(exitCode));
        setError(QStringLiteral("%1 failed: %2").arg(m_activeRunAgentName, detail));
        return;
    }

    if (rawOut.isEmpty()) {
        setError(QStringLiteral("%1 returned an empty response.").arg(m_activeRunAgentName));
        return;
    }

    QString cleaned;
    const QVariantMap extracted = extractJsonFence(rawOut, &cleaned);

    if (m_activeMode == QStringLiteral("schema")) {
        if (!extracted.isEmpty() && extracted.contains(QStringLiteral("schema"))) {
            appendMessage(QStringLiteral("assistant"), m_activeRunAgentName,
                          QStringLiteral("Generated visual controls schema — validating and installing."));
            emit schemaGenerated(extracted);
        } else {
            appendMessage(QStringLiteral("assistant"), m_activeRunAgentName, rawOut);
            setError(QStringLiteral("%1 did not return a valid schema JSON block.").arg(m_activeRunAgentName));
        }
        return;
    }

    QVariantList links;
    if (extracted.contains(QStringLiteral("links"))) {
        links = extracted.value(QStringLiteral("links")).toList();
    }
    appendMessage(QStringLiteral("assistant"), m_activeRunAgentName,
                  cleaned.isEmpty() ? QStringLiteral("Here is a proposed optimization plan:") : cleaned,
                  extracted, links);
    if (!extracted.isEmpty() && !extracted.value(QStringLiteral("changes")).toList().isEmpty()) {
        emit planExtracted(extracted);
    }
}

void AgentClient::openInTerminal(const QString &prompt) {
    if (QStandardPaths::findExecutable(QStringLiteral("omarchy")).isEmpty()) {
        setError(QStringLiteral("`omarchy` CLI not found in PATH."));
        return;
    }
    if (!prompt.trimmed().isEmpty()) {
        QProcess::startDetached(QStringLiteral("omarchy"), {QStringLiteral("agent"), QStringLiteral("prompt"), prompt.trimmed()});
    } else if (!m_activeAgentId.isEmpty() && m_preferredAgent != QStringLiteral("default")) {
        QProcess::startDetached(QStringLiteral("omarchy"), {QStringLiteral("agent"), QStringLiteral("--agent"), m_activeAgentId});
    } else {
        QProcess::startDetached(QStringLiteral("omarchy"), {QStringLiteral("agent")});
    }
}

void AgentClient::openAccountSignIn(const QString &provider) {
    if (QStandardPaths::findExecutable(QStringLiteral("omarchy")).isEmpty()) {
        setError(QStringLiteral("`omarchy` CLI not found in PATH."));
        return;
    }
    QStringList args = {QStringLiteral("agent"), QStringLiteral("account"), QStringLiteral("add")};
    if (!provider.trimmed().isEmpty()) {
        args.append(provider.trimmed());
    }
    if (!QStandardPaths::findExecutable(QStringLiteral("xdg-terminal-exec")).isEmpty()) {
        QStringList termArgs = {QStringLiteral("omarchy")};
        termArgs.append(args);
        QProcess::startDetached(QStringLiteral("xdg-terminal-exec"), termArgs);
    } else {
        QProcess::startDetached(QStringLiteral("omarchy"), args);
    }
}
