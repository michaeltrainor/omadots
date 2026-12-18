#include "EngineClient.h"

#include <QCoreApplication>
#include <QDesktopServices>
#include <QDir>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
#include <QUrl>

EngineClient::EngineClient(QObject *parent)
    : QObject(parent) {
    m_enginePath = resolveEnginePath();
    connect(&m_proc, &QProcess::readyReadStandardOutput, this, &EngineClient::handleStdout);
    connect(&m_proc, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
            this, &EngineClient::handleFinished);
    connect(&m_proc, &QProcess::errorOccurred, this, [this](QProcess::ProcessError) {
        if (!m_stopping) {
            emit engineError(QStringLiteral("Engine process error: ") + m_proc.errorString());
        }
    });
    ensureRunning();
}

EngineClient::~EngineClient() {
    m_stopping = true;
    if (m_proc.state() != QProcess::NotRunning) {
        m_proc.closeWriteChannel();
        if (!m_proc.waitForFinished(1200)) {
            m_proc.kill();
            m_proc.waitForFinished(400);
        }
    }
}

QString EngineClient::resolveEnginePath() const {
    const QString envOverride = qEnvironmentVariable("OMADOTS_ENGINE_PATH");
    if (!envOverride.isEmpty() && QFileInfo::exists(envOverride)) {
        return envOverride;
    }

    const QString exeDir = QCoreApplication::applicationDirPath();
    const QStringList candidates = {
        exeDir + QStringLiteral("/../share/omadots/dotfiles_engine.py"),
        exeDir + QStringLiteral("/../dotfiles_engine.py"),
        QStringLiteral(OMADOTS_SOURCE_DIR) + QStringLiteral("/dotfiles_engine.py"),
        QDir::homePath() + QStringLiteral("/.local/share/omadots/dotfiles_engine.py"),
        QDir::homePath() + QStringLiteral("/.config/omarchy/plugins/mtd3v.dotfiles/dotfiles_engine.py"),
        exeDir + QStringLiteral("/dotfiles_engine.py"),
    };
    for (const QString &cand : candidates) {
        if (QFileInfo::exists(cand)) {
            return QFileInfo(cand).canonicalFilePath();
        }
    }
    return QStringLiteral(OMADOTS_SOURCE_DIR) + QStringLiteral("/dotfiles_engine.py");
}

void EngineClient::ensureRunning() {
    if (m_stopping || m_proc.state() != QProcess::NotRunning) {
        return;
    }
    m_readBuf.clear();
    m_proc.setProcessChannelMode(QProcess::SeparateChannels);
    m_proc.start(QStringLiteral("python3"), {m_enginePath, QStringLiteral("serve")});
    if (m_proc.waitForStarted(3000)) {
        if (!m_ready) {
            m_ready = true;
            emit readyChanged();
        }
    } else {
        emit engineError(QStringLiteral("Failed to launch dotfiles_engine.py at ") + m_enginePath);
    }
}

int EngineClient::call(const QString &opTag, const QStringList &argv) {
    ensureRunning();
    const int reqId = m_nextId++;
    const bool wasBusy = busy();
    m_pending.insert(reqId, PendingReq{opTag});
    if (!wasBusy) emit busyChanged();

    QJsonArray arr;
    for (const QString &a : argv) {
        arr.append(a);
    }
    QJsonObject req;
    req.insert(QStringLiteral("reqId"), reqId);
    req.insert(QStringLiteral("argv"), arr);

    const QByteArray line = QJsonDocument(req).toJson(QJsonDocument::Compact) + '\n';
    if (m_proc.state() == QProcess::Running) {
        m_proc.write(line);
    } else {
        m_pending.remove(reqId);
        if (!busy()) emit busyChanged();
        QVariantMap err;
        err.insert(QStringLiteral("ok"), false);
        err.insert(QStringLiteral("error"), QStringLiteral("Settings engine is not running"));
        emit responseReceived(reqId, opTag, err);
    }
    return reqId;
}

void EngineClient::handleStdout() {
    m_readBuf.append(m_proc.readAllStandardOutput());
    while (true) {
        const int nl = m_readBuf.indexOf('\n');
        if (nl < 0) break;
        const QByteArray line = m_readBuf.left(nl).trimmed();
        m_readBuf.remove(0, nl + 1);
        if (line.isEmpty()) continue;

        QJsonParseError err{};
        const QJsonDocument doc = QJsonDocument::fromJson(line, &err);
        if (err.error != QJsonParseError::NoError || !doc.isObject()) {
            continue;
        }
        const QJsonObject obj = doc.object();
        const int reqId = obj.value(QStringLiteral("reqId")).toInt(-1);
        const QVariantMap payload = obj.value(QStringLiteral("payload")).toObject().toVariantMap();
        const auto it = m_pending.find(reqId);
        if (it != m_pending.end()) {
            const QString opTag = it->opTag;
            m_pending.erase(it);
            if (!busy()) emit busyChanged();
            emit responseReceived(reqId, opTag, payload);
        }
    }
}

void EngineClient::handleFinished(int exitCode, QProcess::ExitStatus) {
    if (m_ready) {
        m_ready = false;
        emit readyChanged();
    }
    if (m_stopping) return;

    const auto leftover = m_pending;
    m_pending.clear();
    if (!leftover.isEmpty()) emit busyChanged();

    const QString stderrText = QString::fromUtf8(m_proc.readAllStandardError()).trimmed();
    for (auto it = leftover.constBegin(); it != leftover.constEnd(); ++it) {
        QVariantMap err;
        err.insert(QStringLiteral("ok"), false);
        err.insert(QStringLiteral("error"),
                   stderrText.isEmpty()
                       ? QStringLiteral("Engine exited unexpectedly (%1)").arg(exitCode)
                       : stderrText.left(240));
        emit responseReceived(it.key(), it->opTag, err);
    }
}

void EngineClient::openRawFile(const QString &filePath) {
    if (filePath.isEmpty()) return;
    if (!QStandardPaths::findExecutable(QStringLiteral("omarchy-launch-editor")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("omarchy-launch-editor"), {filePath});
        return;
    }
    QDesktopServices::openUrl(QUrl::fromLocalFile(filePath));
}

QString EngineClient::toJsonString(const QVariant &value) const {
    const QJsonDocument doc = QJsonDocument::fromVariant(value);
    return QString::fromUtf8(doc.toJson(QJsonDocument::Compact));
}

QVariant EngineClient::parseJson(const QString &jsonText) const {
    const QJsonDocument doc = QJsonDocument::fromJson(jsonText.toUtf8());
    return doc.toVariant();
}
