"""Runs every tests/test_*.lua with Lua 5.1 (the lupa package), the way GitHub runs them with lua5.1.

    python tests/run.py            (from the addon folder; pip install lupa first if it's missing)

Exits with 1 if any test fails.
"""
import os
import sys
from pathlib import Path

import lupa.lua51 as lupa

ROOT = Path(__file__).resolve().parent.parent
os.chdir(ROOT)
failed = 0
for test in sorted((ROOT / "tests").glob("test_*.lua")):
    try:
        passed = lupa.LuaRuntime().execute(f'return dofile("tests/{test.name}")')
        print(f"{test.name}: {passed} checks passed")
    except Exception as e:
        failed += 1
        print(f"{test.name}: FAILED\n{e}")
sys.exit(1 if failed else 0)
