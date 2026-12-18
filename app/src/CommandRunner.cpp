#include "CommandRunner.h"

#include <QRegularExpression>

namespace {
constexpr int MAX_LOG_CHARS = 64000;

QString stripAnsi(const QString &in) {
    static const QRegularExpression ansiRe(QStringLiteral("\\x1B\\[[0-9;?]*[ -/]*[@-~]"));
    QString out = in;
    out.remove(ansiRe);
    return out;
}
}

CommandRunner::CommandRunner(QObject *parent)
    : QObject(parent) {
    m_proc.setProcessChannelMode(QProcess::MergedChannels);
    connect(&m_proc, &QProcess::readyReadStandardOutput, this, [this]() {
        appendChunk(m_proc.readAllStandardOutput());
    });
    connect(&m_proc, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
            this, [this](int exitCode, QProcess::ExitStatus status) {
                m_lastExitCode = exitCode;
                const bool ok = (status == QProcess::NormalExit && exitCode == 0);
                appendChunk(QStringLiteral("\n--- %1 (exit %2) ---\n")
                                .arg(ok ? QStringLiteral("Completed") : QStringLiteral("Failed"))
                                .arg(exitCode)
                                .toUtf8());
                emit runningChanged();
                emit finishedSignal(exitCode, ok, m_activeLabel);
            });
    connect(&m_proc, &QProcess::errorOccurred, this, [this](QProcess::ProcessError) {
        appendChunk(QStringLiteral("\n[Error] %1\n").arg(m_proc.errorString()).toUtf8());
        emit runningChanged();
    });
}

CommandRunner::~CommandRunner() {
    cancel();
}

void CommandRunner::appendChunk(const QByteArray &data) {
    const QString text = stripAnsi(QString::fromUtf8(data));
    m_output.append(text);
    if (m_output.size() > MAX_LOG_CHARS) {
        m_output = m_output.right(MAX_LOG_CHARS);
    }
    emit outputChanged();
}

bool CommandRunner::runCommand(const QString &label, const QStringList &argv) {
    if (running() || argv.isEmpty()) {
        return false;
    }
    m_activeLabel = label;
    m_activeCommand = argv.join(QLatin1Char(' '));
    m_output = QStringLiteral("$ %1\n").arg(m_activeCommand);
    emit outputChanged();
    m_proc.start(argv.first(), argv.mid(1));
    emit runningChanged();
    return true;
}

void CommandRunner::clearOutput() {
    if (running()) return;
    m_output.clear();
    m_activeLabel.clear();
    m_activeCommand.clear();
    emit outputChanged();
    emit runningChanged();
}

void CommandRunner::cancel() {
    if (m_proc.state() != QProcess::NotRunning) {
        m_proc.terminate();
        if (!m_proc.waitForFinished(1200)) {
            m_proc.kill();
            m_proc.waitForFinished(400);
        }
        emit runningChanged();
    }
}
