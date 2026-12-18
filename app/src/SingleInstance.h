#pragma once

#include <QLocalServer>
#include <QObject>
#include <QString>
#include <QVariantMap>

class SingleInstance : public QObject {
    Q_OBJECT

public:
    explicit SingleInstance(const QString &serverName, QObject *parent = nullptr);
    ~SingleInstance() override;

    // Returns true if an existing instance accepted the message (caller should exit).
    bool sendToRunningInstance(const QVariantMap &payload);
    bool startListening();

signals:
    void deepLinkReceived(const QVariantMap &payload);

private:
    QString m_serverName;
    QLocalServer m_server;
};
