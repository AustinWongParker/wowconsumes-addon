-- WoW Consumes: the consumes reminder ("Consume icons" to players). A row of icons above the middle of the screen, one for each buff that is missing
-- or about to run out; clicking an icon uses the item. It shows while you're alive and out of combat, in the places
-- ticked in the options: raids, dungeons, the open world. Which buffs it checks is the player's own list, picked in the
-- options (Options.lua, rules in Stack.lua).
--
-- The icons are secure buttons, so the game lets a click use an item. Those may not be shown, hidden, moved or
-- re-pointed in combat, so all of that happens out of combat, and everything hides as combat starts.
--
-- Also: how many you have in your bags; what each one is above it, if ticked in the menu; a swipe while the global
-- cooldown (or the item's own) means it can't be used yet; the seconds until Well Fed on the food icon while you eat; a question first when using it would replace a buff you have; and, under the mouse, a row
-- above the icon of the other items in your bags that do the same job. A right-click opens a menu (Menu.lua).

local _, ns = ...
local C = ns.C
local R = {}
ns.Reminder = R

local EARLY = 5 -- minutes left at which an icon shows again, unless the menu's box says otherwise
R.MOST_EARLY = 60
local SIZE, GAP, ABOVE = 44, 4, 220
R.MOST_GAP = 100 -- the widest GAP the menu's slider gives
local ZOOM = 0.1
local NONE_ALPHA = 0.6 -- the picture of one you have none of
local BORDER, BORDER_OFFSET, BORDER_COLOR = 2, 1, ns.Skin.BAD
local FONT, FONT_SIZE = "Fonts\\FRIZQT__.TTF", 11
local STONE_LENGTH = 1800 -- a sharpening stone's full time, for the swipe; the game doesn't say it

-- What the game calls each kind of place (2nd return of GetInstanceInfo) -> the option it goes by. Battlegrounds and
-- arenas aren't here, so it never shows there.
local PLACE = { raid = "raid", party = "dungeon", scenario = "dungeon", none = "world" }

-- Where this character wants the reminder: raids and the open world to begin with. A character that has a saved
-- setting keeps it.
function R.Places()
    ns.db.remindIn = ns.db.remindIn or { raid = true, world = true }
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

-- The game can hide buffs from addons, also out of combat (while a boss is still being fought). Reading them then is an
-- error, so ask first; and in case it doesn't say, an error means the same.
local function BuffsHidden()
    local ask = C_Secrets and C_Secrets.ShouldAurasBeSecret
    if not ask then return false end
    local ok, hidden = pcall(ask)
    return ok and not Secret(hidden) and hidden == true
end

-- Every buff on the player: spellID -> aura and name -> aura, each {expires, duration}. While the game hides them:
-- two empty tables and true, as nobody can say what's missing.
function R.Buffs()
    if BuffsHidden() then return {}, {}, true end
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
            local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
            if not ok then return {}, {}, true end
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

-- How many the bags hold of everything a click on an icon could use
function R.InBags(b)
    local n = 0
    for _, id in ipairs(b.items) do n = n + Count(id) end
    return n
end

local function FirstInBags(items)
    for _, id in ipairs(items) do
        if Count(id) > 0 then return id end
    end
end

-- The tooltip's colours: the skin's blue, orange and grey
local GOOD, BAD, DIM = ns.Skin.GOOD, ns.Skin.BAD, ns.Skin.DIM
local WHITE = { 1, 1, 1 }

local function ItemName(id)
    local i = ns.Stack.Item(id)
    return C.ItemInfo(id) or (i and i.name) or ("Item " .. id)
end

-- ------------------------------------------------------------------ what replaces what

-- A stacking group with room for one buff, so using a second one replaces the first. Not weapon coatings: each hand
-- takes its own, and the icons already go by hand.
local function Limited(g)
    local rule = ns.Data.groups[g]
    return rule ~= nil and rule[1] == 1 and g ~= "weapon"
end

-- group -> every item the addon knows in it: the categories' items in their order, then the boss lists' others
local byGroup
function R.ItemsIn(g)
    if not byGroup then
        byGroup = {}
        local seen = {}
        local function add(id)
            if seen[id] then return end
            seen[id] = true
            local i = ns.Stack.Item(id)
            for _, group in ipairs(i and i.groups or {}) do
                byGroup[group] = byGroup[group] or {}
                table.insert(byGroup[group], id)
            end
        end
        for _, section in ipairs(ns.Data.sections) do
            for _, row in ipairs(section.rows) do
                for _, id in ipairs(row[3]) do add(id) end
            end
        end
        local rest = {}
        for id in pairs(ns.Bosses and ns.Bosses.items or {}) do rest[#rest + 1] = id end
        table.sort(rest)
        for _, id in ipairs(rest) do add(id) end
    end
    return byGroup[g] or {}
end

-- The buff the game gives while you sit and eat. Well Fed comes after 10 seconds of it.
local EATING = { "Food", "Food & Drink" }
function R.Eating(byName)
    if not byName then
        local _
        _, byName = R.Buffs()
    end
    for _, name in ipairs(EATING) do
        if byName[name] then return byName[name] end
    end
end

-- When Well Fed comes, for the buff Eating gave: 10 seconds after sitting down to eat. If the game doesn't say when that
-- was, it's when it was first seen.
local TO_EAT = 10
local ateAt
function R.FedAt(eating)
    if not eating then
        ateAt = nil
        return nil
    end
    ateAt = ateAt or GetTime()
    if eating.expires > 0 and eating.duration > 0 then return eating.expires - eating.duration + TO_EAT end
    return ateAt + TO_EAT
end

-- The food icon's text while eating. After the 10 seconds, food that gives no Well Fed is only being eaten.
local function EatingText(fedAt)
    local left = math.ceil((fedAt or 0) - GetTime())
    return left > 0 and "Fed in " .. left .. "s" or "Eating..."
end

-- What using item id would take off you: the buffs you have now from other items that share a group with room for
-- one. own: the icon's own items, whose buff it's there to put back when it runs low, so they don't count.
-- Returns { {name =, why =}, ... }, why in the site's words.
function R.Overrides(id, own)
    local item = ns.Stack.Item(id)
    if not item or (item.kind ~= "buff" and item.kind ~= "fed") then return {} end
    own = own or {}
    local bySpell, byName = R.Buffs()
    local now = GetTime()
    local out, seen = {}, {}
    for _, g in ipairs(item.groups) do
        if Limited(g) then
            local why = ns.Data.groups[g][2]
            if g == "fed" then
                -- Every food's buff is called Well Fed, so it can't say whose it is: only ask while it has
                -- plenty of time left. Running low, eating again is the point.
                local fed = byName["Well Fed"]
                if fed and not seen["Well Fed"] and (fed.expires == 0 or fed.expires - now > R.Early() * 60) then
                    seen["Well Fed"] = true
                    out[#out + 1] = { name = "Well Fed", why = why }
                end
            else
                for _, other in ipairs(R.ItemsIn(g)) do
                    local o = ns.Stack.Item(other)
                    if other ~= id and not own[other] and o and o.kind == "buff" and not seen[o.name]
                        and not (o.spell and o.spell == item.spell) then
                        if (o.spell and bySpell[o.spell]) or byName[o.name] then
                            seen[o.name] = true
                            out[#out + 1] = { name = o.name, why = why }
                        end
                    end
                end
            end
        end
    end
    return out
end

-- The other items in the bags that do an icon's job: its own other choices, then anything that would replace its
-- buff. current: the one a click on the icon uses, left out.
local MOST_ALTERNATIVES = 8
function R.Alternatives(b, current)
    local out, seen = {}, {}
    if current then seen[current] = true end
    local function add(id)
        if seen[id] or #out >= MOST_ALTERNATIVES then return end
        seen[id] = true
        local i = ns.Stack.Item(id)
        if not i or Count(id) == 0 then return end
        if b.slot == 17 and i.name:find("Oil") then return end -- oils only go on a main hand
        out[#out + 1] = id
    end
    for _, id in ipairs(b.items) do add(id) end
    for _, id in ipairs(b.items) do
        local i = ns.Stack.Item(id)
        for _, g in ipairs(i and i.groups or {}) do
            if Limited(g) or (b.slot and g == "weapon") then
                for _, other in ipairs(R.ItemsIn(g)) do add(other) end
            end
        end
    end
    return out
end

-- When an item can next be used: its own cooldown or the global cooldown, whichever ends later.
-- Returns start, length, or nothing if it's ready.
local GCD_SPELL = 61304 -- the game's stand-in spell for the global cooldown
function R.Cooldown(id)
    local start, length, ends = nil, nil, 0
    local function consider(s, l, enabled)
        if Secret(s) or Secret(l) or Secret(enabled) then return end
        if enabled == false or enabled == 0 then return end
        if s and l and s > 0 and l > 0 and s + l > ends then
            start, length, ends = s, l, s + l
        end
    end
    local itemCooldown = (C_Container and C_Container.GetItemCooldown) or _G.GetItemCooldown
    if itemCooldown and id then consider(itemCooldown(id)) end
    if C_Spell and C_Spell.GetSpellCooldown then
        local cd = C_Spell.GetSpellCooldown(GCD_SPELL)
        if type(cd) == "table" then consider(cd.startTime, cd.duration, cd.isEnabled) end
    elseif _G.GetSpellCooldown then
        consider(GetSpellCooldown(GCD_SPELL))
    end
    if start and ends > GetTime() then return start, length end
end

local function Own(b)
    if not b.own then
        b.own = {}
        for _, id in ipairs(b.items) do b.own[id] = true end
    end
    return b.own
end

-- The buffs that count for an icon: its own items' buffs, and any other item's buff that takes the same place (a
-- group with room for one), since you can't have both. Juju Might counts for Winterfall Firewater's icon.
local function Covers(b)
    if not b.cover then
        local spells, names, seen = {}, {}, {}
        local function add(spell, name)
            if spell and not seen[spell] then
                seen[spell] = true
                spells[#spells + 1] = spell
            end
            if name and not seen[name] then
                seen[name] = true
                names[#names + 1] = name
            end
        end
        for _, spell in ipairs(b.spells or {}) do add(spell, nil) end
        for _, name in ipairs(b.names or {}) do add(nil, name) end
        for _, id in ipairs(b.items or {}) do
            local i = ns.Stack.Item(id)
            for _, g in ipairs(i and i.groups or {}) do
                if Limited(g) and g ~= "fed" then
                    for _, other in ipairs(R.ItemsIn(g)) do
                        local o = ns.Stack.Item(other)
                        if o and o.kind == "buff" then add(o.spell, o.name) end
                    end
                end
            end
        end
        b.cover = { spells = spells, names = names }
    end
    return b.cover
end
R.Covers = Covers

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
    local now, soon = GetTime(), R.Early() * 60
    local bySpell, byName, hidden = R.Buffs()
    local eating = R.Eating(byName)
    local fedAt = R.FedAt(eating)
    local out = {}
    for i, b in ipairs(R.BUFFS) do
        local show, start, length, eat, unknown = false, nil, nil, nil, nil
        if b.kind == "carry" then
            show = FirstInBags(b.items) == nil -- nothing to track: just remind to bring some
        elseif b.slot then
            if b.slot ~= 17 or R.OffhandWeapon() then
                local left, full = R.Enchant(b.slot)
                if not left then
                    show = true
                elseif left <= soon then
                    show, start, length = true, now + left - full, full
                end
            end
        elseif hidden then
            unknown = true -- it may well be on: don't say it's missing
        else
            -- any buff that does its job, the one with the most time left (0: no end)
            local aura
            local function consider(a)
                if not a then return end
                if not aura or (aura.expires ~= 0 and (a.expires == 0 or a.expires > aura.expires)) then
                    aura = a
                end
            end
            local cover = Covers(b)
            for _, spell in ipairs(cover.spells) do consider(bySpell[spell]) end
            for _, name in ipairs(cover.names) do consider(byName[name]) end
            if not aura and b.kind == "fed" and eating then
                -- sitting and eating: the swipe runs until Well Fed comes
                show, eat = true, fedAt
                if fedAt > now then start, length = fedAt - TO_EAT, TO_EAT end
            elseif not aura then
                show = true
            elseif aura.expires > 0 and aura.expires - now <= soon then
                show, start, length = true, aura.expires - aura.duration, aura.duration
            end
            if b.needItem and not FirstInBags(b.items) then
                show = false
            end
        end
        out[i] = { show = show, start = start, length = length, eating = eat, unknown = unknown }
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

local function TooltipItem(id)
    if GameTooltip.SetItemByID then
        GameTooltip:SetItemByID(id)
    else
        GameTooltip:SetHyperlink("item:" .. id)
    end
end

local function OverrideLines(overrides)
    for _, o in ipairs(overrides or {}) do
        GameTooltip:AddLine("Replaces your " .. o.name, BAD[1], BAD[2], BAD[3], true)
    end
end

local function MenuLine()
    GameTooltip:AddLine("Right-click for the menu", DIM[1], DIM[2], DIM[3])
end

-- The item a click uses and "Click to use"; or why there's nothing to use: none in the bags, or eating already.
local function ShowTooltip(self)
    local b = self.buff
    if not b then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local id = self.itemID or b.items[1]
    if id then TooltipItem(id) end
    if R.testing then
        GameTooltip:AddLine("Test: clicking uses nothing", DIM[1], DIM[2], DIM[3])
    elseif self.eating then
        GameTooltip:AddLine("Eating: Well Fed comes after 10 seconds", GOOD[1], GOOD[2], GOOD[3], true)
    elseif not self.itemID then
        if #b.items > 1 then
            GameTooltip:AddLine("None of these in your bags:", BAD[1], BAD[2], BAD[3])
            for _, other in ipairs(b.items) do
                GameTooltip:AddLine("   " .. ItemName(other), DIM[1], DIM[2], DIM[3])
            end
        else
            GameTooltip:AddLine("None in your bags", BAD[1], BAD[2], BAD[3])
        end
    else
        -- the number on the icon is all of them: say how many of each
        local have = {}
        for _, other in ipairs(b.items) do
            if Count(other) > 0 then have[#have + 1] = "   " .. Count(other) .. " " .. ItemName(other) end
        end
        if #have > 1 then
            GameTooltip:AddLine("In your bags:", DIM[1], DIM[2], DIM[3])
            for _, line in ipairs(have) do GameTooltip:AddLine(line, DIM[1], DIM[2], DIM[3]) end
        end
        OverrideLines(self.overrides)
        GameTooltip:AddLine("Click to use", 0, 1, 0)
    end
    MenuLine()
    GameTooltip:Show()
    R.ShowAlternatives(self)
end

-- ------------------------------------------------------------------ "this will replace a buff": the question

-- A window asking first. Its Continue is a secure button set to the item, so continuing uses it.
local confirm
function R.Confirm(id, slot, overrides)
    if InCombat() or not id then return end
    local K = ns.Skin
    if not confirm then
        confirm = K.Panel("WowConsumesConfirm", 400, 180)
        confirm:SetPoint("CENTER", 0, 140)
        confirm:SetFrameStrata("DIALOG")
        confirm:SetScript("OnDragStop", confirm.StopMovingOrSizing)
        confirm.title:SetText("Replace a buff?")
        confirm.text = confirm:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        confirm.text:SetPoint("TOPLEFT", 24, -52)
        confirm.text:SetPoint("RIGHT", -24, 0)
        confirm.text:SetJustifyH("LEFT")
        K.Color(confirm.text, K.TEXT)
        confirm.use = K.Button(confirm, "Continue", 120, false, nil, "SecureActionButtonTemplate",
            "WowConsumesConfirmUse")
        confirm.use:SetPoint("BOTTOMRIGHT", confirm, "BOTTOM", -4, 16)
        confirm.use:RegisterForClicks("AnyUp", "AnyDown")
        confirm.use:SetAttribute("type", "item")
        confirm.use:SetAttribute("unit", "player")
        -- the item is used on the press or the release, as the game is set; close on the release
        confirm.use:HookScript("OnClick", function(_, _, down)
            if not down then confirm:Hide() end
        end)
        confirm.cancel = K.Button(confirm, "Cancel", 120, true)
        confirm.cancel:SetPoint("BOTTOMLEFT", confirm, "BOTTOM", 4, 16)
        confirm.cancel:SetScript("OnClick", function() confirm:Hide() end)
        R.confirm = confirm
    end
    local names, whys, seen = {}, {}, {}
    for _, o in ipairs(overrides) do
        names[#names + 1] = o.name
        if not seen[o.why] then
            seen[o.why] = true
            whys[#whys + 1] = o.why:sub(1, 1):upper() .. o.why:sub(2) .. "."
        end
    end
    local last = table.remove(names)
    local list = #names > 0 and (table.concat(names, ", ") .. " and " .. last) or last
    confirm.text:SetText("Using " .. ItemName(id) .. " will replace your " .. list .. ".\n\n"
        .. table.concat(whys, " "))
    confirm.use:SetAttribute("item", "item:" .. id)
    confirm.use:SetAttribute("target-slot", slot)
    confirm.itemID = id
    confirm:Show()
end

-- ------------------------------------------------------------------ the row of alternatives

local ALT_SIZE, ALT_GAP, ALT_PAD = 36, 4, 5
local TYPE_ROOM = 16 -- what the types above the icons take
local flyout

-- A right-click on an icon opens the menu and never uses the item: an empty "type" for that button does nothing, with
-- or without Shift, Ctrl or Alt.
local function RightClick(b)
    b:SetAttribute("*type2", "")
    b:HookScript("OnClick", function(_, mouse, down)
        if mouse == "RightButton" and not down then ns.Menu.Open() end
    end)
end

local function AltTooltip(self)
    if not self.itemID then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    TooltipItem(self.itemID)
    OverrideLines(self.overrides)
    GameTooltip:AddLine("Click to use", 0, 1, 0)
    GameTooltip:Show()
end

local function AltButton(n)
    local a = CreateFrame("Button", "WowConsumesAlternative" .. n, flyout, "SecureActionButtonTemplate")
    a:SetSize(ALT_SIZE, ALT_SIZE)
    a:RegisterForClicks("AnyUp", "AnyDown")
    a:SetAttribute("type", "item")
    a:SetAttribute("unit", "player")
    a.icon = a:CreateTexture(nil, "ARTWORK")
    a.icon:SetAllPoints()
    local edge = ZOOM / 4
    a.icon:SetTexCoord(edge, 1 - edge, edge, 1 - edge)
    a.count = a:CreateFontString(nil, "OVERLAY")
    a.count:SetFont(FONT, FONT_SIZE, "OUTLINE")
    a.count:SetPoint("BOTTOMRIGHT", -2, 2)
    a.gcd = CreateFrame("Cooldown", nil, a, "CooldownFrameTemplate")
    a.gcd:SetAllPoints()
    a.gcd:Hide()
    a:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    a:SetScript("OnEnter", AltTooltip)
    a:SetScript("OnLeave", function() GameTooltip:Hide() end)
    RightClick(a)
    a:HookScript("OnClick", function(self, mouse, down)
        if mouse == "RightButton" then return end
        if self.overrides and #self.overrides > 0 then
            R.Confirm(self.itemID, self.slot, self.overrides)
        end
        if not down then R.HideAlternatives() end
    end)
    flyout.buttons[n] = a
    return a
end

local function MakeFlyout()
    flyout = CreateFrame("Frame", "WowConsumesAlternatives", holder)
    flyout:SetFrameLevel(holder:GetFrameLevel() + 20)
    flyout:EnableMouse(true) -- the gaps between its buttons count as over it, so it stays open
    ns.Skin.Round(flyout, 8, ns.Skin.PANEL, 0.92, ns.Skin.LINE)
    flyout.buttons = {}
    flyout:Hide()
    -- It closes a moment after the mouse leaves both it and its icon.
    flyout:SetScript("OnUpdate", function(self, dt)
        if not self:IsShown() then return end
        local over = (self.IsMouseOver and self:IsMouseOver())
            or (self.owner and self.owner.IsMouseOver and self.owner:IsMouseOver())
        if over then
            self.away = 0
        else
            self.away = (self.away or 0) + (dt or 0)
            if self.away > 0.3 then R.HideAlternatives() end
        end
    end)
    R.flyout = flyout
end

function R.HideAlternatives()
    if flyout and not InCombat() then
        flyout:Hide()
        flyout.owner = nil
    end
end

-- Under the mouse, above an icon: the other items in the bags that would do (or replace) its buff, to click instead.
function R.ShowAlternatives(icon)
    if InCombat() or R.testing or R.unlocked or not (icon and icon.buff) then return end
    local alts = R.Alternatives(icon.buff, icon.itemID)
    if #alts == 0 then
        R.HideAlternatives()
        return
    end
    if not flyout then MakeFlyout() end
    for k, id in ipairs(alts) do
        local a = flyout.buttons[k] or AltButton(k)
        local i = ns.Stack.Item(id)
        a.itemID, a.slot = id, icon.buff.slot
        a.icon:SetTexture("Interface\\Icons\\" .. (i and i.icon or "inv_misc_questionmark"))
        a.count:SetText(Count(id) > 1 and Count(id) or "")
        a.overrides = R.Overrides(id, {})
        a:SetAttribute("type", #a.overrides == 0 and "item" or nil) -- asks first, from the question's own button
        a:SetAttribute("item", "item:" .. id)
        a:SetAttribute("target-slot", icon.buff.slot)
        local cs, cl = R.Cooldown(id)
        if cs then
            a.gcd:SetCooldown(cs, cl)
            a.gcd:Show()
        else
            a.gcd:Hide()
        end
        a:ClearAllPoints()
        a:SetPoint("LEFT", flyout, "LEFT", ALT_PAD + (k - 1) * (ALT_SIZE + ALT_GAP), 0)
        a:Show()
    end
    for k = #alts + 1, #flyout.buttons do
        flyout.buttons[k].itemID = nil
        flyout.buttons[k]:Hide()
    end
    flyout:SetSize(#alts * ALT_SIZE + (#alts - 1) * ALT_GAP + ALT_PAD * 2, ALT_SIZE + ALT_PAD * 2)
    flyout:ClearAllPoints()
    flyout:SetPoint("BOTTOM", icon, "TOP", 0, ns.db.iconTypes and 6 + TYPE_ROOM or 6)
    flyout.owner, flyout.away = icon, 0
    flyout:Show()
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

    -- The global cooldown's swipe, like an action bar's: it can't be used until it's done.
    f.gcd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
    f.gcd:SetAllPoints()
    f.gcd:SetDrawEdge(true)
    if f.gcd.SetHideCountdownNumbers then
        f.gcd:SetHideCountdownNumbers(true)
    end
    f.gcd:Hide()

    f.label = border:CreateFontString(nil, "OVERLAY")
    f.label:SetFont(FONT, FONT_SIZE, "OUTLINE")
    f.label:SetTextColor(1, 1, 1, 1)
    f.label:SetShadowColor(0, 0, 0, 1)
    f.label:SetShadowOffset(0, 0)
    f.label:SetJustifyH("CENTER")
    f.label:SetPoint("TOP", f, "BOTTOM", 0, -4)

    -- What it is, above it, when that's ticked in the menu; and how many are in the bags, in its corner
    local function Text()
        local t = border:CreateFontString(nil, "OVERLAY")
        t:SetFont(FONT, FONT_SIZE, "OUTLINE")
        t:SetTextColor(1, 1, 1, 1)
        return t
    end
    f.type = Text()
    f.type:SetPoint("BOTTOM", f, "TOP", 0, 4)
    f.count = Text()
    f.count:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 3)

    f:SetScript("OnEnter", ShowTooltip)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Using it would replace a buff you have: its "type" is off (see R.Update), so the click asks instead.
    RightClick(f)
    f:HookScript("OnClick", function(self, mouse)
        if mouse ~= "RightButton" and self.itemID and self.overrides and #self.overrides > 0 and not R.testing then
            R.Confirm(self.itemID, self.buff.slot, self.overrides)
        end
    end)
    return f
end

local function Configure(f, b)
    f.buff = b
    f.icon:SetTexture("Interface\\Icons\\" .. b.icon)
    f.label:SetText(b.label)
    f.type:SetText(ns.Stack.Type(b.items[1]))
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
        ns.Say("the icons can't be moved in combat.")
        return
    end
    R.unlocked = not locked
    if not locked then
        ns.Say("icons unlocked: drag them where you like, then click the lock.")
    end
    R.Update()
end

-- The test: an icon for every card, as if all of it were missing before a pull, wherever you are. Clicking the icons
-- uses nothing. /wc icons test starts it; its button, the command again or combat ends it.
function R.Test(on)
    if on and InCombat() then
        ns.Say("the icons can't be tested in combat.")
        return
    end
    if on and #R.BUFFS == 0 then
        ns.Say("add some consumes to your cards first.")
        return
    end
    R.testing = on or nil
    R.Update()
    return R.testing
end

-- How far apart the icons are, in pixels: the slider in the right-click menu
function R.Gap()
    return ns.db.iconGap or GAP
end

function R.SetGap(gap)
    gap = math.max(0, math.min(R.MOST_GAP, gap))
    if gap == R.Gap() then return end
    ns.db.iconGap = gap
    R.Update()
end

-- How many minutes a buff has left when its icon shows again: the box in the right-click menu. 0: only once it's gone.
function R.Early()
    return ns.db.showAt or EARLY
end

function R.SetEarly(minutes)
    minutes = math.max(0, math.min(R.MOST_EARLY, math.floor(minutes)))
    if minutes == R.Early() then return end
    ns.db.showAt = minutes
    R.Update()
end

-- What each one is, above its icon
function R.ShowTypes(on)
    ns.db.iconTypes = on or nil
    R.Update()
end

local function LockTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(R.unlocked and "Lock the icons" or "Unlock to move the icons")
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
    mover:SetScript("OnMouseUp", function(_, mouse)
        if mouse == "RightButton" then ns.Menu.Open() end
    end)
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
    lock:SetSize(30, 30)
    lock:SetPoint("BOTTOMRIGHT", holder, "TOPRIGHT", 4, 2)
    lock:SetFrameLevel(holder:GetFrameLevel() + 12)
    lock:SetScript("OnClick", function() R.SetLocked(not not R.unlocked) end)
    lock:SetScript("OnEnter", LockTooltip)
    lock:SetScript("OnLeave", function() GameTooltip:Hide() end)
    lock:Hide()
    R.lock = lock

    -- A cog on the lock's left opens Options. It's as big as the lock looks: the game's picture is a button 19 of its
    -- 32 pixels wide with nothing round it, so 18 of the lock's 30, starting 5.6 in from its left.
    local K = ns.Skin
    local cog = CreateFrame("Button", "WowConsumesReminderCog", holder)
    cog:SetSize(18, 18)
    cog:SetPoint("RIGHT", lock, "LEFT", 2, 0)
    cog:SetFrameLevel(holder:GetFrameLevel() + 12)
    K.Round(cog, 4, K.PANEL, 0.9, K.EDGE)
    K.Hover(cog, 4)
    cog.icon = cog:CreateTexture(nil, "ARTWORK")
    cog.icon:SetSize(13, 13)
    cog.icon:SetPoint("CENTER")
    cog.icon:SetTexture(K.MEDIA .. "cog.tga")
    cog.icon:SetVertexColor(K.BAR[1], K.BAR[2], K.BAR[3], 1)
    cog:SetScript("OnClick", function()
        GameTooltip:Hide()
        ns.Options.Show()
    end)
    cog:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Open Options")
        GameTooltip:Show()
    end)
    cog:SetScript("OnLeave", function() GameTooltip:Hide() end)
    cog:Hide()
    R.cog = cog

    -- Under the row while testing
    local done = ns.Skin.Button(holder, "End test", 90)
    done:SetPoint("TOP", holder, "BOTTOM", 0, -24)
    done:SetScript("OnClick", function()
        R.Test(false)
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
    R.lock:ClearAllPoints()
    R.lock:SetPoint("BOTTOMRIGHT", R.holder, "TOPRIGHT", 4, ns.db.iconTypes and 2 + TYPE_ROOM or 2)
    R.lock:SetShown(unlocked or R.shown > 0)
    R.cog:SetShown(unlocked or R.shown > 0)
    R.mover:SetShown(unlocked)
    R.done:SetShown(R.testing and not unlocked)
end

function R.HideAll()
    if InCombat() then return end -- too late: PLAYER_REGEN_DISABLED hid them before lockdown
    for _, f in ipairs(R.icons) do
        f:Hide()
    end
    R.HideAlternatives()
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
            local id = not R.testing and not w.eating and not w.unknown and FirstInBags(f.buff.items) or nil
            f.itemID, f.eating = id, w.eating
            f.overrides = id and R.Overrides(id, Own(f.buff)) or {}
            f:SetAttribute("item", id and ("item:" .. id) or nil)
            -- When it would replace a buff, a click asks first (the question's own button uses it).
            f:SetAttribute("type", #f.overrides == 0 and "item" or nil)
            f.label:SetText(w.eating and EatingText(w.eating) or f.buff.label)
            f.type:SetShown(ns.db.iconTypes == true)
            local have = R.InBags(f.buff)
            f.count:SetText(have)
            f.icon:SetAlpha(have > 0 and 1 or NONE_ALPHA)
            local color = have > 0 and WHITE or BAD
            f.count:SetTextColor(color[1], color[2], color[3], 1)
            local cs, cl
            if id then cs, cl = R.Cooldown(id) end
            if cs then
                f.gcd:SetCooldown(cs, cl)
                f.gcd:Show()
            else
                f.gcd:Hide()
            end
            if w.start and w.length and w.length > 0 and not R.testing then
                f.cooldown:SetCooldown(w.start, w.length)
                f.cooldown:Show()
            else
                f.cooldown:Hide()
            end
            f:Show()
        else
            f.itemID, f.eating, f.overrides = nil, nil, nil
            f:Hide()
        end
    end
    if flyout and flyout.owner and not flyout.owner:IsShown() then R.HideAlternatives() end
    local gap, screen = R.Gap(), UIParent:GetWidth() or 0
    if #row > 1 and screen > 600 then -- a long row stays on the screen: as far apart as there's room for
        gap = math.max(0, math.min(gap, math.floor((screen - 20 - #row * SIZE) / (#row - 1))))
    end
    local width = #row * SIZE + math.max(0, #row - 1) * gap
    holder:SetWidth(math.max(SIZE, width))
    for n, f in ipairs(row) do
        f:ClearAllPoints()
        f:SetPoint("CENTER", holder, "CENTER", -width / 2 + SIZE / 2 + (n - 1) * (SIZE + gap), 0)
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
        if flyout then flyout:Hide() end
        if confirm then confirm:Hide() end
        ns.Menu.Close()
        R.shown = 0
        if R.lock then
            R.lock:Hide()
            R.cog:Hide()
            R.mover:Hide()
            R.done:Hide()
        end
        R.testing = nil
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
    if ateAt then -- count down to Well Fed to the second
        for _, f in ipairs(R.icons) do
            if f.eating and f:IsShown() then f.label:SetText(EatingText(f.eating)) end
        end
    end
    if pending or elapsed >= 1 then
        pending, elapsed = false, 0
        C.Safe("reminder", R.Update)
    end
end)

function R.Start()
    R.Make()
    for _, e in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
        "ZONE_CHANGED_NEW_AREA", "UNIT_AURA", "UNIT_INVENTORY_CHANGED", "BAG_UPDATE_DELAYED",
        "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "SPELL_UPDATE_COOLDOWN", "BAG_UPDATE_COOLDOWN",
        "ACTIONBAR_UPDATE_COOLDOWN" }) do
        pcall(events.RegisterEvent, events, e)
    end
    if not ns.db.picks then
        ns.db.picks = ns.Stack.Default()
    end
    C.Safe("reminder", R.Rebuild)
end

-- /wc icons [on|off|test|unlock|lock]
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
        ns.Say("icons on. Pick what they check in /wc options.")
    else
        ns.db.reminderOff = true
        ns.Say("icons off. /wc icons to turn them back on.")
    end
    if InCombat() then
        ns.Say("they will change when combat ends.")
    end
    C.Safe("reminder", R.Update)
end
