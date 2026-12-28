#include "status.h"
#include <KOverlayIconPlugin>
#include <QCryptographicHash>
#include <QJsonArray>
#include <QSet>
#include <QTimer>

class CloudOverlay : public KOverlayIconPlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "org.kde.overlayicon.wardencloud")
    QSet<QString> pending;
    QSet<QUrl> visible;
    QString aggregate;
    QTimer refresh;

    QStringList icons(const QUrl &url) const
    {
        const auto path = QDir::cleanPath(url.toLocalFile());
        if (path == Cloud::root())
            return aggregate.isEmpty() ? QStringList{} : QStringList{aggregate};
        if (!pending.isEmpty()) {
            const auto relative = path.mid(Cloud::root().size() + 1);
            const auto key = QCryptographicHash::hash(relative.toUtf8(), QCryptographicHash::Sha256).toHex();
            if (pending.contains(QString::fromLatin1(key)))
                return {"emblem-synchronizing-symbolic"};
        }
        return {};
    }

    void update()
    {
        QSet<QString> next;
        const auto entries = Cloud::read("warden-local-queue.json", 20)["pending"].toArray();
        for (const auto &entry : entries)
            next.insert(entry.toString());
        const auto data = Cloud::gateway();
        // 网关只知道总数，不能将其告警归到某一个文件。
        const QString badge = !data["alarm"].toString().isEmpty() ? "emblem-warning" :
            data["waiting"].toInt() || data["active"].toInt() || !next.isEmpty() ? "emblem-synchronizing-symbolic" : "";
        if (next == pending && badge == aggregate)
            return;
        pending = next;
        aggregate = badge;
        const auto items = visible;
        for (const auto &url : items)
            Q_EMIT overlaysChanged(url, icons(url));
    }

public:
    CloudOverlay()
    {
        connect(&refresh, &QTimer::timeout, this, &CloudOverlay::update);
    }

    QStringList getOverlays(const QUrl &url) override
    {
        if (!Cloud::contains(url))
            return {};
        if (!refresh.isActive()) {
            refresh.start(4000);
            QTimer::singleShot(0, this, &CloudOverlay::update);
        }
        if (visible.size() >= 4096)
            visible.clear();
        visible.insert(url);
        return icons(url);
    }
};
#include "overlay.moc"
