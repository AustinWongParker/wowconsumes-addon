-- WoW Consumes: the menu a right-click on the consume icons opens (Open Options, Move Consumes, Change bosses, Clear), and
-- the Change bosses window: one click puts a boss's consumes on the icons. In a raid it opens on that raid's bosses;
-- anywhere else it asks which raid first.

local _, ns = ...
local C, K, O = ns.C, ns.Skin, ns.Options
local M = {}
ns.Menu = M

-- ------------------------------------------------------------------ the menu

local ROW, PAD, WIDE = 24, 4, 150
local menu

local function Moving()
    return ns.Reminder.unlocked
end

M.ITEMS = {
    { "Open Options", function() O.Show() end },
    { "Move Consumes", function()
        if Moving() then
            ns.Reminder.SetLocked(true)
        else
            ns.Reminder.Test(false)
            ns.Reminder.SetLocked(false)
        end
    end },
    { "Change bosses", function() M.ShowBosses() end },
    { "Clear", function() M.Clear() end },
}

-- A see-through button over the whole screen, to catch a click outside the list; Escape closes it too.
local function MakeMenu()
    menu = CreateFrame("Button", "WowConsumesMenu", UIParent)
    menu:SetAllPoints(UIParent)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:RegisterForClicks("AnyUp")
    menu:SetScript("OnClick", function(self) self:Hide() end)
    menu:Hide()
    local list = CreateFrame("Frame", nil, menu)
    list:SetSize(WIDE, #M.ITEMS * ROW + PAD * 2)
    list:SetClampedToScreen(true)
    list:EnableMouse(true)
    K.Round(list, 8, K.PANEL, 1, K.BAR)
    menu.list, menu.rows = list, {}
    for n, item in ipairs(M.ITEMS) do
        local r = CreateFrame("Button", nil, list)
        r:SetSize(WIDE - PAD * 2, ROW)
        r:SetPoint("TOPLEFT", PAD, -PAD - (n - 1) * ROW)
        K.Hover(r, 4)
        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.text:SetPoint("LEFT", 8, 0)
        r.text:SetText(item[1])
        K.Color(r.text, K.TEXT)
        r:SetScript("OnClick", function()
            menu:Hide()
            item[2]()
        end)
        menu.rows[n] = r
    end
    tinsert(UISpecialFrames, "WowConsumesMenu")
    M.menu = menu
end

-- Opens it at the mouse
function M.Open()
    if not menu then MakeMenu() end
    GameTooltip:Hide()
    ns.Reminder.HideAlternatives()
    menu.rows[2].text:SetText(Moving() and "Lock Consumes" or "Move Consumes")
    menu.list:ClearAllPoints()
    local x, y
    if GetCursorPosition then x, y = GetCursorPosition() end
    if x and y then
        local scale = UIParent:GetEffectiveScale()
        menu.list:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    else
        menu.list:SetPoint("CENTER")
    end
    menu:Show()
end

function M.Close()
    if menu then menu:Hide() end
end

-- Empties the cards, so the icons go too (/wc clear). With no icon left to right-click, chat says how to get going again.
function M.Clear()
    O.Clear()
    ns.Say("cards emptied. Undo in Options brings them back, or /wc bosses picks a boss.")
end

-- ------------------------------------------------------------------ which raid

-- The raids in the boss lists, in their order: { { name =, entries = }, ... }
function M.Raids()
    local out = {}
    for _, entry in ipairs(ns.Bosses) do
        local raid = out[#out]
        if not raid or raid.name ~= entry[1] then
            raid = { name = entry[1], entries = {} }
            out[#out + 1] = raid
        end
        table.insert(raid.entries, entry)
    end
    return out
end

local function Letters(name)
    return type(name) == "string" and name:lower():gsub("[^%w]", "") or ""
end

-- The raid you're in, or nil. The zone's name may say more than the list's: Onyxia's Lair, The Barrow Deeps.
function M.Here()
    local instance, kind
    if GetInstanceInfo then instance, kind = GetInstanceInfo() end
    if kind ~= "raid" then return nil end
    local names = { Letters(instance), Letters(GetRealZoneText and GetRealZoneText()) }
    for _, raid in ipairs(M.Raids()) do
        for _, name in ipairs(names) do
            if name:find(Letters(raid.name), 1, true) then return raid end
        end
    end
end

-- ------------------------------------------------------------------ the Change bosses window

local WIDTH, TOP, BOTTOM, LEAST = 460, 78, 56, 185
local win

local function MakeWindow()
    win = K.Panel("WowConsumesBosses", WIDTH, 240)
    M.window = win
    win:SetPoint("TOP", UIParent, "CENTER", 0, 230) -- by its top, so it stays put as its height changes
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win.title:SetText("Change bosses")
    win.head = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    win.head:SetPoint("TOPLEFT", 24, -50)
    win.head:SetPoint("RIGHT", -24, 0)
    win.head:SetJustifyH("LEFT")
    win.head:SetWordWrap(false)
    K.Color(win.head, K.BAR)
    win.body = CreateFrame("Frame", nil, win)
    win.body:SetPoint("TOPLEFT", 24, -TOP)
    win.body:SetSize(WIDTH - 48, 10)
    win.rows = {}
    win.raids = K.Button(win, "Other raids", 110, true)
    win.raids:SetPoint("BOTTOMLEFT", 18, 16)
    win.raids:SetScript("OnClick", function() M.ShowRaids() end)
    win.spec = K.Button(win, "", 170, true)
    win.spec:SetPoint("BOTTOMRIGHT", -18, 16)
    win.spec:SetScript("OnClick", function() M.ShowSpecs() end)
end

-- Fills the window. list: { { text =, icon =, on =, off =, entry =, click = }, ... }
local function Fill(page, head, list)
    win.page = page
    win.head:SetText(head)
    GameTooltip:Hide() -- the row it was for may be another one now
    local shown = {}
    for n, item in ipairs(list) do
        local r = win.rows[n]
        if not r then
            r = O.MakeRow(win.body, "", "")
            win.rows[n] = r
        end
        r.text:SetText(item.text)
        r.icon:SetTexture(item.icon)
        r.entry, r.spec = item.entry, M.spec
        O.Mark(r, item.on == true)
        r:SetAlpha(item.off and K.OFF or 1)
        r:SetScript("OnClick", item.click)
        r:SetScript("OnEnter", item.entry and O.BossTooltip or nil)
        r:Show()
        shown[n] = r
    end
    for n = #list + 1, #win.rows do win.rows[n]:Hide() end
    local height = O.Grid(shown, 0, WIDTH - 48, LEAST)
    win.body:SetHeight(height)
    win:SetHeight(TOP + height + BOTTOM)
    win.raids:SetShown(page == "bosses" and #M.Raids() > 1)
    win.spec:SetShown(page ~= "specs")
    win.spec:SetText("Spec: " .. (M.spec or "?"))
end

local function Portrait(entry)
    return K.MEDIA .. "boss-" .. entry[4] .. ".tga"
end

-- After a spec or a raid is picked: on to what's still to pick
local function Next()
    if not M.spec then
        M.ShowSpecs()
    elseif M.raid then
        M.ShowRaid(M.raid)
    else
        M.ShowRaids()
    end
end

-- When the talents don't say which spec, or the player wants another one's lists
function M.ShowSpecs()
    local token, list = C.Class(), {}
    for _, spec in ipairs(O.Specs(token)) do
        list[#list + 1] = { text = spec, icon = "Interface\\Icons\\" .. ns.Bosses.specs[token][spec],
            on = spec == M.spec, click = function()
                M.spec = spec
                Next()
            end }
    end
    Fill("specs", "Which spec?", list)
end

function M.ShowRaids()
    M.raid = nil
    local list = {}
    for _, raid in ipairs(M.Raids()) do
        list[#list + 1] = { text = raid.name, icon = Portrait(raid.entries[#raid.entries]),
            click = function() M.ShowRaid(raid) end }
    end
    Fill("raids", "Which raid?", list)
end

-- Puts these bosses' consumes on the icons (and the cards), in place of what was there. Undo in Options goes back.
local function Pick(entries, name)
    if not O.Only(entries, M.spec) then return end
    win:Hide()
    ns.Say("your consumes are now for " .. name .. ". Undo in Options brings back what you had.")
end

function M.ShowRaid(raid)
    M.raid = raid
    local token, on, list = C.Class(), O.OnCards(M.spec), {}
    local with, all = 0, true
    for _, entry in ipairs(raid.entries) do
        local has = ns.BossPlan(entry, M.spec, token) ~= nil
        if has then
            with, all = with + 1, all and on[entry[2]] == true
        end
        list[#list + 1] = { text = entry[2], icon = Portrait(entry), entry = entry, on = on[entry[2]], off = not has,
            click = function() Pick({ entry }, entry[2]) end }
    end
    if with > 1 then
        list[#list + 1] = { text = "All bosses", icon = K.TICK, on = all,
            click = function() Pick(raid.entries, "all of " .. raid.name) end }
    end
    Fill("bosses", raid.name, list)
end

function M.ShowBosses()
    if not win then MakeWindow() end
    M.spec, M.raid = O.OwnSpec(), M.Here()
    Next()
    win:Show()
end

function M.ToggleBosses()
    if win and win:IsShown() then win:Hide() else M.ShowBosses() end
end

-- Back where it opens to begin with (/wc reset)
function M.Reset()
    if not win then return end
    win:ClearAllPoints()
    win:SetPoint("TOP", UIParent, "CENTER", 0, 230) -- by its top, so it stays put as its height changes
end
