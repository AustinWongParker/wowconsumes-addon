"""Makes the CurseForge gallery images for WoW Consumes: python gallery/make_gallery.py

Each image is a page drawn in HTML from the addon's own files (its colours from Skin.lua, its sizes from Options.lua,
the consumes and categories from Data.lua, the boss lists and portraits from Bosses.lua and Media/), then saved as a
1920x1080 PNG by Chrome. Item icons come from Wowhead's icon server, so it needs the internet.
"""
import base64, io, os, re, subprocess, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"

data = open(os.path.join(ROOT, "Data.lua"), encoding="utf-8").read()
bosses = open(os.path.join(ROOT, "Bosses.lua"), encoding="utf-8").read()

ITEMS = {int(i): (n, ic) for i, n, ic in re.findall(r'\[(\d+)\] = \{ "([^"]+)", "([^"]+)"', data)}
SECTIONS = re.findall(r'\{ title = "([^"]+)", icon = "([^"]+)"', data)

def icon(name):
    return f"https://wow.zamimg.com/images/wow/icons/large/{name}.jpg"

def tga(path):
    im = Image.open(path).convert("RGBA")
    buf = io.BytesIO()
    im.save(buf, "PNG")
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()

TICK = tga(os.path.join(ROOT, "Media", "tick.tga"))
CROSS = tga(os.path.join(ROOT, "Media", "cross.tga"))
UNDO = tga(os.path.join(ROOT, "Media", "undo.tga"))  # white: tinted tan, as the addon does
TAN = "brightness(0) saturate(100%) invert(68%) sepia(30%) saturate(560%) hue-rotate(345deg) brightness(92%)"

# Hyjal Summit's bosses, in the addon's order, with their portraits
RAID = "Hyjal Summit"
HYJAL = [(b, i) for r, b, i in re.findall(r'^\{ "([^"]+)", "([^"]+)", \{.*?\}, (\d+) \},?$', bosses, re.M | re.S)
         if r == RAID]
if not HYJAL:  # the ID sits after the class tables, on a later line
    HYJAL = []
    for m in re.finditer(r'^\{ "' + RAID + r'", "([^"]+)", \{', bosses, re.M):
        tail = bosses[m.end():]
        nxt = re.search(r'^\}, (\d+) \}', tail, re.M)
        HYJAL.append((m.group(1), nxt.group(1)))
PORTRAIT = {b: tga(os.path.join(ROOT, "Media", f"boss-{i}.tga")) for b, i in HYJAL}

def fury(boss):
    """The Fury Warrior list for a boss: (top, bring groups, optional groups); a group is [(id, qty)]"""
    m = re.search(r'^\{ "[^"]+", "' + re.escape(boss) + r'", \{', bosses, re.M)
    block = bosses[m.end():]
    w = block[block.index("WARRIOR = {"):]
    top, s = re.search(r'\["Fury"\] = \{ (\d+), "([^"]*)" \}', w).groups()
    def groups(part):
        out = []
        for g in filter(None, part.split(",")):
            out.append([(int(x.split("*")[0]), int(x.split("*")[1]) if "*" in x else 1) for x in g.split("/")])
        return out
    bring, opt = s.split(";")
    return int(top), groups(bring), groups(opt)

BOSS = "Old Gloomlurker" if "Old Gloomlurker" in PORTRAIT else HYJAL[0][0]  # its Fury list has Optional items
TOP, BRING, OPTIONAL = fury(BOSS)

CSS = """
* { box-sizing: border-box; margin: 0; padding: 0; }
body { width: 1920px; height: 1080px; overflow: hidden; font-family: "Segoe UI", Arial, sans-serif; color: #eceef0;
  background: radial-gradient(ellipse at 70% 40%, #2a2f36 0%, #15171a 55%, #0d0e10 100%); position: relative; }
.copy { position: absolute; left: 90px; top: 110px; width: 560px; }
.kicker { color: #c69b6d; font-size: 22px; letter-spacing: 3px; text-transform: uppercase; font-weight: 600; display: flex; align-items: center; gap: 14px; }
.kicker img { width: 44px; height: 44px; border-radius: 8px; }
h1 { font-size: 56px; line-height: 1.08; margin-top: 28px; font-weight: 700; }
.copy p { font-size: 25px; line-height: 1.5; color: #a3abb5; margin-top: 26px; }
.copy p b { color: #eceef0; font-weight: 600; }
.foot { position: absolute; left: 90px; bottom: 70px; color: #6b737d; font-size: 20px; }
.foot span { color: #c69b6d; }
.stage { position: absolute; right: 70px; top: 50%; transform-origin: right center; }
.win { background: #1e2125; border: 1px solid #33383f; border-radius: 12px; position: relative; overflow: hidden;
  box-shadow: 0 30px 80px rgba(0,0,0,.6); }
.bar { height: 52px; display: flex; align-items: center; padding: 0 14px; gap: 10px; }
.bar .logo { width: 26px; height: 26px; border-radius: 5px; }
.bar .link { color: #c69b6d; font-size: 15px; }
.bar .title { flex: 1; text-align: center; font-size: 16px; color: #eceef0; font-weight: 600; }
.btn { background: #c69b6d; color: #1b1204; border-radius: 8px; font-size: 13px; font-weight: 600; height: 26px;
  display: inline-flex; align-items: center; justify-content: center; padding: 0 14px; white-space: nowrap; }
.btn.q { background: rgba(255,255,255,.07); color: #eceef0; }
.x { color: #a3abb5; font-size: 16px; width: 22px; text-align: center; }
.ic { border-radius: 4px; display: block; }
.tab { height: 30px; margin-bottom: 2px; border-radius: 8px; background: rgba(198,155,109,.25); display: flex; align-items: center;
  padding: 0 9px 0 5px; gap: 8px; font-size: 13px; position: relative; }
.tab.on { background: #c69b6d; color: #1b1204; }
.tab .n { margin-left: auto; color: #c69b6d; font-size: 12px; font-weight: 600; }
.tab.on .n { color: #1b1204; }
.split { height: 12px; position: relative; }
.split::after { content: ""; position: absolute; left: 6px; right: 6px; top: -1px; height: 2px; background: rgba(198,155,109,.8); }
.head { color: #c69b6d; font-size: 14px; font-weight: 600; margin: 0 0 8px; }
.grid { display: grid; gap: 6px; margin-bottom: 14px; }
.row { height: 30px; border-radius: 8px; background: rgba(255,255,255,.05); display: flex; align-items: center;
  padding: 0 7px 0 5px; gap: 8px; font-size: 13px; white-space: nowrap; overflow: hidden; border: 1px solid transparent; }
.row span { flex: 1; overflow: hidden; text-overflow: ellipsis; }
.row.good { background: rgba(86,180,233,.16); border-color: #56b4e9; }
.row.bad { background: rgba(239,125,69,.16); border-color: #ef7d45; }
.row .mk { width: 13px; height: 13px; }
.row.dim { opacity: .55; }
.strip { position: absolute; left: 22px; right: 22px; bottom: 54px; border-radius: 12px; background: rgba(255,255,255,.03); }
.msg { position: absolute; left: 12px; top: 7px; height: 26px; display: flex; align-items: center; font-size: 13px; color: #a3abb5; }
.msg.bad { color: #ef7d45; }
.tools { position: absolute; right: 10px; top: 7px; display: flex; gap: 6px; }
.cards { position: absolute; left: 10px; top: 40px; display: flex; flex-wrap: wrap; gap: 8px; }
.card { width: 84px; height: 88px; border-radius: 12px; background: rgba(86,180,233,.16); border: 1px solid transparent; position: relative;
  display: flex; flex-direction: column; align-items: center; padding-top: 8px; }
.card.bad { background: rgba(239,125,69,.16); border: 2px solid #ef7d45; }
.card.plus { background: rgba(198,155,109,.12); color: #c69b6d; font-size: 34px; justify-content: center; padding: 0; }
.card .mk { position: absolute; right: 3px; top: 3px; width: 18px; height: 18px; }
.card .q { position: absolute; left: 50%; top: 31px; margin-left: 2px; font-size: 13px; font-weight: 700; color: #fff; text-shadow: 0 0 3px #000, 0 0 3px #000; }
.card .nm { font-size: 11px; text-align: center; line-height: 1.2; margin: 4px 5px 0; overflow: hidden; display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; }
.foot-row { position: absolute; left: 22px; right: 30px; bottom: 14px; height: 26px; display: flex; align-items: center; gap: 22px; font-size: 13px; }
.chk { display: flex; align-items: center; gap: 7px; }
.chk i { width: 18px; height: 18px; border-radius: 5px; background: rgba(86,180,233,.16); border: 1px solid #56b4e9; display: inline-block; position: relative; }
.chk i.off { background: rgba(255,255,255,.05); border-color: #6b737d; }
.chk i:not(.off)::after { content: "✓"; position: absolute; left: 3px; top: -3px; color: #56b4e9; font-size: 14px; font-weight: 700; }
.ver { position: absolute; bottom: 5px; left: 0; right: 0; text-align: center; font-size: 11px; color: #a3abb5; opacity: .7; }
"""

def page(name, kicker_text, headline, body, stage, scale=1.0, foot=True):
    footer = '<div class="foot">Free on CurseForge &middot; lists from <span>wowconsumes.com</span></div>' if foot else ""
    html = f"""<!DOCTYPE html><html><head><meta charset="utf-8"><style>{CSS}</style></head><body>
<div class="copy"><div class="kicker"><img src="{icon('inv_potion_04')}">{kicker_text}</div>
<h1>{headline}</h1><p>{body}</p></div>{footer}
<div class="stage" style="transform: translateY(-50%) scale({scale})">{stage}</div></body></html>"""
    path = os.path.join(HERE, name + ".html")
    open(path, "w", encoding="utf-8").write(html)
    return path

def img(src, size, cls="ic"):
    return f'<img class="{cls}" src="{src}" style="width:{size}px;height:{size}px">'

def item_row(i, cls="", mark=None):
    n, ic = ITEMS[i]
    mk = f'<img class="mk" src="{mark}">' if mark else ""
    return f'<div class="row {cls}">{img(icon(ic), 22)}<span>{n}</span>{mk}</div>'

def titlebar(title, buttons):
    return (f'<div class="bar"><img class="logo" src="{icon("inv_potion_04")}"><span class="link">wowconsumes.com</span>'
            f'<span class="title">{title}</span>{buttons}<span class="x">–</span><span class="x">✕</span></div>')

def nav(on, counts):
    tabs = [("Bosses - Preloaded Consumes", "inv_misc_head_dragon_01", None), ("My Consumes - Custom", "inv_misc_book_09", None)]
    tabs += [(t, ic, counts.get(t, f"0/{n}")) for (t, ic), n in zip(SECTIONS, SECTION_SIZES)]
    out = []
    for k, (t, ic, c) in enumerate(tabs):
        cnt = f'<span class="n">{c}</span>' if c else ""
        out.append(f'<div class="tab {"on" if t == on else ""}">{img(icon(ic), 22)}<span>{t}</span>{cnt}</div>')
        if k == 1:
            out.append('<div class="split"></div>')
    return f'<div style="position:absolute;left:22px;top:52px;width:250px">{"".join(out)}</div>'

# how many consumes each category holds (its tab says picked/total)
SECTION_SIZES = []
for m in re.finditer(r'\{ title = "[^"]+".*?rows = \{(.*?)\n      \} \}', data, re.S):
    ids = set(re.findall(r'(\d+)', " ".join(re.findall(r'\{ ([\d, ]+) \}', m.group(1)))))
    SECTION_SIZES.append(len(ids))

def cards(ids, bad=None, plus=True):
    out = []
    for i, q in ids:
        n, ic = ITEMS[i]
        b = i == bad
        qty = f'<span class="q">x{q}</span>' if q > 1 else ""
        out.append(f'<div class="card {"bad" if b else ""}">{img(icon(ic), 40)}{qty}'
                   f'<img class="mk" src="{CROSS if b else TICK}"><div class="nm">{n}</div></div>')
    if plus:
        out.append('<div class="card plus">+</div>')
    return "".join(out)

def options(right, card_ids, msg, msg_bad=False, bad=None, counts=None, w=980, h=720):
    strip_h = 50 + 88 + 12  # one row of cards
    return f"""<div class="win" style="width:{w}px;height:{h}px">
{titlebar("Options", '<span class="btn q">Test</span><span class="btn q">Import</span><span class="btn q">Export</span>')}
{nav(*([right[0], counts or {}]))}
<div style="position:absolute;left:{22 + 250 + 30}px;right:30px;top:52px;height:{h - 54 - strip_h - 52 - 10}px;overflow:hidden">{right[1]}</div>
<div class="strip" style="height:{strip_h}px"><div class="msg {"bad" if msg_bad else ""}">{msg}</div>
<div class="tools"><span class="btn q"><img src="{UNDO}" style="width:15px;height:15px;margin-right:5px;filter:{TAN}">Undo</span><span class="btn q">Auctionator</span><span class="btn q">Move icons</span><span class="btn q">Clear</span></div>
<div class="cards">{cards(card_ids, bad)}</div></div>
<div class="foot-row"><span class="chk"><i></i>Consume icons</span><span class="chk"><i></i>Raids</span><span class="chk"><i class="off"></i>Dungeons</span>
<span class="chk"><i class="off"></i>Open world</span><span style="flex:1"></span><span class="btn">Highlight in bags</span><span class="btn q">Consumes list</span></div>
<div class="ver">1.3.8</div></div>"""

first = lambda groups: [g[0] for g in groups]
FURY_CARDS = first(BRING)

# ---------------------------------------------------------------- 1. the bosses
classes = "".join(f'<div class="row" style="width:30px;padding:0;justify-content:center;{"background:rgba(86,180,233,.16);border:2px solid #56b4e9" if c == "warrior" else "opacity:.55"}">'
                  f'{img(icon("classicon_" + c), 24)}</div>'
                  for c in ["druid", "hunter", "mage", "paladin", "priest", "rogue", "shaman", "warlock", "warrior"])
specs = "".join(f'<div class="row {"good" if s == "Fury" else ""}">{img(icon(ic), 22)}<span>{s}</span>{f"<img class=mk src={TICK}>" if s == "Fury" else ""}</div>'
                for s, ic in [("Arms", "ability_warrior_savageblow"), ("Fury", "ability_warrior_innerrage"), ("Protection", "ability_warrior_defensivestance")])
chosen = {BOSS}
boss_rows = "".join(f'<div class="row {"good" if b in chosen else ""}">{img(PORTRAIT[b], 22)}<span>{b}</span>'
                    f'{f"<img class=mk src={TICK}>" if b in chosen else ""}</div>' for b, _ in HYJAL)
boss_rows += f'<div class="row"><img class="ic" src="{TICK}" style="width:22px;height:22px"><span style="color:#c69b6d">Select all bosses</span></div>'
bosses_page = f"""<div style="display:flex;gap:4px;align-items:center;margin-bottom:10px">{classes}<span style="margin-left:8px;font-size:13px">Warrior</span></div>
<div class="grid" style="grid-template-columns:repeat(3,1fr)">{specs}</div>
<div style="display:flex;justify-content:space-between;align-items:center;margin-top:4px"><div class="head">{RAID}</div><span class="btn q" style="height:24px">Clear bosses</span></div>
<div class="grid" style="grid-template-columns:repeat(3,1fr)">{boss_rows}</div>"""
pages = []
pages.append(page("1-bosses", "WoW Consumes", "Pick a boss.<br>Bring what the best bring.",
    f"Click a boss and your cards fill with the consumes the <b>top {TOP} logs</b> on wowconsumes.com used, for your class and spec. "
    "Every raid boss, every class, every spec, built into the addon.",
    options(("Bosses - Preloaded Consumes", bosses_page), FURY_CARDS, f"{BOSS} &middot; Fury Warrior &middot; top {TOP} logs"),
    scale=1.22))

# ---------------------------------------------------------------- 2. stacking
def section_rows(title):
    m = re.search(r'\{ title = "' + re.escape(title) + r'".*?rows = \{(.*?)\n      \} \}', data, re.S)
    return [(h, [int(x) for x in ids.split(",")]) for h, ids in re.findall(r'\{ "([^"]+)", "[^"]*", \{ ([\d, ]+) \} \}', m.group(1))]

picked = {12451: "good", 9206: "bad", 13452: "good", 12820: "good"}
elix = ""
for h, ids in section_rows("Elixirs & Jujus")[:5]:
    elix += f'<div class="head">{h}</div><div class="grid" style="grid-template-columns:repeat(3,1fr)">'
    elix += "".join(item_row(i, picked.get(i, ""), TICK if picked.get(i) == "good" else CROSS if picked.get(i) == "bad" else None) for i in ids)
    elix += "</div>"
stack_cards = [(12451, 1), (9206, 1), (13452, 1), (12820, 1)]
pages.append(page("2-stacking", "Which consumes stack?", "Blue stacks.<br>Orange conflicts.",
    "Pick consumes from every category and WoW Consumes checks them against the site's stacking rules. "
    "When two can't work together, it marks both and <b>tells you why</b>. The colours are safe for colourblind players.",
    options(("Elixirs & Jujus", elix), stack_cards, f"{ITEMS[12451][0]} and {ITEMS[9206][0]}: both raise Strength, and only the stronger one counts",
            msg_bad=True, bad=9206, counts={"Elixirs & Jujus": "4/41"}),
    scale=1.22))

# ---------------------------------------------------------------- 3. the consumes list
have = {}
for k, g in enumerate(BRING):
    have[g[0][0]] = (g[0][1] + (3 if k % 3 else 0)) if k not in (2, 6) else 0
lines = f'<div class="head" style="margin:6px 0 4px">Bring</div>'
def line(i, q, h, alt=False):
    n, ic = ITEMS[i]
    ok = h >= q
    pre = '<span style="color:#a3abb5">or</span> ' if alt else ""
    size = 16 if alt else 20
    return (f'<div style="display:flex;align-items:center;gap:6px;height:{22 if alt else 26}px;padding-left:{48 if alt else 0}px;font-size:{13 if alt else 14}px">'
            f'{img(icon(ic), size)}<span style="flex:1">{pre}<span style="color:#fff">{n}</span></span>'
            f'<span style="color:#a3abb5;font-size:12px">need {q}  &middot;  have {h}</span>'
            f'<img src="{TICK if ok else CROSS}" style="width:16px;height:16px;margin-left:6px"></div>')
for k, g in enumerate(BRING):
    i, q = g[0]
    lines += line(i, q, have[i])
    for j, (a, aq) in enumerate(g[1:3]):
        lines += line(a, aq, 0, True)
    lines += '<div style="height:4px"></div>'
lines += '<div class="head" style="margin:8px 0 4px">Optional</div>' if OPTIONAL else ''
for g in OPTIONAL:
    lines += line(g[0][0], g[0][1], 0)
listwin = f"""<div class="win" style="width:520px;padding-bottom:84px">{titlebar("Consumes list", "")}
<div style="padding:0 24px 0 18px"><div style="color:#a3abb5;font-size:13px;margin-bottom:6px">{BOSS} &middot; Fury Warrior &middot; top {TOP}</div>{lines}</div>
<div style="position:absolute;left:18px;right:24px;bottom:48px"><span class="btn q" style="width:100%">Make into Custom List</span></div>
<div style="position:absolute;left:18px;right:24px;bottom:16px;display:flex;justify-content:space-between"><span class="btn q">Options</span><span class="btn">Highlight in bags</span></div></div>"""
pages.append(page("3-list", "Consumes list", "Know what you have<br>before the pull.",
    "The whole list for the boss: <b>how many you need, how many are in your bags</b>, and the other items that do the same job. "
    "A tick when you're ready, a cross when you're short.",
    listwin, scale=1.12))

# ---------------------------------------------------------------- 4. the bag glow
want = {g[0][0]: "gold" for g in BRING} | {g[0][0]: "blue" for g in OPTIONAL}
junk = ["inv_misc_gem_bloodstone_01", "inv_fabric_mageweave_01", "inv_misc_pelt_wolf_01", "inv_ore_thorium_01", "inv_scroll_03",
        "inv_misc_herb_17", "inv_misc_food_15", "inv_misc_bandage_12", "inv_drink_07", "inv_misc_rune_01", "inv_gauntlets_04",
        "inv_misc_herb_10", "inv_misc_key_03", "inv_misc_stonetablet_05", "inv_jewelry_ring_05", "inv_misc_coin_02"]
slots = []
wanted = list(want.items())
for k in range(36):
    if k in (1, 4, 6, 10, 13, 17, 20, 23, 27, 31) and wanted:
        i, c = wanted.pop(0)
        slots.append((ITEMS[i][1], c))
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
pages.append(page("4-bags", "Highlight in bags", "Spot them in<br>your bags at once.",
    "One click and the consumes you need <b>glow gold</b>, the optional ones <b>glow blue</b>, and everything else dims. "
    "Works with Blizzard's bags, Bagnon, Baganator, ArkInventory, ElvUI and more.",
    bag, scale=1.35))

# ---------------------------------------------------------------- 5. the reminder icons
miss = [i for i, _ in FURY_CARDS][:6]
icons_row = "".join(f'<div style="position:relative">{img(icon(ITEMS[i][1]), 64)}'
                    '</div>' for i in miss)
reminder = f"""<div style="width:1000px;height:600px;border-radius:16px;overflow:hidden;position:relative;
background:linear-gradient(180deg,#24313a 0%,#1a2228 50%,#12171b 100%);box-shadow:0 30px 80px rgba(0,0,0,.6);border:1px solid #33383f">
<div style="position:absolute;left:0;right:0;top:150px;display:flex;justify-content:center;gap:10px">{icons_row}</div>
<div style="position:absolute;left:50%;top:320px;width:2px;height:120px;background:linear-gradient(#c69b6d,transparent);opacity:.0"></div>
<div style="position:absolute;bottom:26px;left:0;right:0;display:flex;justify-content:center;gap:4px">
{"".join(f'<div style="width:46px;height:46px;border-radius:6px;background:#0c0f11;border:1px solid #2c3238"></div>' for _ in range(12))}</div></div>"""
pages.append(page("5-icons", "Reminder icons", "Never pull<br>without your buffs.",
    "Out of combat in a raid, an icon shows for each consume <b>whose buff is missing or about to run out</b>. "
    "Click it to use the item. It all hides the moment combat starts.",
    reminder, scale=0.92))

# ---------------------------------------------------------------- save each one as a PNG
for p in pages:
    png = p[:-5] + ".png"
    subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
                    "--virtual-time-budget=8000", f"--screenshot={png}", "--window-size=1920,1080", "file:///" + p.replace("\\", "/")],
                   check=True, capture_output=True)
    print("made", png)
