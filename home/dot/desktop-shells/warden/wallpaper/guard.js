// 在 DMS 的同一事件循环内核对实时状态并提交，避免 get 与 set 之间抢写。
function snapshot(s, settings, instance) {
    if (settings._hasLoaded !== true || settings._parseError !== false ||
        s._hasLoaded !== true || s._parseError !== false ||
        s._isReadOnly !== false || s._hasUnsavedChanges !== false ||
        s.perMonitorWallpaper !== false || s.perModeWallpaper !== false ||
        s.wallpaperCyclingEnabled !== false || s.wallpaperCyclingFolderPath !== "" ||
        s.wallpaperPathLight !== "" || s.wallpaperPathDark !== "")
        return null;
    for (const map of [s.monitorWallpapers, s.monitorWallpapersLight,
                       s.monitorWallpapersDark, s.monitorCyclingSettings]) {
        if (!map || typeof map !== "object" || Array.isArray(map) || Object.keys(map).length)
            return null;
    }
    if (!stillImage(s.wallpaperPath) || !Number.isInteger(s.wallpaperRevision))
        return null;
    return {path: s.wallpaperPath, instance, revision: s.wallpaperRevision};
}

function stillImage(path) {
    return typeof path === "string" && /^\/[^\r\n?#]+\.(png|jpe?g|webp|bmp)$/i.test(path);
}

function swap(s, settings, instance, request) {
    const current = snapshot(s, settings, instance);
    if (!current || current.instance !== request.instance || current.revision !== request.revision ||
        current.path !== request.path || !stillImage(request.target) || current.path === request.target)
        return null;
    s.setWallpaper(request.target);
    return snapshot(s, settings, instance);
}
