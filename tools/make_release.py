"""Builds the release zip for CurseForge: one root folder named like the .toc, without the repo-only files.

    python tools/make_release.py D:/path/AddonOverlap-<version>.zip
"""
import os
import re
import sys
import zipfile

SRC = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NAME = "!AddonOverlap"
SKIP_DIRS = {".git", ".github", "tools", ".vscode", ".idea", ".release"}
SKIP_FILES = {".gitignore", ".gitattributes", ".pkgmeta", "README.md", "Thumbs.db", "desktop.ini", ".DS_Store"}

out = sys.argv[1]
if os.path.exists(out):
    sys.exit("already exists: " + out)

toc = open(os.path.join(SRC, NAME + ".toc"), encoding="utf-8").read()
version = re.search(r"^## Version:\s*(\S+)", toc, re.M).group(1)
if version not in os.path.basename(out):
    sys.exit(f"the zip name should carry the .toc version {version}")
if "## " + version not in open(os.path.join(SRC, "CHANGELOG.md"), encoding="utf-8").read():
    sys.exit(f"CHANGELOG.md has no section for {version}")

with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for root, dirs, files in os.walk(SRC):
        dirs[:] = sorted(d for d in dirs if d not in SKIP_DIRS)
        for name in sorted(files):
            if name in SKIP_FILES or name.endswith(".zip"):
                continue
            full = os.path.join(root, name)
            z.write(full, NAME + "/" + os.path.relpath(full, SRC).replace("\\", "/"))

with zipfile.ZipFile(out) as z:
    names = z.namelist()
    assert {n.split("/")[0] for n in names} == {NAME}
    assert f"{NAME}/{NAME}.toc" in names
    for i in z.infolist():
        print(f"{i.file_size:>8}  {i.filename}")
    print("test:", "ok" if z.testzip() is None else "broken")
print("version:", version, " size:", os.path.getsize(out))
