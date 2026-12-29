#pragma once

#include <QGuiApplication>
#include <QPalette>
#include <QSet>
#include <QString>

// 两套资源随插件安装。路径区分明暗模式，避免复用另一种配色的 QIcon 缓存。
class TransferBadges {
public:
    QString icon(const QString &state) const
    {
        static const QSet<QString> known{"waiting", "upload", "download", "sync", "failed", "done"};
        if (!known.contains(state))
            return {};
        const auto base = QGuiApplication::palette().color(QPalette::Base);
        return QStringLiteral(TRANSFER_ICONS) + (base.lightness() < 128 ? "/dark/" : "/light/") + state + ".svg";
    }
};
