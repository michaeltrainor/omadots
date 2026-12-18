#pragma once

#include <QHash>
#include <QObject>
#include <QProcess>
#include <QString>
#include <QStringList>
#include <QVariantMap>

class EngineClient : public QObject {
    Q_OBJECT

    Q_PROPERTY(bool ready READ ready NOTIFY readyChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(QString enginePath READ enginePath CONSTANT)

public:
    explicit EngineClient(QObject *parent = nullptr);
    ~EngineClient() override;

    bool ready() const { return m_ready; }
    bool busy() const { return !m_pending.isEmpty(); }
    QString enginePath() const { return m_enginePath; }

    Q_INVOKABLE int call(const QString &opTag, const QStringList &argv);
    Q_INVOKABLE void openRawFile(const QString &filePath);
    Q_INVOKABLE QString toJsonString(const QVariant &value) const;
    Q_INVOKABLE QVariant parseJson(const QString &jsonText) const;

signals:
    void readyChanged();
    void busyChanged();
    void responseReceived(int reqId, const QString &opTag, const QVariantMap &payload);
    void engineError(const QString &message);

private:
    QString resolveEnginePath() const;
    void ensureRunning();
    void handleStdout();
    void handleFinished(int exitCode, QProcess::ExitStatus status);

    struct PendingReq {
        QString opTag;
    };

    QString m_enginePath;
    QProcess m_proc;
    QByteArray m_readBuf;
    QHash<int, PendingReq> m_pending;
    int m_nextId = 1;
    bool m_ready = false;
    bool m_stopping = false;
};
