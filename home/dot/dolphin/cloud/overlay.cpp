#include "status.h"
#include "badges.h"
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
    TransferBadges badges;
    QJsonObject transfers;
    QHash<QString, QUrl> watched;
    qint64 paletteKey = 0;

    static QString keyFor(const QUrl &url)
    {
        if (!url.isLocalFile() || !url.host().isEmpty())
            return {};
        const auto prefix = QDir::homePath() + '/';
        const auto path = QDir::cleanPath(url.toLocalFile());
        if (!path.startsWith(prefix))
            return {};
        const auto relative = path.mid(prefix.size());
        static const QSet<QString> roots{"Share", "Pictures", "Videos", "Music", "Archive", "Documents"};
        if (!roots.contains(relative.section('/', 0, 0)))
            return {};
        return QString::fromLatin1(QCryptographicHash::hash(relative.toUtf8(), QCryptographicHash::Sha256).toHex());
    }

    QStringList transferIcons(const QString &key)
    {
        const auto icon = badges.icon(transfers.value(key).toString());
        return icon.isEmpty() ? QStringList{} : QStringList{icon};
    }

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
        if (!watched.isEmpty()) {
            // 没有新快照就撤下旧状态。只重绘发生变化的项目。
            const auto next = Cloud::read("warden-drive-badges.json", 10)["items"].toObject();
            const auto current = QGuiApplication::palette().cacheKey();
            const bool recolor = current != paletteKey;
            paletteKey = current;
            if (next != transfers || recolor) {
                const auto previous = transfers;
                transfers = next;
                const auto urls = watched;
                for (auto it = urls.cbegin(); it != urls.cend(); ++it) {
                    if ((recolor && transfers.contains(it.key())) || previous.value(it.key()) != transfers.value(it.key()))
                        Q_EMIT overlaysChanged(it.value(), transferIcons(it.key()));
                }
            }
        }
        if (visible.isEmpty())
            return;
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
        const auto key = keyFor(url);
        if (key.isEmpty() && !Cloud::contains(url))
            return {};
        if (!refresh.isActive()) {
            refresh.start(1500);
            QTimer::singleShot(0, this, &CloudOverlay::update);
        }
        if (!key.isEmpty()) {
            if (watched.size() >= 16384 && !watched.contains(key))
                watched.erase(watched.begin());
            watched.insert(key, url);
            return transferIcons(key);
        }
        if (visible.size() >= 4096)
            visible.clear();
        visible.insert(url);
        return icons(url);
    }
};
#include "overlay.moc"
