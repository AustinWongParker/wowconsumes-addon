"""Copies this folder's addon files into WoW Forever's AddOns folder, as the release zip would hold them.
The game reads them at the next /reload.

    python tests/install.py        (from the UAT folder, to try the UAT build in the game)
"""
import os
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GAME = Path(os.environ.get("WOWCONSUMES_GAME_ADDON",
                           "C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/WowConsumes"))
NOT_SHIPPED = {".github", ".release", "tests", "gallery", ".gitignore", ".pkgmeta"}

files = subprocess.run(["git", "-C", str(ROOT), "ls-files"], capture_output=True, text=True, check=True).stdout
count = 0
for rel in files.splitlines():
    if NOT_SHIPPED & set(Path(rel).parts):
        continue
    (GAME / rel).parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(ROOT / rel, GAME / rel)
    count += 1
print(f"installed {count} files in {GAME}")
