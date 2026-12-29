"""只向标准输出生成独立的 DMS 桌面实例与会话位置候选。"""
from copy import deepcopy
import argparse
import json
import math

INSTANCE = "dw_warden_petal"


def plan(widget_type, displays, wide=False):
    positions = {}
    skipped = []
    for key, width, height, scale in displays:
        if not key or key in ("all", "_synced", "__proto__", "constructor", "prototype") or key in positions or key in skipped:
            raise ValueError("显示键必须唯一且不能是保留值")
        if width <= 0 or height <= 0 or scale <= 0 or not math.isfinite(scale):
            raise ValueError("屏幕尺寸和缩放必须为正有限值")
        # 屏幕宽高已是逻辑像素。留出右侧六列、长详情和底部临时唤出的空间。
        x, y = (64, 112) if width >= 2200 else (40, 80)
        for w, h in ([(400, 190), (200, 200)] if wide else [(200, 200)]):
            if x + w + 24 <= width - 456 - 8 and y + h + 24 <= height - 120:
                positions[key] = dict(x=x, y=y, width=w, height=h)
                break
        else:
            skipped.append(key)
    instances = []
    if positions:
        if not widget_type or not widget_type.strip():
            raise ValueError("必须提供已核实的桌面插件 ID")
        instances.append(dict(id=INSTANCE, name="Petal", widgetType=widget_type, enabled=True,
                              config=dict(displayPreferences=list(positions), syncPositionAcrossScreens=False,
                                          showOnOverlay=False, showOnOverview=False, showOnOverviewOnly=False)))
    return dict(settings=dict(desktopWidgetInstances=instances),
                session=dict(desktopWidgetInstancePositions={INSTANCE: positions} if positions else {}),
                skipped=skipped)


def change(instances, positions, candidate, *, undo=False):
    """在内存中合并或撤销单项，拒绝覆盖同名位置和后续编辑。"""
    item, = candidate["settings"]["desktopWidgetInstances"]
    entry = candidate["session"]["desktopWidgetInstancePositions"][INSTANCE]
    if item["id"] != INSTANCE:
        raise ValueError("候选标识不匹配")
    if undo:
        if [i for i in instances if i["id"] == INSTANCE] != [item] or positions.get(INSTANCE) != entry:
            raise ValueError("候选已变化，不能自动撤销")
        return ([i for i in instances if i["id"] != INSTANCE],
                {k: v for k, v in positions.items() if k != INSTANCE})
    if instances or INSTANCE in positions:
        raise ValueError("需要零实例且没有同名位置")
    return [deepcopy(item)], {**positions, INSTANCE: deepcopy(entry)}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--widget-type")
    parser.add_argument("--wide", action="store_true")
    parser.add_argument("--screen", action="append", nargs=4, default=[],
                        metavar=("KEY", "WIDTH", "HEIGHT", "DPR"))
    args = parser.parse_args()
    try:
        displays = [(key, int(w), int(h), float(d)) for key, w, h, d in args.screen]
        print(json.dumps(plan(args.widget_type, displays, args.wide), ensure_ascii=False, indent=2))
    except ValueError as error:
        parser.error(str(error))
