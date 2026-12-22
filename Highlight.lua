-- WoW Consumes: makes the imported consumables glow in the bags and dims everything else.
--
-- Each bag addon has a small adapter in Adapters/ that lists its item buttons. The adapters only list buttons;
-- this file draws on them, so a new bag addon needs nothing but a new adapter:
--
--   ns.AddAdapter({
--       name = "Shown in /wc bags",
--       addons = { "FolderName" },       -- used only when one of these is loaded; leave out for always
--       collect = function(add) ... add(button, bag, slot, itemID) ... end,
--                 -- bag/slot may be nil (worked out by H.SlotOf); itemID may be given instead, false if empty
--       anchor = function() return theirInventoryFrame end,          -- shown frame to put our button beside
--   })

local _, ns = ...
local C = ns.C
local H = { active = false }
ns.Highlight = H

local adapters, enabled = {}, {}
function ns.AddAdapter(adapter)
    adapters[#adapters + 1] = adapter
end

local GOLD = { 1, 0.82, 0.1 }
local BLUE = { 0.35, 0.75, 1 }
local DIM_ALPHA = 0.7

-- Bag and slot of an item button, from whichever of the usual fields or methods it has.
local function num(v)
    return type(v) == "number" and v or nil
end
local function call(obj, method)
    local fn = obj[method]
    if type(fn) == "function" then
        local ok, v = pcall(fn, obj)
        return ok and num(v) or nil
    end
end
function H.SlotOf(button)
    local bag = call(button, "GetBagID") or num(button.bagID) or num(button.bagId) or num(button.BagID) or num(button.bag)
    local slot = num(button.slotID) or num(button.slotId) or num(button.SlotID) or num(button.slot) or call(button, "GetID")
    if not bag then
        local parent = button.GetParent and button:GetParent()
        bag = parent and call(parent, "GetID")
    end
    return bag, slot
end

-- ---------------------------------------------------------------- helpers for adapters

-- frame if it's on screen, else nil.
function ns.Visible(frame)
    if type(frame) == "table" and frame.IsVisible and frame:IsVisible() then
        return frame
    end
end

-- Calls add(button) for Name1, Name2, ... while they exist (pooled buttons named in order).
function ns.AddNamed(add, prefix, limit)
    for i = 1, limit or 2000 do
        local button = _G[prefix .. i]
        if not button then
            return
        end
        add(button)
    end
end

-- Calls fn(frame) for every shown frame below root that looks like an item button.
function ns.Walk(root, fn, depth)
    depth = depth or 0
    if depth > 10 or not (root and root.GetChildren) then
        return
    end
    local children = { root:GetChildren() }
    for _, child in ipairs(children) do
        if child.IsShown and child:IsShown() then
            local kind = child.GetObjectType and child:GetObjectType()
            if kind == "Button" or kind == "ItemButton" or kind == "CheckButton" then
                fn(child)
            end
            ns.Walk(child, fn, depth + 1)
        end
    end
end

-- ---------------------------------------------------------------- drawing on one button

-- Kept here, not on the button: some bag addons ask that nothing be stored on their (secure) buttons.
local overlays = setmetatable({}, { __mode = "k" })
H.overlays = overlays

local function Overlay(button)
    local o = overlays[button]
    if o then
        return o
    end
    o = CreateFrame("Frame", nil, button)
    o:SetAllPoints(button)
    o:SetFrameLevel((button:GetFrameLevel() or 1) + 6)
    o:EnableMouse(false)

    o.dim = o:CreateTexture(nil, "OVERLAY")
    o.dim:SetAllPoints(o)
    if o.dim.SetColorTexture then
        o.dim:SetColorTexture(0, 0, 0, DIM_ALPHA)
    else
        o.dim:SetTexture(0, 0, 0, DIM_ALPHA)
    end

    -- A solid 2px frame (always drawn) plus the soft action-button glow around it.
    o.edges = {}
    local function edge(a, b, w, h)
        local t = o:CreateTexture(nil, "OVERLAY", nil, 7)
        t:SetTexture("Interface\\Buttons\\WHITE8X8")
        t:SetPoint(a, o, a)
        t:SetPoint(b, o, b)
        if w then t:SetWidth(w) else t:SetHeight(h) end
        o.edges[#o.edges + 1] = t
    end
    edge("TOPLEFT", "TOPRIGHT", nil, 2)
    edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 2)
    edge("TOPLEFT", "BOTTOMLEFT", 2, nil)
    edge("TOPRIGHT", "BOTTOMRIGHT", 2, nil)
    o.glow = o:CreateTexture(nil, "OVERLAY", nil, 6)
    o.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    o.glow:SetBlendMode("ADD")
    o.glow:SetPoint("CENTER")

    local pulse = o:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.45)
    fade:SetDuration(0.7)
    o.pulse = pulse

    overlays[button] = o
    return o
end

local function Clear(button)
    local o = overlays[button]
    if o then
        o.pulse:Stop()
        o:Hide()
    end
end

local function Mark(button, part)
    local o = Overlay(button)
    o:Show()
    if part then
        local c = part == "bring" and GOLD or BLUE
        local size = (button:GetWidth() or 37) * 1.85
        o.glow:SetSize(size, size)
        o.glow:SetVertexColor(c[1], c[2], c[3])
        o.glow:Show()
        for _, t in ipairs(o.edges) do
            t:SetVertexColor(c[1], c[2], c[3])
            t:Show()
        end
        o.dim:Hide()
        if not o.pulse:IsPlaying() then
            o.pulse:Play()
        end
    else
        o.pulse:Stop()
        o.glow:Hide()
        for _, t in ipairs(o.edges) do
            t:Hide()
        end
        o.dim:Show()
    end
end

-- ---------------------------------------------------------------- one pass over the bags

local marked = {} -- buttons that have an overlay showing
local visibleCount = 0

local function Collect()
    local found = {}
    for _, adapter in ipairs(enabled) do
        if adapter.fallback and next(found) then
            break -- a known bag addon (or Blizzard's bags) is showing: no need to search every frame
        end
        C.Safe(adapter.name .. " bags", adapter.collect, function(button, bag, slot, itemID)
            if type(button) ~= "table" or found[button] or not button.IsVisible or not button:IsVisible() then
                return
            end
            if itemID == nil then -- false means "known to hold nothing we can name"
                if bag == nil or slot == nil then
                    local b, s = H.SlotOf(button)
                    bag, slot = bag or b, slot or s
                end
                itemID = C.ItemIDAt(bag, slot)
                if bag == nil or slot == nil then
                    return -- can't tell what's in it: leave it alone rather than dim it wrongly
                end
            end
            found[button] = itemID or false
        end)
    end
    return found
end

function H.Apply()
    local found = H.active and ns.wanted and Collect() or {}
    visibleCount = 0
    for button in pairs(marked) do
        if found[button] == nil then
            Clear(button)
            marked[button] = nil
        end
    end
    for button, itemID in pairs(found) do
        visibleCount = visibleCount + 1
        C.Safe("highlight", Mark, button, itemID and ns.wanted[itemID] or nil)
        marked[button] = true
    end
end

-- ---------------------------------------------------------------- the button beside the bags

local function BagButton()
    if H.button then
        return H.button
    end
    local b = CreateFrame("Button", "WowConsumesBagButton", UIParent)
    b:SetSize(28, 28)
    b:SetClampedToScreen(true)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexture("Interface\\Icons\\INV_Potion_54")
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b.on = b:CreateTexture(nil, "OVERLAY")
    b.on:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    b.on:SetBlendMode("ADD")
    b.on:SetAllPoints()
    b.on:Hide()
    b:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then
            ns.UI.Toggle()
        else
            H.Toggle()
        end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("WoW Consumes")
        if ns.plan then
            GameTooltip:AddLine(ns.Title(ns.plan), 1, 1, 1)
        end
        GameTooltip:AddLine(H.active and "Click: stop highlighting" or "Click: highlight the consumables in your bags", 0.8, 0.8, 0.8)
        GameTooltip:AddLine("Right-click: show the list", 0.8, 0.8, 0.8)
        if ns.db and ns.db.floating then
            GameTooltip:AddLine("Drag: move this button", 0.8, 0.8, 0.8)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetMovable(true)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function(self)
        if ns.db.floating then
            self:StartMoving()
        end
    end)
    b:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        ns.db.buttonPos = { point, relPoint, x, y }
    end)
    b:Hide()
    H.button = b
    return b
end

-- The first shown inventory frame of the bag addon(s) in use, or nil if the bags are closed.
local function OpenBagFrame()
    for _, adapter in ipairs(enabled) do
        if adapter.anchor then
            local ok, frame = C.Safe(adapter.name .. " bag frame", adapter.anchor)
            if ok and type(frame) == "table" and frame.IsVisible and frame:IsVisible() then
                return frame
            end
        end
    end
end

local docked
local function PlaceButton(frame)
    local b = BagButton()
    if not ns.plan then
        b:Hide()
        return
    end
    if ns.db.floating then
        if docked ~= "floating" then
            docked = "floating"
            b:ClearAllPoints()
            local pos = ns.db.buttonPos
            if pos then
                b:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
            else
                b:SetPoint("CENTER", 200, 0)
            end
            b:SetFrameStrata("HIGH")
        end
        b:Show()
    elseif frame then
        if docked ~= frame then
            docked = frame
            b:ClearAllPoints()
            b:SetPoint("TOPRIGHT", frame, "TOPLEFT", -2, -4)
            b:SetFrameStrata(frame:GetFrameStrata())
            b:SetFrameLevel((frame:GetFrameLevel() or 1) + 10)
        end
        b:Show()
    else
        docked = nil
        b:Hide()
    end
    b.on:SetShown(H.active)
end

-- ---------------------------------------------------------------- turning it on and off

local since, sinceSeen, startedAt, seenAny = 0, 0, 0, false

-- The Highlight button is in the list window and in Options: both say what a click will do
function H.Label()
    local text = H.active and "Stop highlighting" or "Highlight in bags"
    for _, f in ipairs({ ns.UI.frame or false, ns.Options and ns.Options.frame or false }) do
        if f and f.glow then f.glow:SetText(text) end
    end
end

-- What's still to get for the Bring list: { {id, qty, have, short}, ... }. As on the Consumes list, a group is ready
-- when the bags hold enough of any one of its items; when none is, the first (the recommended one) is what to get.
function H.Missing()
    local out = {}
    for _, alts in ipairs(ns.plan and ns.plan.bring or {}) do
        local ready, rows = ns.Parse.status(alts, C.ItemCount)
        local first = rows[1]
        if not ready and first then
            out[#out + 1] = { id = first.id, qty = first.qty, have = first.have, short = first.qty - first.have }
        end
    end
    return out
end

local function ItemName(id)
    local i = ns.Stack and ns.Stack.Item(id)
    return C.ItemInfo(id) or (i and i.name) or ("Item " .. id)
end

-- Says in chat whether the bags hold everything, and if not, how many of each to get.
function H.Report()
    local missing, total = H.Missing(), #(ns.plan and ns.plan.bring or {})
    if total == 0 then return end
    if #missing == 0 then
        ns.Say("you have everything you need (" .. total .. " of " .. total .. ").")
        return
    end
    ns.Say("you're short of " .. #missing .. " of " .. total .. ". To get:")
    for _, m in ipairs(missing) do
        print("   " .. m.short .. " x " .. ItemName(m.id) .. "  (have " .. m.have .. " of " .. m.qty .. ")")
    end
end

function H.On()
    if not ns.plan then
        ns.Say("pick a boss or import a list first: /wc")
        return
    end
    H.Report()
    H.active = true
    startedAt, seenAny = GetTime(), false
    if not OpenBagFrame() then
        C.OpenBags()
    end
    H.Apply()
    C.After(0.1, H.Apply) -- bag addons often draw their buttons a frame after opening
    PlaceButton(OpenBagFrame())
    H.Label()
end

function H.Stop()
    H.active = false
    H.Apply()
    if H.button then
        PlaceButton(OpenBagFrame())
    end
    H.Label()
end

function H.Toggle()
    if H.active then
        H.Stop()
    else
        H.On()
    end
end

-- Bags changed, or a new list was imported.
function H.Changed()
    if H.active then
        H.Apply()
    end
    PlaceButton(OpenBagFrame())
end

-- Every quarter second: dock the button to whatever bag frame is open, and while highlighting, redraw (bag
-- addons reuse buttons for other slots as they sort and filter) and stop once the bags are closed.
local function Tick(_, elapsed)
    since = since + elapsed
    if since < 0.25 then
        return
    end
    since = 0
    local frame = OpenBagFrame()
    PlaceButton(frame)
    if not H.active then
        return
    end
    H.Apply()
    if visibleCount > 0 then
        seenAny = true
    end
    if frame or visibleCount > 0 then
        sinceSeen = GetTime()
    elseif GetTime() - math.max(sinceSeen, startedAt) > 1.5 then
        if not seenAny then
            ns.Say("couldn't find the item buttons of your bags to highlight. /wc bags says which bag support is on.")
        end
        H.Stop() -- the bags were closed
    end
end

function H.Start()
    wipe(enabled)
    for _, adapter in ipairs(adapters) do
        local use = not adapter.addons
        for _, name in ipairs(adapter.addons or {}) do
            use = use or C.IsAddOnLoaded(name)
        end
        if use then
            enabled[#enabled + 1] = adapter
        end
    end
    -- Bag addons first: they hide Blizzard's bags, and their frames are the ones to dock to.
    table.sort(enabled, function(a, b) return (a.order or 50) < (b.order or 50) end)
    local ticker = CreateFrame("Frame")
    ticker:SetScript("OnUpdate", Tick)
end

function H.Describe()
    local names = {}
    for _, adapter in ipairs(enabled) do
        names[#names + 1] = adapter.name
    end
    return #names > 0 and table.concat(names, ", ") or "none yet (log in first)"
end
