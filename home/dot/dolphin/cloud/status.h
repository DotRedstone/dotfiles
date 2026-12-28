#pragma once
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
#include <QUrl>

namespace Cloud {
inline QString root() { return QDir::homePath() + "/Cloud"; }

inline bool contains(const QUrl &url)
{
    if (!url.isLocalFile() || !url.host().isEmpty())
        return false;
    const auto path = QDir::cleanPath(url.toLocalFile());
    return path == root() || path.startsWith(root() + '/');
}

// 只查用户运行目录中的短期快照，不在 Dolphin 主线程上访问挂载或网络。
inline QJsonObject read(const QString &name, int lifetime)
{
    const auto dir = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
    QFile file(dir + '/' + name);
    if (dir.isEmpty() || !file.open(QFile::ReadOnly) || file.size() > 1024 * 1024)
        return {};
    const auto data = QJsonDocument::fromJson(file.readAll()).object();
    const auto age = QDateTime::currentSecsSinceEpoch() - data["at"].toInteger();
    return age >= 0 && age <= lifetime ? data : QJsonObject{};
}

inline QJsonObject gateway()
{
    const auto data = read("rclone-monitor.json", 240);
    if (!data["available"].toBool() || data["mount"].toString() != root())
        return {};
    return data;
}
}
