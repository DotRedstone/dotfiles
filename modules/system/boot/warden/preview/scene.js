// 只记录绘制指令。QJSEngine 没有系统、文件或设备接口。
var global = this;
var Window = {
    GetX: () => 0, GetY: () => 0,
    GetWidth: () => screenWidth, GetHeight: () => screenHeight
};
var Plymouth = {
    GetMode: () => "boot",
    SetBootProgressFunction: fn => global.advance = fn,
    SetRefreshFunction: fn => global.tick = fn
};
Math.Int = Math.trunc;
Math.Sin = Math.sin;
function Image(path, width, height, angle) {
    return {
        name: path.split("/").pop(),
        width: Math.trunc(width || 1920), height: Math.trunc(height || 1080),
        angle: angle || 0,
        GetWidth() { return this.width; },
        GetHeight() { return this.height; },
        Scale(w, h) { return Image(path, w, h); },
        Rotate(a) { return Image(path, this.width, this.height, a); }
    };
}
Image.Text = () => Image("text", textWidth, textHeight);
var sprites = [];
function Sprite(image) {
    var sprite = {
        image, x: 0, y: 0, z: 0, opacity: 1,
        SetPosition(x, y, z) { this.x = x; this.y = y; this.z = z; },
        SetZ(z) { this.z = z; },
        SetImage(image) { this.image = image; },
        SetOpacity(opacity) { this.opacity = opacity; }
    };
    sprites.push(sprite);
    return sprite;
}
