-- WoW Consumes: the consumes reminder. A row of icons above the middle of the screen, one for each buff that is missing
-- or about to run out; clicking an icon uses the item. It shows while you're alive and out of combat, in the places
-- ticked in the options: raids, dungeons, the open world. Which buffs it checks is the player's own list, picked in the
-- options (Options.lua, rules in Stack.lua).
--
-- The icons are secure buttons, so the game lets a click use an item. Those may not be shown, hidden, moved or
-- re-pointed in combat, so all of that happens out of combat, and everything hides as combat starts.

local _, ns = ...
local C = ns.C
local R = {}
ns.Reminder = R

local SOON = 300 -- seconds left at which an icon shows again
local SIZE, GAP, ABOVE = 44, 4, 220
local ZOOM = 0.1
local BORDER, BORDER_OFFSET, BORDER_COLOR = 2, 1, { 0.85, 0.1, 0.1 }
local FONT, FONT_SIZE = "Fonts\\FRIZQT__.TTF", 11
local STONE_LENGTH = 1800 -- a sharpening stone's full time, for the swipe; the game doesn't say it

-- What the game calls each kind of place (2nd return of GetInstanceInfo) -> the option it goes by. Battlegrounds and
-- arenas aren't here, so it never shows there.
local PLACE = { raid = "raid", party = "dungeon", scenario = "dungeon", none = "world" }

-- Where this character wants the reminder: raids to begin with.
function R.Places()
    ns.db.remindIn = ns.db.remindIn or { raid = true }
    return ns.db.remindIn
end

-- The icons, made from this character's picks by Stack.Reminders: {label, icon, items, spells, names, kind,
-- slot (weapon coatings), needItem}. Items: what a click uses, the first one in the bags.
R.BUFFS = {}

-- Off-hand weapon types (item class 2) the OH Stone shows for: not shields or held-in-off-hand items.
local OFFHAND_WEAPONS = { [0] = true, [1] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true,
    [9] = true, [10] = true, [13] = true, [15] = true }

local function Secret(v)
    return _G.issecretvalue and issecretvalue(v)
end

local function InCombat()
    return InCombatLockdown and InCombatLockdown()
end

-- ------------------------------------------------------------------ what's on the player

-- Every buff on the player: spellID -> aura and name -> aura, each {expires, duration}.
function R.Buffs()
    local bySpell, byName = {}, {}
    local function add(name, spell, duration, expires)
        if Secret(name) or Secret(spell) or Secret(expires) then
            return
        end
        local aura = { expires = expires or 0, duration = duration or 0 }
        if spell then bySpell[spell] = aura end
        if name then byName[name] = aura end
    end
    for i = 1, 255 do
        if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
            local a = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
            if not a then break end
            add(a.name, a.spellId, a.duration, a.expirationTime)
        elseif UnitAura then
            local name, _, _, _, duration, expires, _, _, _, spell = UnitAura("player", i, "HELPFUL")
            if not name then break end
            add(name, spell, duration, expires)
        else
            break
        end
    end
    return bySpell, byName
end

-- seconds left and full length of a weapon's temporary enchant, or nil if it has none
function R.Enchant(slot)
    if not GetWeaponEnchantInfo then return nil end
    local hasMain, mainMs, _, _, hasOff, offMs = GetWeaponEnchantInfo()
    local has, ms
    if slot == 16 then has, ms = hasMain, mainMs else has, ms = hasOff, offMs end
    if Secret(has) or Secret(ms) then return nil end
    if not has then return nil end
    return (ms or 0) / 1000, STONE_LENGTH
end

function R.OffhandWeapon()
    local id = GetInventoryItemID and GetInventoryItemID("player", 17)
    if not id then return false end
    local getInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not getInstant then return false end
    local _, _, _, _, _, classID, subclassID = getInstant(id)
    return classID == 2 and OFFHAND_WEAPONS[subclassID] == true
end

local function Count(id)
    return C.ItemCount(id) or 0
end

local function FirstInBags(items)
    for _, id in ipairs(items) do
        if Count(id) > 0 then return id end
    end
end

-- Where and when: alive, out of combat, somewhere ticked in the options
function R.Allowed()
    if not ns.db or ns.db.reminderOff then return false end
    if InCombat() then return false end
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return false end
    if not GetInstanceInfo then return false end
    local _, kind = GetInstanceInfo()
    return PLACE[kind] ~= nil and R.Places()[PLACE[kind]] == true
end

-- For each buff: show it?, and if it's running low, when it started and how long it lasts (for the swipe).
function R.Wanted()
    local now = GetTime()
    local bySpell, byName = R.Buffs()
    local out = {}
    for i, b in ipairs(R.BUFFS) do
        local show, start, length = false, nil, nil
        if b.kind == "carry" then
            show = FirstInBags(b.items) == nil -- nothing to track: just remind to bring some
        elseif b.slot then
            if b.slot ~= 17 or R.OffhandWeapon() then
                local left, full = R.Enchant(b.slot)
                if not left then
                    show = true
                elseif left <= SOON then
                    show, start, length = true, now + left - full, full
                end
            end
        else
            local aura
            for _, spell in ipairs(b.spells or {}) do
                aura = aura or bySpell[spell]
            end
            for _, name in ipairs(b.names or {}) do
                aura = aura or byName[name]
            end
            if not aura then
                show = true
            elseif aura.expires > 0 and aura.expires - now <= SOON then
                show, start, length = true, aura.expires - aura.duration, aura.duration
            end
            if b.needItem and not FirstInBags(b.items) then
                show = false
            end
        end
        out[i] = { show = show, start = start, length = length }
    end
    return out
end

-- ------------------------------------------------------------------ the icons

local holder
R.icons = {}

local function Edge(f, a, b, c, d, horizontal)
    local t = f:CreateTexture(nil, "OVERLAY")
    t:SetTexture("Interface\\Buttons\\WHITE8X8")
    t:SetVertexColor(BORDER_COLOR[1], BORDER_COLOR[2], BORDER_COLOR[3], 1)
    t:SetPoint(a, f, b)
    t:SetPoint(c, f, d)
    if horizontal then t:SetHeight(BORDER) else t:SetWidth(BORDER) end
end

local function ShowTooltip(self)
    if not self.itemID then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then
        GameTooltip:SetItemByID(self.itemID)
    else
        GameTooltip:SetHyperlink("item:" .. self.itemID)
    end
    GameTooltip:AddLine("Click to use", 0, 1, 0)
    GameTooltip:Show()
end

local function MakeIcon(i)
    local f = CreateFrame("Button", "WowConsumesReminder" .. i, holder, "SecureActionButtonTemplate")
    f:SetSize(SIZE, SIZE)
    f:RegisterForClicks("AnyUp", "AnyDown")
    f:SetAttribute("type", "item")
    f:SetAttribute("unit", "player")
    f:Hide()

    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetAllPoints()
    local edge = ZOOM / 4 -- the aura's 10% zoom: 1 - zoom/2 of the picture shows, centred
    f.icon:SetTexCoord(edge, 1 - edge, edge, 1 - edge)

    -- A 2 px red border, its outer edge 1 px outside the icon
    local border = CreateFrame("Frame", nil, f)
    border:SetPoint("TOPLEFT", f, "TOPLEFT", -BORDER_OFFSET, BORDER_OFFSET)
    border:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", BORDER_OFFSET, -BORDER_OFFSET)
    border:SetFrameLevel(f:GetFrameLevel() + 2)
    Edge(border, "TOPLEFT", "TOPLEFT", "TOPRIGHT", "TOPRIGHT", true)
    Edge(border, "BOTTOMLEFT", "BOTTOMLEFT", "BOTTOMRIGHT", "BOTTOMRIGHT", true)
    Edge(border, "TOPLEFT", "TOPLEFT", "BOTTOMLEFT", "BOTTOMLEFT", false)
    Edge(border, "TOPRIGHT", "TOPRIGHT", "BOTTOMRIGHT", "BOTTOMRIGHT", false)

    f.cooldown = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
    f.cooldown:SetAllPoints()
    f.cooldown:SetDrawEdge(false)
    if f.cooldown.SetHideCountdownNumbers then
        f.cooldown:SetHideCountdownNumbers(false)
    end

    f.label = border:CreateFontString(nil, "OVERLAY")
    f.label:SetFont(FONT, FONT_SIZE, "OUTLINE")
    f.label:SetTextColor(1, 1, 1, 1)
    f.label:SetShadowColor(0, 0, 0, 1)
    f.label:SetShadowOffset(0, 0)
    f.label:SetJustifyH("CENTER")
    f.label:SetPoint("TOP", f, "BOTTOM", 0, -4)

    f:SetScript("OnEnter", ShowTooltip)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return f
end

local function Configure(f, b)
    f.buff = b
    f.icon:SetTexture("Interface\\Icons\\" .. b.icon)
    f.label:SetText(b.label)
    f:SetAttribute("target-slot", b.slot)
end

-- Makes the icons again from this character's picks. Secure buttons can't change in combat, so a change made
-- then waits for combat to end.
function R.Rebuild()
    if not holder then return end
    if InCombat() then
        R.dirty = true
        return
    end
    R.dirty = false
    R.BUFFS = ns.Stack.Reminders(ns.db.picks or {})
    for i, b in ipairs(R.BUFFS) do
        R.icons[i] = R.icons[i] or MakeIcon(i)
        Configure(R.icons[i], b)
    end
    for i = #R.BUFFS + 1, #R.icons do
        R.icons[i].buff = nil
        R.icons[i]:Hide()
    end
    R.Update()
end

-- Where the row sits: the middle of the screen, 220 px up, unless it has been dragged somewhere else.
function R.Place()
    if not holder or InCombat() then return end
    local pos = ns.db and ns.db.reminderPos
    holder:ClearAllPoints()
    holder:SetPoint("CENTER", UIParent, "CENTER", pos and pos[1] or 0, pos and pos[2] or ABOVE)
end

local function SavePlace()
    holder:StopMovingOrSizing()
    local x, y = holder:GetCenter()
    local ux, uy = UIParent:GetCenter()
    if x and ux then
        ns.db.reminderPos = { math.floor(x - ux + 0.5), math.floor(y - uy + 0.5) }
    end
    R.Place()
end

-- Unlocked: every icon shows as a preview, under a green layer that can be dragged. Locked: back to normal.
function R.SetLocked(locked)
    if InCombat() then
        ns.Say("the reminder can't be moved in combat.")
        return
    end
    R.unlocked = not locked
    if not locked then
        ns.Say("Consumes reminder unlocked: drag it where you like, then click the lock.")
    end
    R.Update()
end

-- The test: an icon for every card, as if all of it were missing before a pull, wherever you are. Clicking the icons
-- uses nothing. It ends with its button, the one in the options, or combat. over: what to do once it ends.
function R.Test(on, over)
    if on and InCombat() then
        ns.Say("the reminder can't be tested in combat.")
        return
    end
    if on and #R.BUFFS == 0 then
        ns.Say("add some consumes to your cards first.")
        return
    end
    R.testing, R.over = on or nil, on and over or nil
    R.Update()
    return R.testing
end

local function LockTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(R.unlocked and "Lock the reminder" or "Unlock to move the reminder")
    GameTooltip:Show()
end

function R.Make()
    if holder then return end
    holder = CreateFrame("Frame", "WowConsumesReminder", UIParent)
    holder:SetSize(SIZE, SIZE)
    holder:SetFrameStrata("HIGH")
    holder:SetMovable(true)
    holder:SetClampedToScreen(true)
    R.holder = holder
    R.Place()

    -- The drag layer, shown only while unlocked. It covers the icons, so they can't be clicked then.
    local mover = CreateFrame("Frame", "WowConsumesReminderMover", holder)
    mover:SetPoint("TOPLEFT", holder, "TOPLEFT", -4, 4)
    mover:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 4, -20)
    mover:SetFrameLevel(holder:GetFrameLevel() + 10)
    mover:EnableMouse(true)
    mover:RegisterForDrag("LeftButton")
    mover:SetScript("OnDragStart", function()
        if not InCombat() then holder:StartMoving() end
    end)
    mover:SetScript("OnDragStop", SavePlace)
    mover.bg = mover:CreateTexture(nil, "BACKGROUND")
    mover.bg:SetAllPoints()
    mover.bg:SetColorTexture(0.1, 0.8, 0.1, 0.3)
    mover.text = mover:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    mover.text:SetPoint("TOP", mover, "BOTTOM", 0, -2)
    mover.text:SetText("Drag to move, then click the lock")
    mover:Hide()
    R.mover = mover

    -- The lock, just above the row's top right corner
    local lock = CreateFrame("Button", "WowConsumesReminderLock", holder)
    lock:SetSize(20, 20)
    lock:SetPoint("BOTTOMRIGHT", holder, "TOPRIGHT", 4, 2)
    lock:SetFrameLevel(holder:GetFrameLevel() + 12)
    lock:SetScript("OnClick", function() R.SetLocked(not not R.unlocked) end)
    lock:SetScript("OnEnter", LockTooltip)
    lock:SetScript("OnLeave", function() GameTooltip:Hide() end)
    lock:Hide()
    R.lock = lock

    -- Under the row while testing
    local done = ns.Skin.Button(holder, "End test", 90)
    done:SetPoint("TOP", holder, "BOTTOM", 0, -24)
    done:SetScript("OnClick", function()
        local over = R.over
        R.Test(false)
        if over then over() end
    end)
    done:Hide()
    R.done = done
end

local function ShowLock()
    local unlocked = R.unlocked
    local state = unlocked and "Unlocked" or "Locked"
    R.lock:SetNormalTexture("Interface\\Buttons\\LockButton-" .. state .. "-Up")
    R.lock:SetPushedTexture("Interface\\Buttons\\LockButton-" .. state .. "-Down")
    R.lock:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    R.lock.state = state
    R.lock:SetShown(unlocked or R.shown > 0)
    R.mover:SetShown(unlocked)
    R.done:SetShown(R.testing and not unlocked)
end

function R.HideAll()
    if InCombat() then return end -- too late: PLAYER_REGEN_DISABLED hid them before lockdown
    for _, f in ipairs(R.icons) do
        f:Hide()
    end
    R.shown = 0
    ShowLock()
end

-- Works out which icons show and lays them out in a centred row. Only ever out of combat.
function R.Update()
    if not holder or InCombat() then return end
    if not R.unlocked and not R.testing and not R.Allowed() then
        R.HideAll()
        return
    end
    local wanted = R.Wanted()
    local row = {}
    for i, f in ipairs(R.icons) do
        local w = wanted[i]
        local test = R.testing and w and (f.buff.slot ~= 17 or R.OffhandWeapon())
        if w and (w.show or R.unlocked or test) then
            row[#row + 1] = f
            local id = not R.testing and FirstInBags(f.buff.items) or nil
            f.itemID = id
            f:SetAttribute("item", id and ("item:" .. id) or nil)
            if w.start and w.length and w.length > 0 and not R.testing then
                f.cooldown:SetCooldown(w.start, w.length)
                f.cooldown:Show()
            else
                f.cooldown:Hide()
            end
            f:Show()
        else
            f.itemID = nil
            f:Hide()
        end
    end
    local width = #row * SIZE + math.max(0, #row - 1) * GAP
    holder:SetWidth(math.max(SIZE, width))
    for n, f in ipairs(row) do
        f:ClearAllPoints()
        f:SetPoint("CENTER", holder, "CENTER", -width / 2 + SIZE / 2 + (n - 1) * (SIZE + GAP), 0)
    end
    R.shown = #row
    ShowLock()
end

-- ------------------------------------------------------------------ events

local events = CreateFrame("Frame")
local pending, elapsed = false, 0

local function Soon()
    pending = true
end

events:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_REGEN_DISABLED" then
        -- Fires just before combat lockdown starts, the last moment secure buttons can be hidden.
        for _, f in ipairs(R.icons) do
            f:Hide()
        end
        R.shown = 0
        if R.lock then
            R.lock:Hide()
            R.mover:Hide()
            R.done:Hide()
        end
        R.testing, R.over = nil, nil
    elseif event == "PLAYER_REGEN_ENABLED" and R.dirty then
        C.Safe("reminder", R.Rebuild)
    elseif event == "UNIT_AURA" or event == "UNIT_INVENTORY_CHANGED" then
        if unit == "player" then Soon() end
    else
        Soon()
    end
end)

-- Buff timers run down without any event, so check once a second as well.
events:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + (dt or 0)
    if pending or elapsed >= 1 then
        pending, elapsed = false, 0
        C.Safe("reminder", R.Update)
    end
end)

function R.Start()
    R.Make()
    for _, e in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
        "ZONE_CHANGED_NEW_AREA", "UNIT_AURA", "UNIT_INVENTORY_CHANGED", "BAG_UPDATE_DELAYED",
        "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do
        pcall(events.RegisterEvent, events, e)
    end
    if not ns.db.picks then
        ns.db.picks = ns.Stack.Default()
    end
    C.Safe("reminder", R.Rebuild)
end

-- /wc reminder [on|off|test]
function R.Command(arg)
    arg = (arg or ""):lower()
    if arg == "unlock" or arg == "move" then
        R.SetLocked(false)
        return
    elseif arg == "lock" then
        R.SetLocked(true)
        return
    elseif arg == "test" then
        R.Test(not R.testing)
        return
    elseif arg == "on" or (arg == "" and ns.db.reminderOff) then
        ns.db.reminderOff = nil
        ns.Say("Consumes reminder on. Pick what it checks in /wc options.")
    else
        ns.db.reminderOff = true
        ns.Say("Consumes reminder off. /wc reminder to turn it back on.")
    end
    if InCombat() then
        ns.Say("it will change when combat ends.")
    end
    C.Safe("reminder", R.Update)
end
