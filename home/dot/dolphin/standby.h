#pragma once

#include <KWindowSystem>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusVirtualObject>
#include <QEventLoop>

// 待命时仅注册私有接口，不参与 FileManager1 或 Dolphin 标签页路由。
// 主窗口仍在主线程处理 Qt 事件，收到一次有效请求后才进入正常启动流程。
class WardenStandby final : public QDBusVirtualObject
{
public:
    bool waitForLaunch()
    {
        auto bus = QDBusConnection::sessionBus();
        const auto path = QStringLiteral("/Standby");
        if (!bus.registerVirtualObject(path, this) || !bus.registerService(name)) {
            return false;
        }
        loop.exec();
        bus.unregisterService(name);
        bus.unregisterObject(path);
        return launch;
    }

    QString introspect(const QString &) const override
    {
        return QStringLiteral("<interface name=\"in.warden.DolphinStandby\">"
                              "<method name=\"Reveal\"><arg type=\"s\" direction=\"in\"/></method>"
                              "<method name=\"Cancel\"/></interface>");
    }

    bool handleMessage(const QDBusMessage &msg, const QDBusConnection &bus) override
    {
        if (msg.interface() != name || consumed) {
            return false;
        }
        const bool reveal = msg.member() == QStringLiteral("Reveal") && msg.signature() == QStringLiteral("s");
        if (!reveal && !(msg.member() == QStringLiteral("Cancel") && msg.arguments().isEmpty())) {
            return false;
        }
        // 发送方若已超时并退回普通启动，迟到的请求不能再弹出第二个窗口。
        if (!bus.interface()->isServiceRegistered(msg.service()).value()) {
            return true;
        }
        consumed = true;
        if (reveal) {
            KWindowSystem::setCurrentXdgActivationToken(msg.arguments().first().toString());
            launch = true;
        }
        bus.send(msg.createReply());
        loop.quit();
        return true;
    }

private:
    const QString name = QStringLiteral("in.warden.DolphinStandby");
    QEventLoop loop;
    bool consumed = false;
    bool launch = false;
};
