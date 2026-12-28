#include "status.h"
#include <KAbstractFileItemActionPlugin>
#include <KFileItemListProperties>
#include <KPluginFactory>
#include <KIO/CopyJob>
#include <QAction>
#include <QDesktopServices>
#include <QIcon>

class CloudActions : public KFileItemActionPluginV2 {
    Q_OBJECT
public:
    explicit CloudActions(QObject *parent) : KFileItemActionPluginV2(parent) {}
    QList<QAction *> actionsForParent(const KFileItemListProperties &items, QObject *parent, const QUrl &) override
    {
        const auto urls = items.urlList();
        if (urls.isEmpty() || !std::all_of(urls.cbegin(), urls.cend(), Cloud::contains))
            return {};
        const auto data = Cloud::gateway();
        const auto n = data["waiting"].toInt() + data["active"].toInt();
        const auto source = data["direct"].toBool() ? QStringLiteral("直连") : QStringLiteral("网关");
        const QString state = data.isEmpty() ? QStringLiteral("状态未知") :
            !data["alarm"].toString().isEmpty() ? source + QStringLiteral("异常，待写回 %1 项").arg(n) :
            n ? source + QStringLiteral("待写回 %1 项").arg(n) : source + QStringLiteral("队列空闲");
        auto *web = new QAction(QIcon::fromTheme("folder-cloud"),
                                QStringLiteral("打开 Google 云端硬盘（%1）").arg(state), parent);
        connect(web, &QAction::triggered, web, [] {
            QDesktopServices::openUrl(QUrl("https://drive.google.com/drive/my-drive"));
        });
        const auto dest = QUrl::fromLocalFile(QStandardPaths::writableLocation(QStandardPaths::DownloadLocation));
        if (!items.isFile() || dest.isEmpty() || Cloud::contains(dest))
            return {web};
        auto *copy = new QAction(QIcon::fromTheme("folder-download"), QStringLiteral("下载独立副本到下载目录"), parent);
        connect(copy, &QAction::triggered, copy, [urls, dest] { KIO::copy(urls, dest); });
        return {web, copy};
    }
};
K_PLUGIN_CLASS_WITH_JSON(CloudActions, "actions.json")
#include "actions.moc"
