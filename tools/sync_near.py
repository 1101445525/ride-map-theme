"""生成近景主题，旧 Git 路径保留原安装 ID 并同步相同视野。"""
import json
from pathlib import Path
from shutil import copyfile

root = Path(__file__).resolve().parents[1]
near = root / "near"
near.mkdir(exist_ok=True)
manifest = json.loads((root / "theme.json").read_text(encoding="utf-8"))
# 已从 far 导入的手机仍会请求这个目录。
for name in ["theme.json", manifest["entryFile"], *manifest["assets"]]:
    target = root / "far" / name
    target.parent.mkdir(parents=True, exist_ok=True)
    copyfile(root / name, target)
source = (root / manifest["entryFile"]).read_text(encoding="utf-8")
for old, new in [
    ("// id: ride_map\n", "// id: ride_map_near\n"),
    ("// name: " + manifest["name"] + "\n", "// name: 全屏骑行地图 · 近景\n"),
    ('themeKey: "ride_map"', 'themeKey: "ride_map_near"'),
]:
    if source.count(old) != 1:
        raise ValueError(f"入口源码中应恰好有一处 {old!r}")
    source = source.replace(old, new)
manifest.update(id="ride_map_near", name="全屏骑行地图 · 近景")
(near / manifest["entryFile"]).write_text(source, encoding="utf-8", newline="\n")
(near / "theme.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")

# 安卓 Git 导入固定使用这个子目录，沿用近景安装 ID。保留各版入口供下次更新时校验。
for name in ["theme.json", manifest["entryFile"], *manifest["assets"]]:
    target = root / "android" / name
    target.parent.mkdir(parents=True, exist_ok=True)
    copyfile(near / name, target)
