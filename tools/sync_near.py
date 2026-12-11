"""从远景源文件生成可单独导入、更新的近景档。两个档位沿用同一套绘制逻辑。"""
import json
from pathlib import Path

root = Path(__file__).resolve().parents[1]
near = root / "near"
near.mkdir(exist_ok=True)
manifest = json.loads((root / "theme.json").read_text(encoding="utf-8"))
source = (root / manifest["entryFile"]).read_text(encoding="utf-8")
for old, new in [
    ("// id: ride_map\n", "// id: ride_map_near\n"),
    (manifest["name"], "全屏骑行地图 · 近景"),
    ('themeKey: "ride_map"', 'themeKey: "ride_map_near"'),
    ("let viewZoom = 1.0 * turnZoom", "let viewZoom = 1.55 * turnZoom"),
]:
    if source.count(old) != 1:
        raise ValueError(f"远景源码中应恰好有一处 {old!r}")
    source = source.replace(old, new)
manifest.update(id="ride_map_near", name="全屏骑行地图 · 近景")
(near / manifest["entryFile"]).write_text(source, encoding="utf-8", newline="\n")
(near / "theme.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")
