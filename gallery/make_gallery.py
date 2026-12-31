"""Makes the CurseForge gallery images for WoW Consumes: python gallery/make_gallery.py

The windows in them are the addon's own: tests/preview.py runs its Lua in the pretend client and draws the frames that
makes, so a photo always shows the version it was made with. Each scene below is the few lines of Lua that set one up.
Only the bags (4) are drawn by hand, as those are the game's. Chrome saves each as a 1920x1080 PNG. Item icons come from
Wowhead's icon server, so it needs the internet, and lupa and pillow.
"""
import json
import os
import re
import subprocess
import sys
import tempfile
import threading
from http.server import ThreadingHTTPServer
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "tests"))
import preview

CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"

# The preview's server, for the addon's own pictures (Media/)
server = ThreadingHTTPServer(("127.0.0.1", 0), preview.Handler)
threading.Thread(target=server.serve_forever, daemon=True).start()

DRAW = re.search(r"<script>(.*?)let scrollers = ", preview.PAGE, re.S).group(1) \
    .replace("/media/", f"http://127.0.0.1:{server.server_port}/media/")
UI_CSS = "\n".join(x for x in re.search(r"<style>(.*?)</style>", preview.PAGE, re.S).group(1).splitlines()
                   if re.match(r"#ui|#tip|\.t[ .]", x.strip()))

CSS = """
* { box-sizing: border-box; margin: 0; padding: 0; }
body { width: 1920px; height: 1080px; overflow: hidden; font-family: "Segoe UI", Arial, sans-serif; color: #eceef0;
  background: radial-gradient(ellipse at 70% 40%, #2a2f36 0%, #15171a 55%, #0d0e10 100%); position: relative; }
.copy { position: absolute; left: 90px; top: 110px; width: 535px; }
.kicker { color: #c69b6d; font-size: 22px; letter-spacing: 3px; text-transform: uppercase; font-weight: 600; display: flex; align-items: center; gap: 14px; }
.kicker img { width: 44px; height: 44px; border-radius: 8px; }
h1 { font-size: 56px; line-height: 1.08; margin-top: 28px; font-weight: 700; }
.copy p { font-size: 25px; line-height: 1.5; color: #a3abb5; margin-top: 26px; }
.copy p b { color: #eceef0; font-weight: 600; }
.foot { position: absolute; left: 90px; bottom: 70px; color: #6b737d; font-size: 20px; }
.foot span { color: #c69b6d; }
.stage { position: absolute; right: 70px; top: 50%; transform-origin: right center; }
.back { position: absolute; inset: 0; border-radius: 12px; box-shadow: 0 30px 80px rgba(0,0,0,.6); }
.back.world { background: linear-gradient(180deg,#24313a 0%,#1a2228 50%,#12171b 100%); border: 1px solid #33383f; }
""" + UI_CSS

# What every scene starts from: a Fury Warrior, and how many of each consume the bags hold (HAVE)
START = r"""
HAVE = {}
C_Item.GetItemCount = function(id) return HAVE[id] or 0 end
ns.Options.frame.news.dot:Hide() -- What's new has been read
local O, UI, R = ns.Options, ns.UI, ns.Reminder
local function boss(name)
    for _, entry in ipairs(ns.Bosses) do
        if entry[2] == name then return entry end
    end
    error("no boss called " .. name)
end
local function middle(f) -- to the middle of the preview's screen, where the photo looks
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    SCENE_W, SCENE_H = f:GetWidth(), f:GetHeight()
end
-- The parts to hand in for R.O.I.D.S.: the addon asks the game for their pictures
local PARTS = { [8391] = "inv_misc_food_16", [8392] = "inv_misc_organ_06", [8393] = "inv_misc_birdbeck_02" }
local known = C_Item.GetItemInfo
C_Item.GetItemInfo = function(id)
    if not PARTS[id] then return known(id) end
    for _, p in ipairs(ns.Stack.TURNINS[8410]) do
        if p[1] == id then return p[2], "item:" .. id, 1, 1, 1, "Quest", "Quest", 20, "", "Interface\\Icons\\" .. PARTS[id] end
    end
end
local function item(id) return ns.Stack.Item(id) end
"""
BOSS = "Old Gloomlurker"


def icon(name):
    return f"https://wow.zamimg.com/images/wow/icons/large/{name}.jpg"


def shoot(name, kicker, headline, body, stage, scale):
    """Puts the words beside the stage and saves it as gallery/<name>.png"""
    html = f"""<!DOCTYPE html><html><head><meta charset="utf-8"><style>{CSS}</style></head><body>
<div class="copy"><div class="kicker"><img src="{icon('inv_potion_04')}">{kicker}</div>
<h1>{headline}</h1><p>{body}</p></div>
<div class="foot">Free on CurseForge &middot; lists from <span>wowconsumes.com</span></div>
<div class="stage" style="transform: translateY(-50%) scale({scale})">{stage}</div></body></html>"""
    png = HERE / (name + ".png")
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as folder:
        path = Path(folder) / "page.html"
        path.write_text(html, encoding="utf-8")
        subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
                        "--virtual-time-budget=8000", f"--screenshot={png}", "--window-size=1920,1080", path.as_uri()],
                       check=True, capture_output=True)
    print("made", png.name)


def play(lua):
    """Runs a scene in a fresh pretend game and returns its globals."""
    game = preview.lupa.LuaRuntime()
    game.globals().WIDTH = lambda text, font, *_: preview.width(text, font)
    game.execute(preview.LUA + START + lua)
    return game.globals()


def scene(lua, back="", scale=1.22):
    """The stage that draws what a scene leaves showing, and its scale."""
    g = play(lua)
    w, h = g.SCENE_W, g.SCENE_H
    state = g.DUMP().replace("</", "<\\/")
    return f"""<div style="position:relative;width:{w}px;height:{h}px"><div class="back {back}"></div>
<div id="ui" style="left:{(w - 1040) / 2}px;top:{(h - 760) / 2}px"></div></div>
<script>{DRAW} let scrollers; state = {state}; draw();</script>""", scale


# ---------------------------------------------------------------- 1. the bosses
shoot("1-bosses", "WoW Consumes", "Pick a boss.<br>Bring what the best bring.",
      "Click a boss and your cards fill with the consumes the <b>top logs</b> on wowconsumes.com used, for your class "
      "and spec. Say how long you'll raid and how often you'll wipe, and it works out <b>how many of each</b> to bring.",
      *scene(f"""
O.Only({{ boss("{BOSS}") }}, "Fury")
ns.Raid.Set(3, 5)
O.Draw()
middle(O.frame)
"""))

# ---------------------------------------------------------------- 2. stacking
shoot("2-stacking", "Which consumes stack?", "Blue stacks.<br>Orange conflicts.",
      "Pick consumes from every category and WoW Consumes checks them against the site's stacking rules. "
      "When two can't work together, it marks both and <b>tells you why</b>. The colours are safe for colourblind players.",
      *scene("""
for _, id in ipairs({ 12451, 9206, 13452, 12820 }) do O.Pick(id) end
for n, section in ipairs(ns.Data.sections) do
    if section.title == "Elixirs & Jujus" then O.ShowSection(n) end
end
O.undo = nil
O.Draw()
middle(O.frame)
"""))

# ---------------------------------------------------------------- 3. what am I missing?
shoot("3-list", "What Am I Missing?", "Know what to get<br>before the pull.",
      "Everything you're short of, with <b>how many more to get</b>, and the parts to hand in for Blasted Lands buffs. "
      "Copy it all to Auctionator as a shopping list in one click.",
      *scene(f"""
O.Only({{ boss("{BOSS}") }}, "Fury")
ns.Raid.Set(3, 5)
for n, alts in ipairs(ns.plan.bring) do -- some of each, and a few you've enough of
    HAVE[alts[1].id] = n % 4 == 0 and alts[1].qty or math.floor(alts[1].qty / 3)
end
O.frame:Hide()
UI.ShowMissing()
middle(UI.missing)
""", scale=1.6))

# ---------------------------------------------------------------- 4. the bag glow
plan = play(f"""
O.Only({{ boss("{BOSS}") }}, "Fury")
BRING, OPTIONAL = {{}}, {{}}
for n, alts in ipairs(ns.plan.bring) do BRING[n] = item(alts[1].id).icon end
for n, alts in ipairs(ns.plan.optional) do OPTIONAL[n] = item(alts[1].id).icon end
""")
wanted = [(i, "gold") for i in plan.BRING.values()][:8] + [(i, "blue") for i in plan.OPTIONAL.values()][:2]
junk = ["inv_misc_gem_bloodstone_01", "inv_fabric_mageweave_01", "inv_misc_pelt_wolf_01", "inv_ore_thorium_01", "inv_scroll_03",
        "inv_misc_herb_17", "inv_misc_food_15", "inv_misc_bandage_12", "inv_drink_07", "inv_misc_rune_01", "inv_gauntlets_04",
        "inv_misc_herb_10", "inv_misc_key_03", "inv_misc_stonetablet_05", "inv_jewelry_ring_05", "inv_misc_coin_02"]
slots = []
for k in range(36):
    if k in (1, 4, 6, 10, 13, 17, 20, 23, 27, 31) and wanted:
        slots.append(wanted.pop(0))
    else:
        slots.append((junk[k % len(junk)], None))
def slot(ic, c):
    glow = {"gold": "box-shadow:0 0 0 3px #ffd100, 0 0 18px 4px rgba(255,209,0,.8)",
            "blue": "box-shadow:0 0 0 3px #56b4e9, 0 0 18px 4px rgba(86,180,233,.8)"}.get(c, "")
    dim = "" if c else "filter:brightness(.28) saturate(.4)"
    return f'<div style="width:58px;height:58px;border-radius:6px;border:2px solid #3b3326;{glow};overflow:hidden"><img src="{icon(ic)}" style="width:100%;height:100%;{dim}"></div>'
bag = f"""<div style="background:#1b1712;border:2px solid #5d4a2e;border-radius:12px;padding:16px;width:{6 * 64 + 34}px;box-shadow:0 30px 80px rgba(0,0,0,.6)">
<div style="display:flex;align-items:center;gap:10px;margin-bottom:12px"><img src="{icon('inv_misc_bag_10')}" style="width:34px;height:34px;border-radius:50%">
<span style="color:#ffd100;font-size:16px;font-weight:600">Backpack</span><span style="flex:1"></span>
<img src="{icon('inv_potion_04')}" style="width:30px;height:30px;border-radius:6px;box-shadow:0 0 0 2px #ffd100"></div>
<div style="display:grid;grid-template-columns:repeat(6,58px);gap:6px">{"".join(slot(*s) for s in slots)}</div></div>"""
shoot("4-bags", "Highlight in bags", "Spot them in<br>your bags at once.",
    "One click and the consumes you need <b>glow gold</b>, the optional ones <b>glow blue</b>, and everything else dims. "
    "Works with Blizzard's bags, Bagnon, Baganator, ArkInventory, ElvUI and more.",
    bag, scale=1.35)

# ---------------------------------------------------------------- 5. the reminder icons
shoot("5-icons", "Consume icons", "Never pull<br>without your buffs.",
      "Out of combat, an icon shows for each consume <b>whose buff is missing or about to run out</b>, with how many you "
      "have. Click it to use the item; right-click for the menu. It all hides the moment combat starts.",
      *scene(f"""
ICONS = true
stub.player.kind = "raid"
O.Only({{ boss("{BOSS}") }}, "Fury")
for n, alts in ipairs(ns.plan.bring) do HAVE[alts[1].id] = ({{ 4, 2, 0, 5, 3, 6, 1, 2, 10, 3 }})[n] or 2 end
O.frame:Hide()
ns.db.iconTypes, ns.db.iconGap, ns.db.reminderPos = true, 24, {{ 0, 95 }}
R.Place()
R.Update()
function GetCursorPosition() return 520, 455 end
ns.Menu.Open()
SCENE_W, SCENE_H = 700, 380
""", back="world", scale=1.65))
