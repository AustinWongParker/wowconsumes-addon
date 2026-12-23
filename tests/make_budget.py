"""Makes Budget.lua from the website's budget options (app/budget.py): for each consume the addon knows, up to two
cheaper, weaker ones that do the same job, strongest first, with the site's note on what you give up.

    python tests/make_budget.py ../wowconsumes        (the site's folder; run it again when the site's rules change)

The addon has no auction prices, so this is the site's order without prices.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SITE = Path(sys.argv[1] if len(sys.argv) > 1 else ROOT.parent / "wowconsumes").resolve()
sys.path.insert(0, str(SITE / "app"))
import budget  # noqa: E402  (the site's own module)


def lua(text):
    return json.dumps(text, ensure_ascii=False)


data = (ROOT / "Data.lua").read_text(encoding="utf-8")
items = [(int(i), name) for i, name in re.findall(r'\[(\d+)\] = \{ "([^"]+)"', data)]
lines = []
for item_id, name in sorted(items):
    alts = budget.alternatives(name)
    if not alts:
        continue
    parts = ", ".join(f'{{ {a["item"]}, {lua(a["name"])}, {lua(a["icon"])}, {lua(a["note"])} }}' for a in alts)
    lines.append(f"    [{item_id}] = {{ {parts} }}, -- {name}")

out = f"""-- Made by tests/make_budget.py from wowconsumes.com's budget options (its app/budget.py). Don't edit by hand.

local _, ns = ...
local B = {{}}
ns.Budget = B

-- item ID -> its budget options, strongest first: {{ {{item ID, name, icon, what you give up}}, ... }}
B.items = {{
{chr(10).join(lines)}
}}
"""
(ROOT / "Budget.lua").write_text(out, encoding="utf-8", newline="\n")
print(f"Budget.lua: {len(lines)} consumes with budget options")
