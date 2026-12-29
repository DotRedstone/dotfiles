// 合成色与文字标记只用于展示布局，位置来自 DMS 的 overflow 和 grid 结果。
export function preview({ screens, old, preset, bar, center, docks }) {
  const six = preset.controlCenterColumns === 6;
  const ink = "#20222e",
    muted = "#56596c",
    primary = "#5056a1",
    on = "#ffffff",
    surface = "#f6f5fc",
    chip = "#e7e8f3",
    accent = "#dedfff",
    secondary = "#c6ebdf";
  let svg = '<svg xmlns="http://www.w3.org/2000/svg" width="1875" height="1820" font-family="sans-serif">';
  function box(x, y, w, h, r, fill) {
    svg += `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${r}" fill="${fill}"/>`;
  }
  function text(x, y, label, size = 18, color = ink, anchor = "start") {
    svg += `<text x="${x}" y="${y}" text-anchor="${anchor}" font-size="${size}" fill="${color}">${label}</text>`;
  }
  const labels = {
    launcherButton: "启",
    workspaceSwitcher: "工作区",
    focusedWindow: "合成长标题…",
    music: "媒体控制",
    githubHeatmapRevive: "热力图",
    orcaStatus: "Orca",
    clock: "周三  09:41",
    dankKDEConnect: "互联",
    dmsScreenshot: "截图",
    plugin_dmsScreenshot: "截图",
    clipboard: "剪贴",
    rclone: "云盘",
    easytier: "组网",
    fcitx5Indicator: "中",
    systemTray: "系统托盘",
    cpuUsage: "CPU",
    memUsage: "内存",
    notificationButton: "通知",
    battery: "76%",
    controlCenterButton: "控制中心",
    more: "⋯",
    user: "示例用户",
    settings: "设置",
    edit: "编辑",
    lock: "锁定",
    power: "电源",
    wifi: "无线网络",
    bluetooth: "蓝牙",
    doNotDisturb: "勿扰",
    nightMode: "夜灯",
    brightnessSlider: "亮度",
    volumeSlider: "音量",
    audioOutput: "音频输出",
    audioInput: "麦克风",
    quickTiles: "磁盘 · 应用",
    darkMode: "深色",
    idleInhibitor: "常亮",
    builtin_vpn: "VPN",
    plugin_easytier: "组网",
    wardenMedia: "媒体播放",
  };
  box(0, 0, 1875, 1820, 0, surface);
  const variant = six && "row" in old.controlCenterWidgets[0] ? "六列固定坐标" : "六列";
  text(60, 66, "Warden   /   双屏布局对照" + (six ? "    ·    " + variant : ""), 38);
  text(1815, 62, "DMS 2    ·    合成宽度与色板    ·    文字代替图标    ·    非桌面截图", 20, muted, "end");
  screens.forEach((screen, i) => {
    const [width, height, dpr] = screen;
    const top = 125 + i * 390;
    text(60, top, `${i ? "外屏" : "内屏"}    ${width} × ${height}    /    ${dpr}×`, 26, primary);
    for (const [j, data] of [old, preset].entries()) {
      const busy = bar(data, screen, true);
      const idle = bar(data, screen, false, [], busy.hidden);
      [idle, busy].forEach(({ visible, more }, k) => {
        const y = top + 34 + (k * 2 + j) * 82;
        text(60, y, `${j ? "新" : "原"}   /   ${k ? "忙碌" : "空闲"}`, 18, j ? primary : muted);
        text(216, y, "更多  ·  " + (more.map((id) => labels[id]).join("   ") || "无"), 17, muted);
        const scale = 1755 / width;
        svg += `<g transform="translate(60 ${y + 11}) scale(${scale})">`;
        box(0, 0, width, 46, 18, on);
        for (const { id, x, w } of visible) {
          const strong = id === "clock" || id === "more";
          const fill = strong ? primary : ["rclone", "easytier", "fcitx5Indicator"].includes(id) ? secondary : chip;
          box(x, 7, w, 32, 16, fill);
          text(x + w / 2, 28, labels[id], Math.min(16, (w - 5) / labels[id].length), strong ? on : ink, "middle");
        }
        svg += "</g>";
      });
    }
  });
  [old, preset].forEach((data, i) => {
    const x = 60 + i * (six ? 540 : 628);
    const cc = center(data, true);
    text(x, 919, i ? "新   /   控制中心" : "原   /   控制中心", 25, primary);
    text(
      x,
      957,
      `空闲 ${center(data, false).height}    ·    播放 ${cc.height}    ·    亮度详情样本 ${cc.expanded} px`,
      18,
      muted,
    );
    box(x, 980, cc.width, cc.height, 30, on);
    for (const s of cc.slots) {
      const tile = data.controlCenterWidgets.find((t) => t.id === s.id);
      const active = ["wifi", "nightMode"].includes(s.id);
      const pad = tile.small && s.h === 64 ? 8 : 0;
      const radius = tile.wardenTile ? (active ? 18 : 32) : s.id === "wardenMedia" ? 22 : Math.min(32, s.h / 2 - pad);
      const left = x + 16 + s.x,
        top = 996 + s.y;
      box(left, top + pad, s.w, s.h - 2 * pad, radius, active ? primary : s.id === "wardenMedia" ? accent : chip);
      if (s.id.endsWith("Slider")) {
        const track = s.w - 133;
        box(left + 100, top + 19, track, 10, 5, on);
        box(left + 100, top + 19, track * (s.id === "volumeSlider" ? 0.685 : 0.402), 10, 5, primary);
      }
      text(
        left + (s.id.endsWith("Slider") ? 50 : s.w / 2),
        top + s.h / 2 + 6,
        labels[s.id],
        s.w < 80 ? 16 : 19,
        active ? on : ink,
        "middle",
      );
    }
  });
  if (six) {
    text(1140, 919, "顶栏   /   双屏共用一条全宽栏", 25, primary);
    [
      "时钟独自居中，输入状态与标题相邻，截图保留直达入口。",
      "标题上限从 456 降至 288 px，CPU 和内存放入左侧更多。",
      "空间不足时先压缩标题和媒体，再按碰撞区域收纳组件。",
      "托盘过宽时可移入更多。停用栏和 Dock 固定项分离保持原样。",
    ].forEach((line, i) => text(1140, 980 + i * 46, line, 20, muted));
    text(1140, 1240, "控制中心   /   六列", 25, primary);
    [
      "亮度保留 6.5 列的保存值，六列网格显示为整行。",
      "音频输出与麦克风紧随音量，磁盘与应用保留在同一快捷组。",
      "截图、锁定和编辑同排，媒体置底，空闲时仅占一行。",
      "列宽 64 px，间距 8 px。展开亮度详情时内屏需滚动，外屏可容纳。",
    ].forEach((line, i) => text(1140, 1300 + i * 46, line, 20, muted));
    return svg + "</svg>";
  }
  text(1320, 919, "Dock   /   固定与运行", 25, primary);
  text(1320, 957, "按应用分组开启，两个固定项、四个窗口", 18, muted);
  docks.forEach((items, i) => {
    const y = 1012 + i * 150;
    text(1320, y, `${i ? "新" : "原"}   /   ${items.length} 个入口`, 21);
    items.forEach(({ appId, isPinned, windowCount }, j) => {
      const x = 1320 + j * 82;
      box(x, y + 22, 74, 74, 24, isPinned ? accent : chip);
      text(
        x + 37,
        y + 61,
        appId.includes("wechat") ? "微信" : appId.includes("zen") ? "Zen" : "示例",
        18,
        ink,
        "middle",
      );
      for (let n = 0; n < windowCount; n++) box(x + 34 + 10 * (n - (windowCount - 1) / 2), y + 76, 6, 6, 3, primary);
    });
  });
  text(1320, 1296, "浅紫为固定项，圆点为运行窗口。", 19, muted);
  text(1320, 1336, "关闭按应用分组时，新布局保留四个窗口入口。", 19, muted);
  text(1320, 1430, "控制中心   /   8 列", 25, primary);
  [
    "首行集中编辑、设置、锁定和电源。",
    "四个主开关沿用原生激活与静止圆角。",
    "音频设备紧随音量，媒体伸缩不挤动上方操作。",
    "磁盘与运行应用仍共用一个快捷组。",
    "合成详情展开 472 px，内屏需滚动。",
  ].forEach((line, i) => text(1320, 1480 + i * 48, line, 19, muted));
  return svg + "</svg>";
}
