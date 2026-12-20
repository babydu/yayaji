#!/usr/bin/env python3
"""校验版本号三处一致：pubspec.yaml、lib/core/version_gen.dart、docs/version.json。

版本号的唯一来源是 pubspec.yaml 的 `version: X.Y.Z+N`：
- lib/core/version_gen.dart 由 `dart run tool/gen_version.dart` 生成；
- docs/version.json 由 scripts/sync_site_version.py 在 Release 后同步。

CI 里发现任何一处对不上就失败，避免发出去的包与站点/应用内版本不一致。

用法：
    python3 scripts/check_version_consistency.py
"""

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PUBSPEC = ROOT / "pubspec.yaml"
VERSION_GEN = ROOT / "lib" / "core" / "version_gen.dart"
VERSION_JSON = ROOT / "docs" / "version.json"

PUBSPEC_RE = re.compile(r"^version:\s*([0-9][\w.\-]*)\+(\d+)\s*$", re.M)
GEN_NAME_RE = re.compile(r"^const String kVersionName = '([^']*)';", re.M)
GEN_CODE_RE = re.compile(r"^const int kVersionCode = (\d+);", re.M)


def fail(message: str) -> None:
    print(f"版本校验失败：{message}", file=sys.stderr)
    sys.exit(1)


def read(path: Path, label: str) -> str:
    if not path.exists():
        fail(f"缺少 {label}（{path.relative_to(ROOT)}）")
    return path.read_text(encoding="utf-8")


def main() -> None:
    pubspec = read(PUBSPEC, "pubspec.yaml")
    match = PUBSPEC_RE.search(pubspec)
    if not match:
        fail("pubspec.yaml 里没有形如 `version: 1.0.0+10000` 的版本号")
    pub_version, pub_code = match.group(1), int(match.group(2))

    generated = read(VERSION_GEN, "生成的版本常量")
    gen_name = GEN_NAME_RE.search(generated)
    gen_code = GEN_CODE_RE.search(generated)
    if not gen_name or not gen_code:
        fail("lib/core/version_gen.dart 缺少 kVersionName / kVersionCode，请重新生成")

    site = json.loads(read(VERSION_JSON, "站点版本文件"))

    problems = []
    if gen_name.group(1) != pub_version:
        problems.append(
            f"version_gen.dart 的 kVersionName={gen_name.group(1)}，pubspec={pub_version}"
        )
    if int(gen_code.group(1)) != pub_code:
        problems.append(
            f"version_gen.dart 的 kVersionCode={gen_code.group(1)}，pubspec={pub_code}"
        )
    if str(site.get("version")) != pub_version:
        problems.append(
            f"docs/version.json 的 version={site.get('version')}，pubspec={pub_version}"
        )
    if site.get("version_code") != pub_code:
        problems.append(
            f"docs/version.json 的 version_code={site.get('version_code')}，pubspec={pub_code}"
        )

    if problems:
        for problem in problems:
            print(f"  - {problem}", file=sys.stderr)
        fail("三处版本号必须一致；生成文件请运行 `dart run tool/gen_version.dart`")

    print(f"版本号一致：{pub_version}+{pub_code}")


if __name__ == "__main__":
    main()
