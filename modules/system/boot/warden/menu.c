#include <efi.h>
#include <efilib.h>

typedef EFI_GRAPHICS_OUTPUT_BLT_PIXEL Pixel;
typedef EFI_GRAPHICS_OUTPUT_PROTOCOL Graphics;
typedef struct {
    CHAR8 magic[8];
    UINT32 count, selected;
    CHAR8 ids[5][80];
} Catalog;

#define PIXELS (1600 * 1000 + 5 * 664 * 104)
static EFI_GUID loader = {0x4a67b082, 0x0a4c, 0x41cf, {0xb6,0xc7,0x44,0x0b,0x29,0xbb,0x8c,0x4f}};

static BOOLEAN present(CHAR16 *key) {
    UINTN size = 0;
    return RT->GetVariable(key, &loader, NULL, &size, NULL) == EFI_BUFFER_TOO_SMALL;
}

// 只在本次固件会话内传递选择，保留永久默认值。
static EFI_STATUS once(CHAR16 *key, CHAR16 *value) {
    return RT->SetVariable(key, &loader, EFI_VARIABLE_BOOTSERVICE_ACCESS |
                           EFI_VARIABLE_RUNTIME_ACCESS, StrSize(value), value);
}

static UINTN phase(void) {
    EFI_TIME t;
    if (EFI_ERROR(RT->GetTime(&t, NULL)) || t.Hour > 23 || t.Year < 2020)
        return 3;
    UINTN h = (t.Hour + 8) % 24;
    return h < 5 ? 3 : h < 8 ? 0 : h < 17 ? 1 : h < 20 ? 2 : 3;
}

static BOOLEAN read_exact(EFI_FILE_HANDLE file, VOID *data, UINTN size) {
    UINTN n = size;
    return !EFI_ERROR(file->Read(file, &n, data)) && n == size;
}

static BOOLEAN valid(EFI_FILE_HANDLE root, Catalog *c) {
    if ((CompareMem(c->magic, "WRDN0001", 8) && CompareMem(c->magic, "WRDN000T", 8)) || !c->count || c->count > 5 ||
        c->selected >= c->count)
        return FALSE;
    // 旧世代的安装器可能只刷新 loader.conf。过期菜单不能冒充当前默认项。
    EFI_FILE_HANDLE conf;
    if (EFI_ERROR(root->Open(root, &conf, L"\\loader\\loader.conf", EFI_FILE_MODE_READ, 0)))
        return FALSE;
    CHAR8 buf[4096];
    UINTN size = sizeof(buf);
    EFI_STATUS status = conf->Read(conf, &size, buf);
    conf->Close(conf);
    if (EFI_ERROR(status)) return FALSE;
    BOOLEAN matched = FALSE;
    for (UINTN i = 0; i + 83 <= size; i++) {
        if ((i == 0 || buf[i-1] == '\n') && !CompareMem(buf + i, "default ", 8) &&
            !CompareMem(buf + i + 8, c->ids[c->selected], 75) &&
            (i + 83 == size || buf[i+83] == '\n' || buf[i+83] == '\r')) {
            matched = TRUE;
            break;
        }
    }
    if (!matched) return FALSE;
    for (UINTN i = 0; i < c->count; i++) {
        CHAR8 *id = c->ids[i];
        if (CompareMem(id, "nixos-", 6) || CompareMem(id + 70, ".conf", 6))
            return FALSE;
        for (UINTN j = 6; j < 70; j++) {
            if (!(id[j] >= '0' && id[j] <= '9') && !(id[j] >= 'a' && id[j] <= 'f'))
                return FALSE;
        }
        CHAR16 path[100];
        EFI_FILE_HANDLE entry;
        SPrint(path, sizeof(path), L"\\loader\\entries\\%a", id);
        if (EFI_ERROR(root->Open(root, &entry, path, EFI_FILE_MODE_READ, 0)))
            return FALSE;
        entry->Close(entry);
    }
    return TRUE;
}

static EFI_STATUS paint(Graphics *g, Pixel *atlas, Pixel *screen, UINTN index) {
    UINTN w = g->Mode->Info->HorizontalResolution, h = g->Mode->Info->VerticalResolution;
    UINTN width = w * 10 > h * 16 ? h * 16 / 10 : w;
    UINTN height = width * 10 / 16;
    UINTN top = 268 + 113 * index;
    Pixel *active = atlas + 1600000 + index * 664 * 104;
    for (UINTN y = 0; y < height; y++) {
        UINTN sy = y * 1000 / height;
        for (UINTN x = 0; x < width; x++) {
            UINTN sx = x * 1600 / width;
            screen[y * width + x] = sy >= top && sy < top + 104 && sx >= 820 && sx < 1484
                ? active[(sy - top) * 664 + sx - 820] : atlas[sy * 1600 + sx];
        }
    }
    return g->Blt(g, screen, EfiBltBufferToVideo, 0, 0, (w-width)/2, (h-height)/2,
                  width, height, 0);
}

// 只重绘过渡中的行，使用与首帧相同的采样坐标，避免非整数缩放时边缘跳动。
static EFI_STATUS row(Graphics *g, Pixel *atlas, Pixel *scratch, UINTN index, UINTN step) {
    UINTN w = g->Mode->Info->HorizontalResolution, h = g->Mode->Info->VerticalResolution;
    UINTN width = w * 10 > h * 16 ? h * 16 / 10 : w, height = width * 10 / 16;
    UINTN top = 268 + index * 113;
    UINTN left = (820 * width + 1599) / 1600, right = (1484 * width + 1599) / 1600;
    UINTN first = (top * height + 999) / 1000, end = ((top + 104) * height + 999) / 1000;
    Pixel *active = atlas + 1600000 + index * 664 * 104;
    UINTN edge = step * step * (30 - 2 * step) * (664 + 64) / 1000;
    Pixel *dst = scratch;
    for (UINTN y = first; y < end; y++) {
        UINTN sy = y * 1000 / height;
        for (UINTN x = left; x < right; x++) {
            UINTN sx = x * 1600 / width;
            Pixel base = atlas[sy * 1600 + sx], hi = active[(sy-top)*664 + sx-820];
            UINTN a = edge > sx-820 ? edge - (sx-820) : 0;
            if (a >= 64) base = hi;
            else if (a) {
                base.Red   = (base.Red   * (64-a) + hi.Red   * a) / 64;
                base.Green = (base.Green * (64-a) + hi.Green * a) / 64;
                base.Blue  = (base.Blue  * (64-a) + hi.Blue  * a) / 64;
            }
            *dst++ = base;
        }
    }
    return g->Blt(g, scratch, EfiBltBufferToVideo, 0, 0, (w-width)/2+left, (h-height)/2+first,
                  right-left, end-first, 0);
}

static VOID countdown(Graphics *g, Pixel *atlas, UINTN left) {
    UINTN w = g->Mode->Info->HorizontalResolution, h = g->Mode->Info->VerticalResolution;
    UINTN width = w * 10 > h * 16 ? h * 16 / 10 : w, height = width * 10 / 16;
    UINTN x = (w-width)/2 + width*840/1600, y = (h-height)/2 + height*854/1000;
    UINTN len = width*624/1600, thick = height*6/1000;
    Pixel *accent = atlas + 1600000 + 52*664 + 28;
    UINTN n = left*len/200;
    if (n) g->Blt(g, accent, EfiBltVideoFill, 0, 0, x, y, n, thick, 0);
    if (n < len) g->Blt(g, left ? atlas + 320*1600 + 850 : atlas + 854*1600 + 840,
                        EfiBltVideoFill, 0, 0, x+n, y, len-n, thick, 0);
}

static VOID menu(EFI_FILE_HANDLE root) {
    Graphics *g;
    EFI_FILE_HANDLE file;
    Catalog c;
    Pixel *atlas = NULL, *screen = NULL;
    EFI_EVENT timer = NULL, tick = NULL;
    if (!ST->ConIn || !ST->ConIn->WaitForKey ||
        EFI_ERROR(BS->LocateProtocol(&GraphicsOutputProtocol, NULL, (VOID **)&g)) ||
        !g->Mode || !g->Mode->Info ||
        EFI_ERROR(root->Open(root, &file, L"\\EFI\\warden\\menu.dat", EFI_FILE_MODE_READ, 0)))
        return;
    UINTN w = g->Mode->Info->HorizontalResolution, h = g->Mode->Info->VerticalResolution;
    if (w < 640 || h < 400 || w > 4096 || h > 4096 ||
        !read_exact(file, &c, sizeof(c)) || !valid(root, &c))
        goto out;
    atlas = AllocatePool(PIXELS * sizeof(Pixel));
    screen = AllocatePool(w * h * sizeof(Pixel));
    if (!atlas || !screen ||
        EFI_ERROR(file->SetPosition(file, sizeof(c) + phase() * PIXELS * sizeof(Pixel))) ||
        !read_exact(file, atlas, PIXELS * sizeof(Pixel)) ||
        EFI_ERROR(BS->CreateEvent(EVT_TIMER, 0, NULL, NULL, &timer)) ||
        EFI_ERROR(BS->CreateEvent(EVT_TIMER, 0, NULL, NULL, &tick)))
        goto out;
    UINTN pos = c.selected, left = 200, steps[5] = {0};
    steps[pos] = 10;
    EFI_EVENT events[] = {ST->ConIn->WaitForKey, timer, tick};
    if (EFI_ERROR(g->Blt(g, atlas, EfiBltVideoFill, 0, 0, 0, 0, w, h, 0)) ||
        EFI_ERROR(paint(g, atlas, screen, pos)) ||
        EFI_ERROR(BS->SetTimer(timer, TimerRelative, 40000000)) ||
        EFI_ERROR(BS->SetTimer(tick, TimerPeriodic, 200000)))
        goto out;
    countdown(g, atlas, left);
    while (TRUE) {
        UINTN event;
        EFI_INPUT_KEY key;
        if (EFI_ERROR(BS->WaitForEvent(3, events, &event)))
            break;
        if (event == 2) {
            BOOLEAN moving = FALSE;
            // 超时由独立计时器决定，慢固件丢帧不能延迟启动。
            if (left > 1) countdown(g, atlas, --left);
            for (UINTN i = 0; i < c.count; i++) {
                UINTN goal = i == pos ? 10 : 0;
                if (steps[i] == goal) continue;
                steps[i] = goal ? steps[i]+1 : steps[i]-1;
                if (EFI_ERROR(row(g, atlas, screen, i, steps[i]))) goto out;
                if (steps[i] != goal) moving = TRUE;
            }
            if (!moving && !left) BS->SetTimer(tick, TimerCancel, 0);
            continue;
        }
        if (!event && EFI_ERROR(ST->ConIn->ReadKeyStroke(ST->ConIn, &key)))
            continue;
        if (event == 1 || key.UnicodeChar == CHAR_CARRIAGE_RETURN) {
            CHAR16 id[80];
            if (pos == c.selected && !CompareMem(c.magic, "WRDN000T", 8))
                StrCpy(id, L"warden-trial.conf");
            else
                SPrint(id, sizeof(id), L"%a", c.ids[pos]);
            if (EFI_ERROR(once(L"LoaderEntryOneShot", id))) {
                once(L"LoaderConfigTimeoutOneShot", L"10");
            } else {
                // systemd-boot 读取 LoaderConfigTimeoutOneShot 会强制显示菜单。仅在没有用户覆盖时
                // 写入易失的 LoaderConfigTimeout，避免回车连发再次打开列表，重启后仍用原版设置。
                UINTN size = 0;
                if (RT->GetVariable(L"LoaderConfigTimeout", &loader, NULL, &size, NULL) == EFI_NOT_FOUND)
                    once(L"LoaderConfigTimeout", L"menu-disabled");
            }
            break;
        }
        if (key.ScanCode == SCAN_ESC) {
            once(L"LoaderConfigTimeoutOneShot", L"10");
            break;
        }
        if (key.ScanCode != SCAN_UP && key.ScanCode != SCAN_DOWN)
            continue;
        if (left) {
            if (EFI_ERROR(BS->SetTimer(timer, TimerCancel, 0))) goto out;
            BS->CheckEvent(timer);
            left = 0;
            countdown(g, atlas, 0);
        }
        pos = (pos + (key.ScanCode == SCAN_UP ? c.count - 1 : 1)) % c.count;
        if (EFI_ERROR(BS->SetTimer(tick, TimerPeriodic, 200000))) goto out;
    }
out:
    if (tick) BS->CloseEvent(tick);
    if (timer) BS->CloseEvent(timer);
    if (screen) FreePool(screen);
    if (atlas) FreePool(atlas);
    file->Close(file);
}

EFI_STATUS efi_main(EFI_HANDLE image, EFI_SYSTEM_TABLE *system) {
    InitializeLib(image, system);
    EFI_LOADED_IMAGE *loaded;
    EFI_HANDLE child;
    EFI_STATUS status = BS->HandleProtocol(image, &LoadedImageProtocol, (VOID **)&loaded);
    if (EFI_ERROR(status)) return status;
    EFI_DEVICE_PATH *path = FileDevicePath(loaded->DeviceHandle, L"\\EFI\\systemd\\systemd-bootx64.efi");
    if (!path) return EFI_OUT_OF_RESOURCES;
    status = BS->LoadImage(FALSE, image, path, NULL, 0, &child);
    FreePool(path);
    if (EFI_ERROR(status)) return status;
    // 已有的一次性启动请求和永久覆盖由 systemd-boot 自行处理。
    if (!present(L"LoaderEntryOneShot") && !present(L"LoaderConfigTimeoutOneShot") &&
        !present(L"LoaderEntryDefault")) {
        EFI_FILE_HANDLE root = LibOpenRoot(loaded->DeviceHandle);
        if (root) {
            menu(root);
            root->Close(root);
        }
    }
    return BS->StartImage(child, NULL, NULL);
}
