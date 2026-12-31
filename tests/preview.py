"""The Options window in a browser, to look at and click through without the game.

    python tests/preview.py            (then open http://localhost:8765; pip install lupa pillow if they're missing)

It runs the addon's own Lua in tests/wow_stub.lua's pretend client, and the page draws the frames that makes, where
their anchors put them. So the layout, the texts and what a click does are the addon's own. What isn't the same as in
the game: the fonts (WoW's aren't free), and dragging, typing and resizing, which don't work here. Item icons come from
Wowhead's icon server. Only this computer can open it, and nothing it does touches the game or your saved lists.
"""
import io
import json
import os
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

import lupa.lua51 as lupa
from PIL import Image, ImageFont

ROOT = Path(__file__).resolve().parent.parent
PORT = int(os.environ.get("PORT", "8765"))
os.chdir(ROOT)

# On top of the stub: remember what's needed to draw a frame, and write what's showing out as JSON.
LUA = r'''
local stub = dofile("tests/wow_stub.lua")
local meta = getmetatable(UIParent)
local old, more = meta.__index, {}
local function base(name) return function(...) return old(UIParent, name)(...) end end
meta.__index = function(self, key) return more[key] or old(self, key) end

function more:SetPoint(point, a, b, c, d)
    local rel, to, x, y = self._parent, point, 0, 0
    if type(a) == "table" then
        rel = a
        if type(b) == "string" then to, x, y = b, c or 0, d or 0 else x, y = b or 0, c or 0 end
    elseif type(a) == "number" then
        x, y = a, b or 0
    end
    self._pts = self._pts or {}
    self._pts[point] = { rel, to, x, y }
    self._point = { point, a, b, c, d }
end
function more:ClearAllPoints() self._pts = {} end
function more:SetAllPoints(rel)
    self._pts = { TOPLEFT = { rel or self._parent, "TOPLEFT", 0, 0 }, BOTTOMRIGHT = { rel or self._parent, "BOTTOMRIGHT", 0, 0 } }
end
function more:SetWidth(w) self._width, self._w = w, w end
function more:SetHeight(h) self._height, self._h = h, h end
function more:SetSize(w, h) self._width, self._w, self._height, self._h = w, w, h, h end
function more:SetFrameLevel(l) self._level, self._own = l, l end
function more:GetFrameLevel()
    if self._own then return self._own end
    return self._parent and self._parent:GetFrameLevel() + 1 or 1
end
function more:SetFrameStrata(s) self._strata = s end
function more:SetWordWrap(v) self._nowrap = not v end
function more:SetJustifyH(v) self._jh = v end
function more:SetJustifyV(v) self._jv = v end
function more:SetFontObject(v) self._font = v end
function more:SetFont(_, _, flags) self._font = flags == "OUTLINE" and "NumberIcon" or "" end -- the text on the consume icons
function more:SetShadowOffset(x, y) self._flat = x == 0 and y == 0 end
function more:SetNormalTexture(t) self._normal = t end
function more:SetThumbTexture(t) self:GetThumbTexture()._texture = t end
function more:SetMinMaxValues(low, high) self._low, self._high = low, high end
function more:SetRotation(r) self._turn = r end
function more:SetColorTexture(r, g, b, a) self._texture, self._vertex = "WHITE8X8", { r, g, b, a } end
function more:SetCheckedTexture(t) self._tick = t end
function more:SetScrollChild(c) self._child = c; c._pts = { TOPLEFT = { self, "TOPLEFT", 0, 0 } } end
function more:CreateTexture(name, layer)
    local t = base("CreateTexture")(self, name)
    t._layer = layer or "ARTWORK"
    return t
end
function more:CreateFontString(name, layer, font)
    local t = base("CreateFontString")(self, name)
    t._layer, t._font = layer or "ARTWORK", font
    return t
end
function more:SetFontString(fs) self._label = fs end
function more:SetText(t)
    self._text = t
    if self._label then self._label._text = t end -- a button's
end
function more:GetStringWidth()
    local text = (self._text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return WIDTH(text, self._font or "")
end
function more:Hide()
    local was = self._shown
    self._shown = false
    if was and self._scripts.OnHide then self._scripts.OnHide(self) end
end
function more:Show()
    local was = self._shown
    self._shown = true
    if not was and self._scripts.OnShow then self._scripts.OnShow(self) end
end
local raised = 0
function more:Raise() raised = raised + 1; self._raised = raised end
function more:SetShown(v) if v then self:Show() else self:Hide() end end

local ns = stub.load("./", "WowConsumes.toc")
C_AddOns.GetAddOnMetadata = function(_, field)
    if field ~= "Version" then return nil end
    for line in io.lines("WowConsumes.toc") do
        local v = line:match("^## Version: (%S+)")
        if v then return v end
    end
end
C_Item.GetItemInfo = function(id)
    local i = ns.Stack.Item(id)
    if not i then return nil end
    return i.name, "item:" .. id, 1, 1, 1, "Consumable", "Potion", 20, "", "Interface\\Icons\\" .. i.icon
end
local names = { WARRIOR = "Warrior", DRUID = "Druid", HUNTER = "Hunter", MAGE = "Mage", PALADIN = "Paladin",
    PRIEST = "Priest", ROGUE = "Rogue", SHAMAN = "Shaman", WARLOCK = "Warlock" }
LOCALIZED_CLASS_NAMES_MALE = names

-- The tooltip: its lines, and what it's beside
local tip
function GameTooltip:SetOwner(owner) tip = { owner = owner, lines = {} } end
function GameTooltip:SetText(t, r, g, b) if tip then tip.lines = { { t, r or 1, g or 0.82, b or 0 } } end end
function GameTooltip:AddLine(t, r, g, b) if tip then table.insert(tip.lines, { t, r or 1, g or 0.82, b or 0 }) end end
function GameTooltip:SetItemByID(id) self:SetText((C_Item.GetItemInfo(id)), 1, 1, 1) end
function GameTooltip:Hide() tip = nil end

stub.fire("ADDON_LOADED", "WowConsumes")
stub.fire("PLAYER_LOGIN")
ns.Options.spec = "Fury" -- there are no talents to read here
ns.Options.Show()
ns.Options.Clear()       -- no cards yet, and nothing for Undo
ns.Options.undo = nil
ns.Options.Draw()

local ids, byID = {}, {}
local function ID(o)
    if not o then return 0 end
    if o == UIParent then return 1 end
    if not ids[o] then
        byID[#byID + 1] = o
        ids[o] = #byID + 1
    end
    return ids[o]
end
local function quote(s)
    return '"' .. tostring(s):gsub('[%c"\\]', function(c) return string.format("\\u%04x", c:byte()) end) .. '"'
end
local function json(v)
    if type(v) == "table" then
        local out = {}
        if v[1] ~= nil or next(v) == nil then
            for n = 1, #v do out[n] = json(v[n]) end
            return "[" .. table.concat(out, ",") .. "]"
        end
        for k, x in pairs(v) do out[#out + 1] = quote(k) .. ":" .. json(x) end
        return "{" .. table.concat(out, ",") .. "}"
    elseif type(v) == "string" then
        return quote(v)
    end
    return tostring(v)
end
local DRAWN = { Frame = 1, Button = 1, CheckButton = 1, EditBox = 1, ScrollFrame = 1, Slider = 1, Texture = 1, FontString = 1 }
local function under(o)
    while o do
        if o == UIParent then return true end
        o = o._parent
    end
end

-- ICONS (a global): draw the consume icons and their menu too, as gallery/make_gallery.py does
function DUMP()
    local out = {}
    for n, o in ipairs(stub.frames) do
        if o._kind == "Slider" and o._thumb and o._high and o._high > o._low then -- where its thumb is
            local along = ((o._value or 0) - o._low) / (o._high - o._low)
            o._thumb._pts = { LEFT = { o, "LEFT", along * (o._width - o._thumb._width), 0 } }
        end
        if DRAWN[o._kind] and o ~= UIParent and o ~= Minimap and under(o) and o._parent ~= Minimap
                and o._layer ~= "HIGHLIGHT" and o:IsVisible() then
            local pts = {}
            for p, a in pairs(o._pts or {}) do pts[#pts + 1] = { p, ID(a[1]), a[2], a[3], a[4] } end
            local strata, s = nil, o
            while s and not strata do strata, s = s._strata, s._parent end
            if ICONS or strata and strata ~= "LOW" and strata ~= "MEDIUM" and strata ~= "HIGH" then -- not the icons over the game
            local alpha, up, root = 1, o, o
            while root._parent and root._parent ~= UIParent do root = root._parent end
            while up do alpha, up = alpha * (up._alpha or 1), up._parent end
            out[#out + 1] = { id = ID(o), parent = ID(o._parent), n = n, kind = o._kind, pts = pts, w = o._w or -1, h = o._h or -1,
                strata = strata or "MEDIUM", level = (o._layer and o._parent or o):GetFrameLevel(), layer = o._layer or "",
                alpha = alpha, root = root._raised or 0, text = (o._kind == "FontString" or o._kind == "EditBox") and tostring(o._text or "") or "", font = o._font or "",
                color = o._color or ((o._font or ""):find("^GameFontNormal") and { 1, 0.82, 0, 1 } or { 1, 1, 1, 1 }), tex = tostring(o._texture or o._normal or ""), vertex = o._vertex or { 1, 1, 1, 1 },
                turn = o._turn or 0, jh = o._jh or "CENTER", jv = o._jv or "MIDDLE", nowrap = o._nowrap or false, flat = o._flat or false,
                child = ID(o._child), scroll = o._scroll or 0, off = o._disabled or false,
                tick = o._checked and o._tick or "", mouse = o._scripts.OnClick ~= nil or o._scripts.OnEnter ~= nil }
            end
        end
    end
    return json({ frames = out, tip = tip and { owner = ID(tip.owner), lines = tip.lines } or false,
        log = stub.printed })
end
function DO(what, id)
    local o = byID[id - 1]
    if not o then return end
    if what == "click" then
        if o:IsEnabled() then
            if o._kind == "CheckButton" then o._checked = not o._checked end
            o:Click()
        end
    elseif what == "enter" and o._scripts.OnEnter then
        o._scripts.OnEnter(o)
    elseif what == "leave" and o._scripts.OnLeave then
        o._scripts.OnLeave(o)
    end
end
'''

PAGE = r'''<!DOCTYPE html><html><head><meta charset="utf-8"><title>WoW Consumes preview</title><style>
body { margin: 0; background: radial-gradient(ellipse at 60% 30%, #35414a, #12171b 70%); font-family: "Segoe UI", Arial, sans-serif;
  height: 100vh; overflow: hidden; user-select: none; }
#ui { width: 1040px; height: 760px; position: absolute; left: 0; top: 0; transform-origin: 0 0; }
#ui div, #ui img { position: absolute; box-sizing: border-box; }
.b { cursor: pointer; } .b:hover::after { content: ""; position: absolute; inset: 0; background: rgba(255,255,255,.07); border-radius: 8px; }
.b.off { cursor: default; } .b.off:hover::after, .b.cover:hover::after { display: none; } .b.cover { cursor: default; }
.t { display: flex; line-height: 1.15; white-space: pre-wrap; text-shadow: 1px 1px 0 rgba(0,0,0,.45); pointer-events: none; }
.t span { max-width: 100%; } .t.nw { white-space: pre; } .t.nw span { overflow: hidden; text-overflow: ellipsis; }
#tip { position: absolute; max-width: 270px; background: rgba(9,11,20,.95); border: 1px solid #6b737d; border-radius: 5px; padding: 7px 9px;
  font-size: 12px; line-height: 1.35; pointer-events: none; z-index: 99999; }
#tip p { margin: 0; }
#note { position: fixed; left: 12px; bottom: 8px; font-size: 12px; color: #a3abb5; } #note a { color: #c69b6d; }
</style></head><body><div id="ui"></div>
<div id="note">Preview: the addon's own code, outside the game. Fonts differ from WoW's. <a href="/reset">Start again</a></div>
<script>
const FONT = { GameFontHighlightSmall: 10, GameFontNormalSmall: 10, GameFontNormal: 12, GameFontHighlight: 12, GameFontNormalLarge: 16,
  GameFontHighlightLarge: 16, GameFontNormalHuge: 20, NumberFontNormal: 14, NumberIcon: 11, ChatFontNormal: 14 };
const STRATA = ["BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP"];
const LAYER = { "": 0, BACKGROUND: 1, BORDER: 2, ARTWORK: 3, OVERLAY: 4 };
const ui = document.getElementById("ui"), pen = document.createElement("canvas").getContext("2d");
const W = 1040, H = 760, scrolled = {};
let state, over = 0, busy = Promise.resolve();
const css = (c, a = 1) => `rgba(${c.slice(0, 3).map(x => Math.round(x * 255)).join()},${(c[3] ?? 1) * a})`;
const esc = s => s.replace(/&/g, "&amp;").replace(/</g, "&lt;");
const words = s => esc(s).replace(/\|c(..)(......)/g, '<b style="font-weight:inherit;color:#$2">').replace(/\|r/g, "</b>");
const size = f => FONT[f.font] || 12;

function draw() {
  const by = {}, box = { 1: { l: 0, t: 0, r: W, b: H } };
  for (const f of state.frames) by[f.id] = f;
  // Where a frame is, from its anchors: as the game does it
  function rect(id) {
    if (box[id]) return box[id];
    const f = by[id];
    if (!f) return box[1];
    box[id] = box[1]; // in case of a loop
    let x = {}, y = {};
    for (const [p, rel, to, dx, dy] of f.pts) {
      const r = rect(rel || f.parent);
      const px = to.includes("LEFT") ? r.l : to.includes("RIGHT") ? r.r : (r.l + r.r) / 2;
      const py = to.includes("TOP") ? r.t : to.includes("BOTTOM") ? r.b : (r.t + r.b) / 2;
      x[p.includes("LEFT") ? "a" : p.includes("RIGHT") ? "z" : "m"] = px + dx;
      y[p.includes("TOP") ? "a" : p.includes("BOTTOM") ? "z" : "m"] = py - dy;
    }
    let w = f.w, h = f.h;
    if (f.kind == "FontString") {
      pen.font = size(f) + 'px "Segoe UI"';
      const plain = f.text.replace(/\|c........|\|r/g, ""), wide = Math.ceil(pen.measureText(plain).width) + 1;
      if (w < 0) w = wide;
      const room = x.a != null && x.z != null ? x.z - x.a : w;
      if (h < 0) h = Math.ceil(size(f) * 1.2) * (f.nowrap ? 1 : Math.max(1, Math.ceil(wide / Math.max(1, room))));
    }
    const span = (o, n) => o.a != null && o.z != null ? [o.a, o.z] : o.a != null ? [o.a, o.a + n] : o.z != null ? [o.z - n, o.z]
      : o.m != null ? [o.m - n / 2, o.m + n / 2] : [0, 0];
    // an edge and the middle, as LEFT + TOP give: the edge decides
    const [l, r] = span(x, Math.max(0, w)), [t, b] = span(y, Math.max(0, h));
    return box[id] = { l, t, r, b };
  }
  // The scrolling area something is in, if any
  const inside = {};
  for (const f of state.frames) if (f.child) inside[f.child] = f;
  function area(f) {
    for (let p = f; p; p = by[p.parent]) if (inside[p.id]) return inside[p.id];
  }
  const list = state.frames.filter(f => f.pts.length).sort((a, b) => STRATA.indexOf(a.strata) - STRATA.indexOf(b.strata)
    || a.root - b.root || a.level - b.level || (LAYER[a.layer] ?? 3) - (LAYER[b.layer] ?? 3) || a.n - b.n);
  const html = [];
  for (const f of list) {
    let { l, t, r, b } = rect(f.id), clip = "";
    const s = area(f);
    if (s) {
      const v = rect(s.id), c = rect(s.child), range = Math.max(0, c.b - c.t - (v.b - v.t));
      const down = Math.min(range, Math.max(0, (scrolled[s.id] ?? 0)));
      scrolled[s.id] = down;
      t -= down; b -= down;
      if (b <= v.t || t >= v.b) continue;
      if (t < v.t || b > v.b) clip = `clip-path:inset(${Math.max(0, v.t - t)}px -9px ${Math.max(0, b - v.b)}px -9px);`;
    }
    const at = `left:${l}px;top:${t}px;width:${r - l}px;height:${b - t}px;opacity:${f.alpha};${clip}`;
    if (f.kind == "FontString") {
      if (!f.text) continue;
      const js = { LEFT: "flex-start", RIGHT: "flex-end", CENTER: "center" }[f.jh];
      html.push(`<div class="t ${f.nowrap ? "nw" : ""}" style="${at}font-size:${size(f)}px;color:${css(f.color)};${f.flat && !f.font.startsWith("Number") ? "text-shadow:none;" : ""}${f.font.startsWith("Number") ? "text-shadow:0 0 2px #000,0 0 2px #000,0 0 3px #000,0 0 3px #000;" : ""}justify-content:${js};` +
        `align-items:center;text-align:${f.jh.toLowerCase()}${f.h > 0 || f.pts.length > 1 ? ";overflow:hidden" : ""}"><span>${words(f.text)}</span></div>`);
    } else if (f.kind == "Texture") {
      const x = f.tex.replace(/\\/g, "/"), shape = x.match(/(fill|ring|thick)(\d+)\.tga$/);
      if (shape) {
        const line = shape[1] == "ring" ? 1 : 2;
        html.push(`<div style="${at}border-radius:${shape[2]}px;pointer-events:none;` + (shape[1] == "fill"
          ? `background:${css(f.vertex)}` : `border:${line}px solid ${css(f.vertex)}`) + `"></div>`);
      } else if (x.includes("WHITE8X8")) {
        html.push(`<div style="${at}background:${css(f.vertex)};pointer-events:none"></div>`);
      } else if (x.includes("ExpandArrow")) {
        html.push(`<div style="${at}pointer-events:none;transform:rotate(${-f.turn}rad)"><svg viewBox="0 0 12 12" width="100%" height="100%"
          style="display:block"><path d="M4 2l5 4-5 4z" fill="${css(f.vertex)}"/></svg></div>`);
      } else if (x.includes("Searchbox")) {
        html.push(`<div style="${at}pointer-events:none"><svg viewBox="0 0 14 14"><circle cx="6" cy="6" r="4" fill="none" stroke="#a3abb5"
          stroke-width="1.6"/><path d="M9 9l4 4" stroke="#a3abb5" stroke-width="1.8"/></svg></div>`);
      } else if (x.includes("CopperIcon")) {
        html.push(`<div style="${at}pointer-events:none"><svg viewBox="0 0 14 14" width="100%" height="100%" style="display:block"><circle cx="7" cy="7"
          r="6" fill="#b5623a" stroke="#6e341b"/><circle cx="6" cy="5.6" r="2.6" fill="#dd9468"/></svg></div>`);
      } else if (/Interface\/Icons\//i.test(x)) {
        html.push(`<img style="${at}border-radius:4px;pointer-events:none" src="https://wow.zamimg.com/images/wow/icons/large/${x.split("/").pop().toLowerCase()}.jpg">`);
      } else if (x.includes("/Media/")) {
        const tan = f.vertex[2] < .9 ? "filter:sepia(1) saturate(1.4) brightness(.8);" : "";
        html.push(`<img style="${at}${tan}pointer-events:none" src="/media/${x.split("/").pop()}">`);
      }
    } else if (f.parent == 1 && f.root) {
      html.push(`<div style="${at}opacity:1"></div>`); // a window: what's under it can't be clicked through it
    } else if (f.mouse) {
      const cover = r - l >= W;
      html.push(`<div class="b ${f.off ? "off" : ""} ${cover ? "cover" : ""}" data-id="${f.id}" style="${at}opacity:1"></div>`);
    }
    if (f.kind == "EditBox" && f.text) html.push(`<div class="t nw" style="${at}font-size:${size(f)}px;padding:0 4px;align-items:center;` +
      `justify-content:${{ LEFT: "flex-start", CENTER: "center" }[f.jh]}"><span>${words(f.text)}</span></div>`);
    if (f.tex.includes("LockButton")) html.push(`<div style="${at}pointer-events:none"><svg viewBox="0 0 30 30"><rect x="6" y="6" width="18" height="18"
      rx="3" fill="#1e2125" stroke="#6b737d"/><path d="M12 14v-2a3 3 0 0 1 6 0v2" fill="none" stroke="#ffd100" stroke-width="1.6"/>
      <rect x="10.5" y="14" width="9" height="7" rx="1" fill="#ffd100"/></svg></div>`); // the game's own picture isn't here
    if (f.tick) html.push(`<img style="${at}pointer-events:none" src="/media/tick.tga">`);
    if (f.kind == "ScrollFrame" && f.child) {
      const c = rect(f.child), high = b - t, all = c.b - c.t;
      if (all - high > 1) html.push(`<div style="left:${r + 6}px;top:${t + (scrolled[f.id] ?? 0) * high / all}px;width:8px;` +
        `height:${Math.max(24, high * high / all)}px;border-radius:4px;background:rgba(255,255,255,.25)"></div>`);
    }
  }
  if (state.tip) {
    const o = rect(state.tip.owner);
    let t = o.t;
    const s = by[state.tip.owner] && area(by[state.tip.owner]);
    if (s) t -= scrolled[s.id] ?? 0;
    html.push(`<div id="tip" style="left:${Math.min(W - 280, o.r + 4)}px;bottom:${H - t + 4}px">` +
      state.tip.lines.map(([x, ...c]) => `<p style="color:${css(c)}">${words(x)}</p>`).join("") + "</div>");
  }
  ui.innerHTML = html.join("");
  const shown = document.getElementById("tip"); // kept on the screen, as the game does
  if (shown && shown.offsetTop < 4) { shown.style.bottom = "auto"; shown.style.top = "4px"; }
  scrollers = state.frames.filter(f => f.kind == "ScrollFrame").map(f => [f.id, rect(f.id)]);
}
let scrollers = [], scale = 1;
function fit() {
  scale = Math.min(innerWidth / W, (innerHeight - 20) / H);
  ui.style.transform = `translate(${Math.max(0, (innerWidth - W * scale) / 2)}px,0) scale(${scale})`;
}
function go(path) { return busy = busy.then(() => fetch(path, { method: "POST" })).then(r => r.json()).then(s => { state = s; draw(); }); }
ui.addEventListener("click", e => { const id = e.target.dataset?.id; if (id) go("/do?what=click&id=" + id); });
ui.addEventListener("mouseover", e => {
  const id = +(e.target.dataset?.id || 0);
  if (id == over) return;
  const was = over; over = id;
  if (was) go("/do?what=leave&id=" + was);
  if (id) go("/do?what=enter&id=" + id);
});
addEventListener("wheel", e => {
  const r = ui.getBoundingClientRect(), x = (e.clientX - r.left) / scale, y = (e.clientY - r.top) / scale;
  for (const [id, b] of scrollers) if (x >= b.l && x <= b.r && y >= b.t && y <= b.b) { scrolled[id] = (scrolled[id] ?? 0) + Math.sign(e.deltaY) * 60; draw(); }
});
addEventListener("resize", fit);
fit(); go("/do");
</script></body></html>'''

lock = threading.Lock()


FONTS = {"GameFontHighlightSmall": 10, "GameFontNormalSmall": 10, "GameFontNormalLarge": 16, "GameFontHighlightLarge": 16, "NumberIcon": 11}


def width(text, font):
    """How wide a text is on the page, near enough"""
    try:
        return ImageFont.truetype("segoeui.ttf", FONTS.get(font, 12)).getlength(text)
    except OSError:
        return len(text) * FONTS.get(font, 12) * 0.55


def start():
    lua = lupa.LuaRuntime()
    lua.globals().WIDTH = lambda text, font, *_: width(text, font)
    lua.execute(LUA)
    return lua


class Handler(BaseHTTPRequestHandler):
    def answer(self, body, kind, status=200, **headers):
        self.send_response(status)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body)))
        for k, v in headers.items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        global game
        path = urlparse(self.path).path
        if path == "/":
            self.answer(PAGE.encode(), "text/html; charset=utf-8")
        elif path == "/reset":
            with lock:
                game = start()
            self.answer(b"", "text/plain", 303, Location="/")
        elif path.startswith("/media/") and (ROOT / "Media" / Path(path).name).is_file():
            out = io.BytesIO()
            Image.open(ROOT / "Media" / Path(path).name).convert("RGBA").save(out, "PNG")
            self.answer(out.getvalue(), "image/png")
        else:
            self.answer(b"not here", "text/plain", 404)

    def do_POST(self):
        q = parse_qs(urlparse(self.path).query)
        with lock:
            if "id" in q:
                game.globals().DO(q["what"][0], int(q["id"][0]))
            body = game.globals().DUMP()
        self.answer(body.encode(), "application/json; charset=utf-8")

    def log_message(self, *_):
        pass


if __name__ == "__main__":
    game = start()
    json.loads(game.globals().DUMP())  # fails here rather than in the browser
    print(f"WoW Consumes preview: http://localhost:{PORT}")
    sys.stdout.flush()
    ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
