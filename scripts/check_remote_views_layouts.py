#!/usr/bin/env python3
"""校验桌面小部件布局只使用 RemoteViews 支持的控件。

AppWidgetHostView 使用带 @RemoteView 注解过滤器的 LayoutInflater 加载布局；
Space 等未标注控件在编译期不会报错，只会在桌面 inflate 时抛 InflateException，
直接显示「无法加载微件」。本脚本在 CI 静态拦截此类标签。

用法：
    python3 scripts/check_remote_views_layouts.py
"""

import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LAYOUT_DIR = ROOT / "android" / "app" / "src" / "main" / "res" / "layout"

# RemoteViews 官方支持清单（含容器与常用控件），白名单按类判定。
ALLOWED_TAGS = {
    "AdapterViewFlipper",
    "FrameLayout",
    "GridLayout",
    "GridView",
    "LinearLayout",
    "ListView",
    "RelativeLayout",
    "StackView",
    "ViewFlipper",
    "AnalogClock",
    "Button",
    "CheckBox",
    "Chronometer",
    "ImageButton",
    "ImageView",
    "ProgressBar",
    "RadioButton",
    "RadioGroup",
    "Switch",
    "TextClock",
    "TextView",
    # 非 View 的布局资源标签
    "include",
    "merge",
}


def main() -> None:
    problems = []
    files = sorted(LAYOUT_DIR.glob("widget*.xml"))
    if not files:
        problems.append(f"{LAYOUT_DIR.relative_to(ROOT)} 下未找到小部件布局文件")

    for path in files:
        root = ET.parse(path).getroot()
        for elem in root.iter():
            tag = elem.tag
            if tag not in ALLOWED_TAGS:
                problems.append(
                    f"{path.relative_to(ROOT)} 使用了 RemoteViews 不支持的标签 <{tag}>"
                )

    if problems:
        for problem in problems:
            print(f"  - {problem}", file=sys.stderr)
        sys.exit(1)

    print(f"RemoteViews 布局校验通过：{len(files)} 个布局文件")


if __name__ == "__main__":
    main()
