#include "status.h"
#include <KFileItem>
#include <KFileItemActions>
#include <KFileItemListProperties>
#include <KOverlayIconPlugin>
#include <QApplication>
#include <QCryptographicHash>
#include <QMenu>
#include <QFileInfo>
#include <QPluginLoader>
#include <QJsonArray>
#include <QDebug>

static int menuCount(const QString &path, bool folder)
{
    KFileItemList items;
    items << KFileItem(QUrl::fromLocalFile(path), folder ? "inode/directory" : "text/plain", folder ? S_IFDIR : S_IFREG);
    KFileItemActions actions;
    actions.setItemListProperties(KFileItemListProperties(items));
    QMenu menu;
    actions.addActionsTo(&menu, KFileItemActions::MenuActionSource::Plugins);
    int count = 0;
    for (auto *item : menu.actions()) {
        if (item->text().contains("Google") || item->text().contains("下载独立副本"))
            count++;
    }
    return count;
}

int main(int argc, char **argv)
{
    QApplication app(argc, argv);
    if (argc != 2 || !qEnvironmentVariableIsSet("NIX_BUILD_TOP"))
        return 1;
    const auto root = Cloud::root();
    const auto dir = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
    QCoreApplication::addLibraryPath(argv[1]);
    QDir().mkpath(root);
    QFile(root + "/sample.txt").open(QFile::WriteOnly);
    const int files = menuCount(root + "/sample.txt", false);
    const int folders = menuCount(root, true);
    const int unrelated = menuCount(root + "-other", true);
    qInfo() << "cloud menu actions:" << files << folders << unrelated;
    if (files != 2 || folders != 1 || unrelated != 0)
        return 2;

    auto write = [dir](const QString &name, QJsonObject data) {
        data["at"] = QDateTime::currentSecsSinceEpoch();
        QFile file(dir + "/" + name);
        if (file.open(QFile::WriteOnly))
            file.write(QJsonDocument(data).toJson());
    };
    write("rclone-monitor.json", {{"available", true}, {"alarm", "rate"}, {"mount", root}});
    const auto key = QCryptographicHash::hash("sample.txt", QCryptographicHash::Sha256).toHex();
    write("warden-local-queue.json", {{"pending", QJsonArray{QString::fromLatin1(key)}}});
    QPluginLoader loader(QString::fromLocal8Bit(argv[1]) + "/kf6/overlayicon/libwardenoverlay.so");
    auto *plugin = qobject_cast<KOverlayIconPlugin *>(loader.instance());
    if (!plugin)
        return 3;
    const auto folder = QUrl::fromLocalFile(root);
    const QStringList states{"waiting", "upload", "download", "sync", "failed", "done"};
    QJsonObject items;
    for (const auto &state : states) {
        const auto relative = "Documents/测试/" + state;
        const auto digest = QCryptographicHash::hash(relative.toUtf8(), QCryptographicHash::Sha256).toHex();
        items[QString::fromLatin1(digest)] = state;
        plugin->getOverlays(QUrl::fromLocalFile(QDir::homePath() + "/" + relative));
    }
    write("warden-drive-badges.json", {{"items", items}});
    plugin->getOverlays(folder);
    app.processEvents();
    if (!plugin->getOverlays(folder).contains("emblem-warning")
        || !plugin->getOverlays(QUrl::fromLocalFile(root + "/sample.txt")).contains("emblem-synchronizing-symbolic")
        || !plugin->getOverlays(QUrl::fromLocalFile(root + "/unrelated")).isEmpty())
        return 4;
    for (const auto &state : states) {
        const auto url = QUrl::fromLocalFile(QDir::homePath() + "/Documents/测试/" + state);
        const auto icon = plugin->getOverlays(url).value(0);
        if (QFileInfo(icon).baseName() != state || !QFile::exists(icon))
            return 5;
    }
    if (!plugin->getOverlays(QUrl::fromLocalFile(QDir::homePath() + "/Documents/other/upload")).isEmpty()
        || !plugin->getOverlays(QUrl("sftp://example.invalid/Documents/测试/upload")).isEmpty())
        return 6;
    qInfo() << "cloud overlay checks passed";
}
