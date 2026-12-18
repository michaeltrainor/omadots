#include "SingleInstance.h"

#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalSocket>

SingleInstance::SingleInstance(const QString &serverName, QObject *parent)
    : QObject(parent), m_serverName(serverName) {}

SingleInstance::~SingleInstance() {
    m_server.close();
}

bool SingleInstance::sendToRunningInstance(const QVariantMap &payload) {
    QLocalSocket socket;
    socket.connectToServer(m_serverName);
    if (!socket.waitForConnected(250)) {
        return false;
    }
    const QByteArray data = QJsonDocument::fromVariant(payload).toJson(QJsonDocument::Compact) + '\n';
    socket.write(data);
    socket.flush();
    socket.waitForBytesWritten(300);
    socket.disconnectFromServer();
    return true;
}

bool SingleInstance::startListening() {
    QLocalServer::removeServer(m_serverName);
    if (!m_server.listen(m_serverName)) {
        return false;
    }
    connect(&m_server, &QLocalServer::newConnection, this, [this]() {
        while (QLocalSocket *client = m_server.nextPendingConnection()) {
            connect(client, &QLocalSocket::readyRead, this, [this, client]() {
                const QByteArray raw = client->readAll().trimmed();
                const QJsonDocument doc = QJsonDocument::fromJson(raw);
                if (doc.isObject()) {
                    emit deepLinkReceived(doc.object().toVariantMap());
                }
            });
            connect(client, &QLocalSocket::disconnected, client, &QLocalSocket::deleteLater);
        }
    });
    return true;
}
