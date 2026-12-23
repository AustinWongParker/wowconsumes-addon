-- A rough stand-in for the WoW client, enough to load WoW Consumes and click through it outside the game.
-- Frames remember what's set on them (shown, scripts, text, points); any other method does nothing.
-- It doesn't draw anything, so it only catches errors in the code, not wrong layouts.

local stub = { frames = {}, printed = {}, events = {}, bags = {}, now = 100 }

local Object = {}
local methods = {}
Object.__index = function(self, key)
    local m = methods[key]
    if m then
        return m
    end
    if type(key) == "string" and (key:match("^Set") or key:match("^Enable") or key:match("^Register")
            or key:match("^Clear") or key:match("^Start") or key:match("^StopMoving") or key:match("^HighlightText") or key:match("^AddLine")) then
        return function() end -- other setters: do nothing. Getters not listed above stay nil, as checks expect.
    end
    return nil
end

local function new(kind, name, parent)
    local o = setmetatable({ _kind = kind, _name = name, _parent = parent, _shown = true, _scripts = {},
        _width = 37, _height = 37, _level = 1, _id = 0, _alpha = 1 }, Object)
    if name then
        _G[name] = o
    end
    stub.frames[#stub.frames + 1] = o
    return o
end
stub.new = new

function methods:GetObjectType() return self._kind end
function methods:GetName() return self._name end
function methods:GetParent() return self._parent end
function methods:SetParent(p) self._parent = p end
function methods:Show() self._shown = true end
function methods:Hide() self._shown = false end
function methods:SetShown(v) self._shown = not not v end
function methods:IsShown() return self._shown end
function methods:IsVisible()
    local o = self
    while o do
        if not o._shown then return false end
        o = o._parent
    end
    return true
end
function methods:SetScript(what, fn) self._scripts[what] = fn end
function methods:GetScript(what) return self._scripts[what] end
function methods:HookScript(what, fn)
    local old = self._scripts[what]
    self._scripts[what] = function(...) if old then old(...) end fn(...) end
end
function methods:RegisterEvent(e) stub.events[e] = stub.events[e] or {}; stub.events[e][self] = true end
function methods:UnregisterEvent(e) if stub.events[e] then stub.events[e][self] = nil end end
function methods:SetText(t) self._text = t end
function methods:GetText() return self._text or "" end
function methods:SetID(id) self._id = id end
function methods:GetID() return self._id end
function methods:GetWidth() return self._width end
function methods:GetHeight() return self._height end
function methods:SetWidth(w) self._width = w end
function methods:SetHeight(h) self._height = h end
function methods:SetSize(w, h) self._width, self._height = w, h end
function methods:GetFrameLevel() return self._level end
function methods:SetFrameLevel(l) self._level = l end
function methods:GetFrameStrata() return "MEDIUM" end
function methods:SetPoint(...) self._point = { ... } end
function methods:GetPoint() return "CENTER", nil, "CENTER", 10, 20 end
function methods:GetCenter() return self._center and self._center[1] or 500, self._center and self._center[2] or 400 end
function methods:GetEffectiveScale() return 1 end
function methods:SetVerticalScroll(v) self._scroll = v end
function methods:GetVerticalScroll() return self._scroll or 0 end
function methods:GetThumbTexture()
    self._thumb = self._thumb or new("Texture", nil, self)
    return self._thumb
end
function methods:SetValue(v) self._value = v; if self._scripts.OnValueChanged then self._scripts.OnValueChanged(self, v) end end
function methods:GetValue() return self._value or 0 end
function methods:Raise() stub.front = self end
function methods:IsPlaying() return self._playing or false end
function methods:Play() self._playing = true end
function methods:Stop() self._playing = false end
function methods:CreateTexture(name) return new("Texture", name, self) end
function methods:CreateFontString(name) return new("FontString", name, self) end
function methods:CreateAnimationGroup() return new("AnimationGroup", nil, self) end
function methods:CreateAnimation(kind) return new(kind or "Animation", nil, self) end
function methods:Click(button)
    local fn = self._scripts.OnClick
    if fn then fn(self, button or "LeftButton") end
end

function CreateFrame(kind, name, parent, template)
    local f = new(kind, name, parent)
    f._template = template
    if template == "UIPanelScrollFrameTemplate" then
        f.ScrollBar = new("Slider", nil, f)
    end
    return f
end

UIParent = new("Frame", "UIParent")
Minimap = new("Frame", "Minimap")
Minimap._width, Minimap._height = 140, 140
GameTooltip = new("GameTooltip", "GameTooltip", UIParent)
UISpecialFrames = {}
SlashCmdList = {}
ITEM_QUALITY_COLORS = { [1] = { hex = "|cffffffff" } }
NUM_BAG_SLOTS = 4
BackdropTemplateMixin = {}

function GetTime() return stub.now end
function print(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[#parts + 1] = tostring(select(i, ...)) end
    stub.printed[#stub.printed + 1] = table.concat(parts, " ")
end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
tinsert = table.insert
function hooksecurefunc() end

-- Bags: stub.bags[bag][slot] = itemID
C_Container = {
    GetContainerNumSlots = function(bag) return stub.bags[bag] and 16 or 0 end,
    GetContainerItemID = function(bag, slot) return stub.bags[bag] and stub.bags[bag][slot] end,
}
C_Item = {
    GetItemCount = function(id)
        local n = 0
        for _, slots in pairs(stub.bags) do
            for _, item in pairs(slots) do
                if item == id then n = n + 1 end
            end
        end
        return n
    end,
    GetItemInfo = function(id)
        if id == 99999 then return nil end -- not loaded yet
        return "Item Name " .. id, "item:" .. id, 1, 1, 1, "Consumable", "Potion", 20, "", 134830
    end,
    RequestLoadItemDataByID = function() end,
}
C_AddOns = { GetAddOnMetadata = function(_, field) return field == "Version" and "9.8.7" or nil end, IsAddOnLoaded = function(name) return stub.loaded and stub.loaded[name] or false end }
C_Timer = { After = function(_, fn) stub.timers = stub.timers or {}; stub.timers[#stub.timers + 1] = fn end }

function OpenAllBags() stub.bagsOpened = (stub.bagsOpened or 0) + 1 end

-- The player, for the reminder. buffs: list of {name, spellId, duration, expirationTime}.
-- enchant[16] / enchant[17]: seconds left on that weapon's stone. offhand: {itemID, classID, subclassID}.
stub.player = { class = "WARRIOR", dead = false, combat = false, instance = 0, buffs = {}, enchant = {} }
function methods:SetAttribute(k, v) self._attr = self._attr or {}; self._attr[k] = v end
function methods:GetAttribute(k) return self._attr and self._attr[k] end
function methods:SetCooldown(start, length) self._cooldown = { start, length } end
function methods:SetChecked(v) self._checked = v end
function methods:SetTexture(t) self._texture = t end
function methods:SetAlpha(a) self._alpha = a end
function methods:GetAlpha() return self._alpha end
function methods:SetVertexColor(...) self._vertex = { ... } end
function methods:SetDuration(d) self._duration = d end
function methods:GetDuration() return self._duration end
function methods:SetTextColor(...) self._color = { ... } end
function methods:SetEnabled(v)
    local was = self:IsEnabled()
    self._disabled = not v
    local script = self._scripts and self._scripts[v and "OnEnable" or "OnDisable"]
    if script and was ~= self:IsEnabled() then script(self) end
end
function methods:IsEnabled() return not self._disabled end
function methods:GetStringWidth() return #(self._text or "") * 7 end
function methods:SetFontString(fs) self._fontString = fs end
function methods:Disable() self:SetEnabled(false) end
function methods:GetChecked() return self._checked end
function UnitClass() return "Warrior", stub.player.class end
function UnitIsDeadOrGhost() return stub.player.dead end
function InCombatLockdown() return stub.player.combat end
function GetInstanceInfo() return "Somewhere", stub.player.kind or (stub.player.instance == 0 and "none" or "raid"), 0, "", 40, 0, false, stub.player.instance end
C_UnitAuras = { GetAuraDataByIndex = function(_, i) return stub.player.buffs[i] end }
function GetWeaponEnchantInfo()
    local m, o = stub.player.enchant[16], stub.player.enchant[17]
    return m ~= nil, m and m * 1000, 0, 0, o ~= nil, o and o * 1000, 0, 0
end
function GetInventoryItemID(_, slot)
    return slot == 17 and stub.player.offhand and stub.player.offhand[1] or nil
end
C_Item.GetItemInfoInstant = function(id)
    local o = stub.player.offhand
    if o and o[1] == id then return id, "", "", "", 0, o[2], o[3] end
end

function stub.fire(event, ...)
    for frame in pairs(stub.events[event] or {}) do
        frame._scripts.OnEvent(frame, event, ...)
    end
end

function stub.runTimers()
    local t = stub.timers or {}
    stub.timers = {}
    for _, fn in ipairs(t) do fn() end
end

-- Runs every OnUpdate script once, as if `seconds` passed.
function stub.tick(seconds)
    stub.now = stub.now + seconds
    for _, f in ipairs(stub.frames) do
        local fn = f._scripts.OnUpdate
        if fn then fn(f, seconds) end
    end
end

-- Loads the addon's files, in the TOC's order, the way the game does: each gets (addonName, ns).
function stub.load(dir, tocName)
    local ns = {}
    local files = {}
    for line in io.lines(dir .. tocName) do
        line = line:gsub("%s+$", "")
        if line ~= "" and not line:match("^#") then
            files[#files + 1] = line
        end
    end
    for _, file in ipairs(files) do
        local chunk = assert(loadfile(dir .. file:gsub("\\", "/")))
        chunk("WowConsumes", ns)
    end
    return ns, files
end

return stub
