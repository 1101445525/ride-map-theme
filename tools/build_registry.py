"""为 NinebotDash 生成锁定 Git 提交的主题索引。输入为已提交的文件，输出为指定 JSON。"""
import hashlib
import json
from pathlib import Path
import subprocess
import sys

REPO = "https://github.com/1101445525/ride-map-theme"
PUBLISHED = "refs/remotes/origin/registry-dist"


def git(*args):
    return subprocess.check_output(["git", *args])


def make_entry(commit, folder, previous):
    prefix = folder + "/" if folder else ""

    def read(path):
        return git("show", f"{commit}:{prefix}{path}")

    manifest = json.loads(read("theme.json"))
    expected_entry = "RideMapTheme-" + manifest["version"] + ".swift"
    if manifest["entryFile"] != expected_entry:
        raise ValueError(f"Git 热更新入口应为 {expected_entry}")
    install_id = "hot.1101445525." + manifest["id"]
    files = []
    for path in ["theme.json", manifest["entryFile"], *manifest["assets"]]:
        data = read(path)
        files.append({"path": path, "size": len(data), "sha256": hashlib.sha256(data).hexdigest()})

    old = previous.get(install_id)
    if old:
        if old["files"] == files:
            return old
        version = tuple(map(int, manifest["version"].split(".")))
        if version <= tuple(map(int, old["version"].split("."))):
            raise ValueError(f"{install_id} 的文件已改变，请递增补丁版本再发布")

    return dict(manifest, installId=install_id, repo=REPO, ref="main", subpath=folder,
                commitSha=commit, packageSizeBytes=sum(f["size"] for f in files), files=files)


if __name__ == "__main__":
    previous = {}
    if subprocess.run(["git", "show-ref", "--verify", "--quiet", PUBLISHED]).returncode == 0:
        index = json.loads(git("show", f"{PUBLISHED}:dist/index.v1.json"))
        previous = {item["installId"]: item for item in index["themes"]}

    commit = git("rev-parse", "HEAD").decode().strip()
    # 安卓检查旧版根安装的版本时读取根清单，更新时却会先解析合集。两次必须使用同一安装 ID。
    if json.loads(git("show", f"{commit}:ninebot-themes.json"))["themes"]:
        raise ValueError("请保留根路径直接安装，避免旧版更新到另一个主题 ID")
    entries = [make_entry(commit, "near", previous)]
    index = {"schemaVersion": 1, "registryRepo": REPO, "themes": entries}
    Path(sys.argv[1]).write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n",
                                 encoding="utf-8", newline="\n")
