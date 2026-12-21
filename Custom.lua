-- WoW Consumes: the player's own named lists ("My Consumes - Custom" in the options). They're in this character's saved
-- data, which the game writes when you log out or reload.

local _, ns = ...
local C, Parse, UI, K = ns.C, ns.Parse, ns.UI, ns.Skin
local U = {}
ns.Custom = U

U.KIND = "Custom" -- in place of a spec in ns.db.boss, while one of these lists is on the cards
local LONGEST = 40

-- Each is { name = "Raid night", list = an import string }, in the order they were saved.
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

-- Saves what's on the cards under a name, over the list that has it already.
function U.Save(name)
    name = Clean(name)
    local p = ns.plan
    local list = Parse.build({ boss = ns.MINE, class = p.class, spec = p.spec, top = p.top, bring = p.bring,
        optional = p.optional })
    local _, l = U.Find(name)
    if not l then
        l = {}
        table.insert(U.All(), l)
    end
    l.name, l.list = name, list
    ns.db.boss, ns.db.from = { name, U.KIND }, name
    UI.Refresh()
    ns.Options.Changed()
end

-- Puts a saved list on the cards.
function U.Load(l)
    local plan = U.Plan(l)
    if not plan then return end
    ns.Use(plan, { l.name, U.KIND })
    ns.db.from = l.name
end

function U.Rename(l, name)
    if U.On() == l.name then ns.db.boss[1] = Clean(name) end
    if ns.db.from == l.name then ns.db.from = Clean(name) end
    l.name = Clean(name)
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

-- title: what it's for. name: what's in it to begin with. taken(name): why it can't be that, or nil. done(name).
local function Ask(title, name, taken, done)
    local box = U.box
    if not box then
        box = UI.Panel("WowConsumesName", 380, 172)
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
        box.error:SetPoint("TOPLEFT", 24, -90)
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
        box.edit:SetScript("OnTextChanged", function(_, byUser)
            if byUser then
                box.error:SetText("")
                box.ok:SetText("Save")
                box.warned = nil
            end
        end)
    end
    box.title:SetText(title)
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
        done(text)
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
    Ask("Name this list", name:sub(1, LONGEST), function(text)
        if U.Find(text) then return "You already have a list with this name. Replace it?", true end
    end, function(text)
        U.Save(text)
        ns.Options.Show()
        ns.Options.ShowSection(ns.Options.CUSTOM)
    end)
end

function U.AskRename(l)
    Ask("Rename this list", l.name, function(text)
        local _, other = U.Find(text)
        if other and other ~= l then return "You already have a list with this name." end
    end, function(text) U.Rename(l, text) end)
end
