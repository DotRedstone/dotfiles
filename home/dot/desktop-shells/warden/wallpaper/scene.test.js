const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const sceneAt = require("./scene.js");

for (const [hour, before, after] of [
    [0, "Night", "Night"], [5, "Night", "Dawn"], [8, "Dawn", "Noon"],
    [17, "Noon", "Sunset"], [20, "Sunset", "Night"],
]) {
    test("本地 " + hour + " 点前后", () => {
        const t = new Date(2026, 5, 3, hour).getTime();
        assert.equal(sceneAt(new Date(t - 1)), before);
        assert.equal(sceneAt(new Date(t)), after);
        assert.equal(sceneAt(new Date(t + 1)), after);
    });
}

test("四景尺寸与双屏居中覆盖", () => {
    for (const phase of ["Dawn", "Noon", "Sunset", "Night"]) {
        const png = fs.readFileSync(__dirname + "/" + phase + ".png");
        assert.equal(png.readUInt32BE(16), 3840);
        assert.equal(png.readUInt32BE(20), 2160);
    }
    for (const [width, height, scale] of [[1755,1097,1.75], [1600,1000,1], [2560,1440,1]]) {
        const zoom = Math.max(width / 3840, height / 2160);
        assert.ok(zoom * scale <= 1);
        // 原稿坐标以 800 为中心。检查双峰、日月和湖面亮部所在的横向范围。
        const visibleHalf = width / zoom / 2160 * 500;
        assert.ok(800 - visibleHalf < 291 && 800 + visibleHalf > 1311);
    }
});

test("手动选景后可恢复本地时间", () => {
    const buttons = ["", "Dawn", "Noon", "Sunset", "Night"].map(phase =>
        ({dataset: {phase}, setAttribute() {}}));
    const images = [{getAttribute() {}}, {getAttribute() {}}];
    const document = {
        images, querySelector: () => ({}),
        querySelectorAll: selector => selector === "button" ? buttons : [],
    };
    const html = fs.readFileSync(__dirname + "/preview.html", "utf8");
    const code = html.match(/<script>([\s\S]+?)<\/script>/)[1];
    const DateAtNoon = class extends Date { constructor() { super(2026, 5, 3, 12); } };
    require("node:vm").runInNewContext(code, {document, sceneAt, Date: DateAtNoon, setInterval() {}});
    for (const button of [...buttons, buttons[0]]) {
        button.onclick();
        for (const image of images) assert.equal(image.src, (button.dataset.phase || "Noon") + ".png");
    }
});
