#pragma once

#include <QObject>
#include <QProcess>
#include <QString>
#include <QStringList>

class CommandRunner : public QObject {
    Q_OBJECT

    Q_PROPERTY(bool running READ running NOTIFY runningChanged)
    Q_PROPERTY(QString activeLabel READ activeLabel NOTIFY runningChanged)
    Q_PROPERTY(QString activeCommand READ activeCommand NOTIFY runningChanged)
    Q_PROPERTY(QString outputText READ outputText NOTIFY outputChanged)
    Q_PROPERTY(int lastExitCode READ lastExitCode NOTIFY finishedSignal)

public:
    explicit CommandRunner(QObject *parent = nullptr);
    ~CommandRunner() override;

    bool running() const { return m_proc.state() != QProcess::NotRunning; }
    QString activeLabel() const { return m_activeLabel; }
    QString activeCommand() const { return m_activeCommand; }
    QString outputText() const { return m_output; }
    int lastExitCode() const { return m_lastExitCode; }

    Q_INVOKABLE bool runCommand(const QString &label, const QStringList &argv);
    Q_INVOKABLE void clearOutput();
    Q_INVOKABLE void cancel();

signals:
    void runningChanged();
    void outputChanged();
    void finishedSignal(int exitCode, bool ok, const QString &label);

private:
    void appendChunk(const QByteArray &data);

    QProcess m_proc;
    QString m_activeLabel;
    QString m_activeCommand;
    QString m_output;
    int m_lastExitCode = 0;
};
