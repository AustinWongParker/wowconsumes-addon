-- WoW Consumes: the player's own named lists ("My Consumes - Custom" in the options). They're in this character's saved
-- data, which the game writes when you log out or reload.

local _, ns = ...
local C, Parse, UI, K = ns.C, ns.Parse, ns.UI, ns.Skin
local U = {}
ns.Custom = U

U.KIND = "Custom" -- in place of a spec in ns.db.boss, while one of these lists is on the cards
local LONGEST = 40

-- Each is { name = "Raid night", list = an import string, icon = a consume's icon or nil for its first consume's,
-- base = if it came from bosses, what they take before the raid's length and wipes (Raid.lua) },
-- in the order they were saved.
function U.All()
    ns.db.custom = ns.db.custom or {}
    return ns.db.custom
end

local function Clean(name)
    return ((name or ""):gsub("|", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

function U.Find(name)
    name = Clean(name):lower()
    for n, l in ipairs(U.All()) do
        if l.name:lower() == name then return n, l end
    end
end

-- The name of the list on the cards, or nil if it isn't one of these
function U.On()
    local on = ns.db.boss
    return on and on[2] == U.KIND and on[1] or nil
end

function U.Plan(l)
    return Parse.parse(l.list)
end

-- The icon a list shows: the one picked for it, or else its first consume's
function U.Icon(l)
    if l.icon then return l.icon end
    local plan = U.Plan(l)
    local first = plan and ns.Stack.Item((ns.Stack.FromPlan(plan))[1] or 0)
    return first and first.icon or "inv_misc_questionmark"
end

-- Every consume's icon, once each: the categories' in their order, then the boss lists' others
local icons
function U.Icons()
    if icons then return icons end
    icons = {}
    local seen = {}
    local function add(id)
        local i = ns.Stack.Item(id)
        if i and i.icon and not seen[i.icon] then
            seen[i.icon] = true
            icons[#icons + 1] = i.icon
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
    return icons
end

-- Saves what's on the cards under a name, over the list that has it already. icon: nil for its first consume's.
function U.Save(name, icon)
    name = Clean(name)
    local p = ns.plan
    local list = Parse.build({ boss = ns.MINE, class = p.class, spec = p.spec, top = p.top, bring = p.bring,
        optional = p.optional })
    local _, l = U.Find(name)
    if not l then
        l = {}
        table.insert(U.All(), l)
    end
    l.name, l.list, l.icon, l.base = name, list, icon, ns.db.base
    ns.db.boss, ns.db.from = { name, U.KIND }, name
    UI.Refresh()
    ns.Options.Changed()
end

-- Puts a saved list on the cards.
function U.Load(l)
    local plan = U.Plan(l)
    if not plan then return end
    ns.Use(plan, { l.name, U.KIND }, l.base)
    ns.db.from = l.name
end

function U.Rename(l, name, icon)
    if U.On() == l.name then ns.db.boss[1] = Clean(name) end
    if ns.db.from == l.name then ns.db.from = Clean(name) end
    l.name = Clean(name)
    l.icon = icon
    UI.Refresh()
    ns.Options.Changed()
end

function U.Delete(l)
    local n = U.Find(l.name)
    if not n then return end
    if U.On() == l.name then ns.db.boss = nil end
    if ns.db.from == l.name then ns.db.from = nil end
    table.remove(U.All(), n)
    UI.Refresh()
    ns.Options.Changed()
end

-- ------------------------------------------------------------------ the box that asks for a name

-- The icons to pick from, in a scrolling grid under the name. The first is the list's first consume's, and keeps
-- following it as the list changes.
local CELL, CELL_GAP, ACROSS, ROWS_SHOWN = 30, 4, 10, 4

local function ShowPicked(box)
    for _, b in ipairs(box.cells) do
        b.ring:SetShown(b.choice == box.icon)
    end
    local auto = box.list and U.Icon({ list = box.list.list }) or "inv_misc_questionmark"
    box.cells[1].icon:SetTexture("Interface\\Icons\\" .. auto)
    box.preview:SetTexture("Interface\\Icons\\" .. (box.icon or auto))
end

local function MakeIcons(box)
    local label = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT", 24, -112)
    label:SetText("Icon")
    K.Color(label, K.DIM)
    box.preview = K.Icon(box, 20)
    box.preview:SetPoint("LEFT", label, "RIGHT", 8, 0)
    local scroll, child = K.Scroll(box, "WowConsumesNameIcons")
    scroll:SetPoint("TOPLEFT", 24, -132)
    scroll:SetSize(ACROSS * (CELL + CELL_GAP) - CELL_GAP, ROWS_SHOWN * (CELL + CELL_GAP) - CELL_GAP)
    box.iconScroll = scroll
    box.cells = {}
    local choices = { false }
    for _, icon in ipairs(U.Icons()) do choices[#choices + 1] = icon end
    for n, choice in ipairs(choices) do
        local b = CreateFrame("Button", nil, child)
        b:SetSize(CELL, CELL)
        local col, row = (n - 1) % ACROSS, math.floor((n - 1) / ACROSS)
        b:SetPoint("TOPLEFT", col * (CELL + CELL_GAP), -row * (CELL + CELL_GAP))
        b.choice = choice or nil
        b.icon = K.Icon(b, CELL - 4)
        b.icon:SetPoint("CENTER")
        b.icon:SetTexture("Interface\\Icons\\" .. (choice or "inv_misc_questionmark"))
        b.ring = b:CreateTexture(nil, "OVERLAY")
        b.ring:SetAllPoints()
        b.ring:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        b.ring:SetBlendMode("ADD")
        b.ring:SetVertexColor(K.FIND[1], K.FIND[2], K.FIND[3], 1)
        b.ring:SetTexCoord(0.2, 0.8, 0.2, 0.8)
        b.ring:Hide()
        K.Hover(b, 6)
        b:SetScript("OnClick", function(self)
            box.icon = self.choice
            ShowPicked(box)
        end)
        b:SetScript("OnEnter", function(self)
            if self.choice then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Its first consume's icon")
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        box.cells[n] = b
    end
    child:SetSize(scroll:GetWidth(), math.ceil(#choices / ACROSS) * (CELL + CELL_GAP))
end

-- title: what it's for. name: what's in it to begin with. icon: the icon picked to begin with (nil: its first
-- consume's). list: the list whose first consume that is, if there's one yet. taken(name): why it can't be that, or
-- nil. done(name, icon).
local function Ask(title, name, icon, list, taken, done)
    local box = U.box
    if not box then
        box = UI.Panel("WowConsumesName", 400, 330)
        U.box = box
        box:SetPoint("CENTER", 0, 120)
        box:SetFrameStrata("FULLSCREEN_DIALOG")
        box:SetScript("OnDragStop", box.StopMovingOrSizing)
        box.edit = K.Edit(box)
        box.edit:SetPoint("TOPLEFT", 24, -52)
        box.edit:SetPoint("RIGHT", -24, 0)
        box.edit:SetAutoFocus(true)
        box.edit:SetMaxLetters(LONGEST)
        box.error = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        box.error:SetPoint("TOPLEFT", 24, -88)
        box.error:SetPoint("RIGHT", -24, 0)
        box.error:SetJustifyH("LEFT")
        K.Color(box.error, K.BAD)
        box.ok = UI.Button(box, "Save", 100)
        box.ok:SetPoint("BOTTOMRIGHT", box, "BOTTOM", -4, 16)
        local cancel = UI.Button(box, "Cancel", 100, true)
        cancel:SetPoint("BOTTOMLEFT", box, "BOTTOM", 4, 16)
        cancel:SetScript("OnClick", function() box:Hide() end)
        box.edit:SetScript("OnEscapePressed", function() box:Hide() end)
        box.edit:SetScript("OnEnterPressed", function() box.ok:Click() end)
        MakeIcons(box)
        box.edit:SetScript("OnTextChanged", function(_, byUser)
            if byUser then
                box.error:SetText("")
                box.ok:SetText("Save")
                box.warned = nil
            end
        end)
    end
    box.title:SetText(title)
    box.icon, box.list = icon, list
    ShowPicked(box)
    box.iconScroll:ScrollTo(0)
    box.error:SetText("")
    box.ok:SetText("Save")
    box.warned = nil
    box.ok:SetScript("OnClick", function()
        local text = Clean(box.edit:GetText())
        local why, replace = taken(text)
        if text == "" then why, replace = "Give it a name first.", nil end
        if why and not (replace and box.warned == text) then
            box.error:SetText(why)
            box.ok:SetText(replace and "Replace" or "Save")
            box.warned = replace and text or nil
            return
        end
        box:Hide()
        done(text, box.icon)
    end)
    box.edit:SetText(name)
    box:Show()
    box.edit:SetFocus()
    box.edit:HighlightText()
end

-- Asks for a name, saves the cards under it, and shows it among the others.
function U.AskSave()
    if not ns.plan then
        ns.Say("add some consumes to your cards first.")
        return
    end
    local name = U.On() or ns.db.from or "My list " .. (#U.All() + 1)
    if ns.db.boss and not U.On() then 
        name = ns.db.boss[1] .. ", " .. ns.db.boss[2]
        if ns.db.boss.class then name = name .. " " .. ns.C.ClassName(ns.db.boss.class) end
    end
    local _, same = U.Find(name)
    local cards = { list = Parse.build({ boss = ns.MINE, class = ns.plan.class, spec = ns.plan.spec, top = ns.plan.top,
        bring = ns.plan.bring, optional = ns.plan.optional }) }
    Ask("Name this list", name:sub(1, LONGEST), same and same.icon, cards, function(text)
        if U.Find(text) then return "You already have a list with this name. Replace it?", true end
    end, function(text, icon)
        U.Save(text, icon)
        ns.Options.Show()
        ns.Options.ShowSection(ns.Options.CUSTOM)
    end)
end

function U.AskRename(l)
    Ask("Rename this list", l.name, l.icon, l, function(text)
        local _, other = U.Find(text)
        if other and other ~= l then return "You already have a list with this name." end
    end, function(text, icon) U.Rename(l, text, icon) end)
end
