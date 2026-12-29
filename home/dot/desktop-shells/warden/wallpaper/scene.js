// 使用本地民用时间。每次重新求值，休眠或时区变更后无需补放错过的时段。
function sceneAt(date = new Date()) {
    const hour = date.getHours();
    if (!Number.isInteger(hour)) throw new RangeError("日期无效");
    if (hour < 5 || hour >= 20) return "Night";
    if (hour < 8) return "Dawn";
    if (hour < 17) return "Noon";
    return "Sunset";
}

if (typeof module !== "undefined") {
    module.exports = sceneAt;
    if (require.main === module) {
        const fs = require("node:fs");
        const file = require("node:path").join(__dirname, sceneAt() + ".png");
        fs.accessSync(file, fs.constants.R_OK);
        console.log(file);
    }
}
