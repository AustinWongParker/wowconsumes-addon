-- WoW Consumes: the options window. Cards at the top hold the consumes you bring. Below them, pick a boss to fill the
-- cards with what the top logs bring for your class and spec, or pick consumes one by one from the categories.
-- As on the site's "Which Consumes Stack?" page, blue with a tick stacks and orange with a cross conflicts.

local _, ns = ...
local C, UI, S, D, K = ns.C, ns.UI, ns.Stack, ns.Data, ns.Skin
local O = {}
ns.Options = O

local WIDTH, HEIGHT, MIN_WIDTH, MIN_HEIGHT = 760, 690, 640, 480
local START = 5                           -- cards that are always there; + adds more
local CARD_W, CARD_H, CARD_GAP = 84, 92, 8
local TOP, SIDE, NAV, FOOT = 50, 22, 184, 52 -- above the cards, the sides, the left column, the settings below
local READY = "Interface\\RaidFrame\\ReadyCheck-Ready"
local MISSING = "Interface\\RaidFrame\\ReadyCheck-NotReady"
local GOOD, BAD = K.GOOD, K.BAD           -- the site's blue (stacks) and orange (conflicts)
O.chips = {}                              -- item ID -> every chip button for it (some items sit in two rows)

local function Picks()
    ns.db.picks = ns.db.picks or {}
    return ns.db.picks
end

local function IndexOf(id)
    for n, p in ipairs(Picks()) do
        if p == id then return n end
    end
end

-- How many cards there are, empty ones included
local function Cards()
    return math.max(START, ns.db.cards or START, #Picks())
end

-- The cards are no longer a boss's list once the player changes them
local function Touched()
    ns.db.boss, O.undo = nil, nil
end

function O.Pick(id)
    local at = IndexOf(id)
    if at then
        table.remove(Picks(), at)
    else
        table.insert(Picks(), id)
    end
    Touched()
    O.Changed()
end

-- + adds an empty card; clicking an empty one past the first five takes it away
function O.AddCard()
    ns.db.cards = Cards() + 1
    O.Draw()
end

function O.RemoveCard()
    ns.db.cards = math.max(START, Cards() - 1)
    O.Draw()
end

-- Swaps the whole list, keeping the old one for Undo. boss: {boss, spec} if it's a boss's list.
function O.Replace(picks, boss)
    -- The same list again (a double click) keeps what Undo already has.
    if (#Picks() > 0 or ns.plan) and table.concat(picks, ",") ~= table.concat(Picks(), ",") then
        O.undo = { picks = ns.db.picks, cards = ns.db.cards, boss = ns.db.boss, plan = ns.plan }
    end
    ns.db.picks, ns.db.cards, ns.db.boss = picks, nil, boss
end

function O.Undo()
    local u = O.undo
    if not u then return end
    ns.db.picks, ns.db.cards, ns.db.boss, O.undo = u.picks, u.cards, u.boss, nil
    ns.SetPlan(u.plan)
    O.Changed()
end

function O.Clear()
    O.Replace({})
    O.Changed()
end

function O.Changed()
    if O.frame then O.Draw() end
    if ns.Reminder and ns.Reminder.Rebuild then ns.Reminder.Rebuild() end
end

function O.Export()
    if #Picks() == 0 then
        ns.Say("add some consumes to your cards first.")
        return
    end
    K.ShowCopy(ns.Export(), "Press Ctrl+C, then send it to a friend")
end

local function Tint(t, c, a)
    t:SetColorTexture(c[1], c[2], c[3], a)
end

local function ItemTooltip(self, extra, color)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then
        GameTooltip:SetItemByID(self.itemID)
    else
        GameTooltip:SetHyperlink("item:" .. self.itemID)
    end
    if extra then
        GameTooltip:AddLine(extra, color[1], color[2], color[3], true)
    end
    GameTooltip:Show()
end

local function HideTooltip()
    GameTooltip:Hide()
end

local function Hover(b)
    local t = b:CreateTexture(nil, "HIGHLIGHT")
    t:SetAllPoints()
    t:SetColorTexture(1, 1, 1, 0.08)
end

-- ------------------------------------------------------------------ the cards at the top

local function MakeCard(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(CARD_W, CARD_H)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    K.Border(b, K.EDGE)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(46, 46)
    b.icon:SetPoint("TOP", 0, -8)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.name:SetPoint("TOPLEFT", 3, -57)
    b.name:SetPoint("BOTTOMRIGHT", -3, 3)
    b.name:SetJustifyH("CENTER")
    b.name:SetJustifyV("MIDDLE")
    K.Color(b.name, K.TEXT)
    b.need = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.need:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", -1, 1)
    b.mark = b:CreateTexture(nil, "OVERLAY")
    b.mark:SetSize(18, 18)
    b.mark:SetPoint("TOPRIGHT", -2, -2)
    b.number = b:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    b.number:SetPoint("CENTER")
    Hover(b)
    b:SetScript("OnClick", function(self)
        if self.itemID then
            O.Pick(self.itemID)
        elseif self.plus then
            O.AddCard()
        elseif self.extra then
            O.RemoveCard()
        end
        HideTooltip()
    end)
    b:SetScript("OnEnter", function(self)
        if self.itemID then
            ItemTooltip(self, self.why or "Click to remove", self.why and BAD or GOOD)
        elseif self.plus or self.extra then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.plus and "Add a card" or "Remove this card")
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", HideTooltip)
    return b
end

-- item ID -> how many one pull needs, while the cards are a boss's list
local function Needs()
    local out = {}
    if ns.db.boss and ns.plan then
        for _, alts in ipairs(ns.plan.bring) do
            for _, a in ipairs(alts) do out[a.id] = a.qty end
        end
    end
    return out
end

local function DrawCards(why)
    local f = O.frame
    local picks, count, needs = Picks(), Cards(), Needs()
    for n = 1, math.max(count + 1, #f.boxes) do
        local b = f.boxes[n]
        if n <= count + 1 then
            b = b or MakeCard(f.tray)
            f.boxes[n] = b
            local id = picks[n]
            b.itemID, b.why = id, id and why[n] or nil
            b.plus, b.extra = n == count + 1, not id and n > START and n <= count
            b.icon:SetShown(id ~= nil)
            b.mark:SetShown(id ~= nil)
            b.need:SetText(id and (needs[id] or 1) > 1 and ("x" .. needs[id]) or "")
            if id then
                local i = S.Item(id)
                b.icon:SetTexture("Interface\\Icons\\" .. (i and i.icon or "inv_misc_questionmark"))
                b.name:SetText(i and i.name or "Item " .. id)
                Tint(b.bg, why[n] and BAD or GOOD, 0.16)
                b:SetBorder(why[n] and BAD or GOOD, why[n] and 2 or 1)
                b.mark:SetTexture(why[n] and MISSING or READY)
                b.number:SetText("")
            else
                b.name:SetText("")
                b.bg:SetColorTexture(1, 1, 1, 0.04)
                b:SetBorder(b.plus and K.BAR or K.EDGE, 1)
                b.number:SetText(b.plus and "+" or n)
                K.Color(b.number, b.plus and K.BAR or K.EDGE)
            end
            b:Show()
        else
            b:Hide()
        end
    end
end

-- ------------------------------------------------------------------ the pages below: shared parts

-- How many columns of buttons fit, and how wide each is
local function Columns(width, least)
    local cols = math.max(1, math.floor((width + 4) / (least + 4)))
    return cols, math.floor((width - (cols - 1) * 4) / cols)
end

-- Puts a list of buttons in columns from y down; returns where the next thing goes.
local function Grid(list, y, width, least, high)
    local cols, w = Columns(width, least)
    for k, b in ipairs(list) do
        b:SetWidth(w)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", ((k - 1) % cols) * (w + 4), -y - math.floor((k - 1) / cols) * (high + 4))
    end
    return y + math.ceil(#list / cols) * (high + 4)
end

local function Heading(parent, text)
    local h = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h:SetJustifyH("LEFT")
    h:SetText(text)
    K.Color(h, K.BAR)
    return h
end

-- A flat button with its text on the left, for a consume, a boss or a spec
local function MakeRow(parent, text, icon)
    local c = CreateFrame("Button", nil, parent)
    c:SetHeight(28)
    c.bg = c:CreateTexture(nil, "BACKGROUND")
    c.bg:SetAllPoints()
    K.Border(c, K.LINE)
    c.text = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if icon then
        c.icon = c:CreateTexture(nil, "ARTWORK")
        c.icon:SetSize(22, 22)
        c.icon:SetPoint("LEFT", 3, 0)
        c.icon:SetTexture("Interface\\Icons\\" .. icon)
        c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    end
    c.text:SetPoint("LEFT", icon and 31 or 8, 0)
    c.text:SetPoint("RIGHT", -18, 0)
    c.text:SetJustifyH("LEFT")
    c.text:SetWordWrap(false)
    c.text:SetText(text)
    K.Color(c.text, K.TEXT)
    c.mark = c:CreateTexture(nil, "OVERLAY")
    c.mark:SetSize(13, 13)
    c.mark:SetPoint("RIGHT", -3, 0)
    c.mark:SetTexture(READY)
    c.mark:Hide()
    Hover(c)
    c:SetScript("OnLeave", HideTooltip)
    return c
end

-- Coloured when it's on (or conflicts), plain when not
local function Mark(c, on, bad)
    c.on = on
    if on then
        Tint(c.bg, bad and BAD or GOOD, 0.16)
        c:SetBorder(bad and BAD or GOOD)
        c.mark:SetTexture(bad and MISSING or READY)
    else
        c.bg:SetColorTexture(1, 1, 1, 0.05)
        c:SetBorder(K.LINE)
    end
    c.mark:SetShown(on)
end

-- ------------------------------------------------------------------ one category's consumes

local function MakeChip(parent, id, note)
    local i = S.Item(id)
    local c = MakeRow(parent, i.name, i.icon)
    c.itemID = id
    c:SetScript("OnClick", function(self) O.Pick(self.itemID) end)
    c:SetScript("OnEnter", function(self)
        ItemTooltip(self, note ~= "" and note or nil, GOOD)
    end)
    O.chips[id] = O.chips[id] or {}
    table.insert(O.chips[id], c)
    return c
end

local function MakeSection(parent, section)
    local page, rows = CreateFrame("Frame", nil, parent), {}
    for n, row in ipairs(section.rows) do
        rows[n] = { head = Heading(page, row[1]), chips = {} }
        for k, id in ipairs(row[3]) do
            rows[n].chips[k] = MakeChip(page, id, row[2])
        end
    end
    function page.Layout(width)
        local y = 0
        for _, row in ipairs(rows) do
            row.head:SetPoint("TOPLEFT", 0, -y)
            y = Grid(row.chips, y + 20, width, 170, 28) + 10
        end
        page:SetSize(width, y)
    end
    return page
end

-- ------------------------------------------------------------------ the bosses

-- The specs the site has lists for, for this class, in A to Z order
function O.Specs()
    local class, seen, out = C.Class(), {}, {}
    for _, entry in ipairs(ns.Bosses) do
        for spec in pairs(entry[3][class] or {}) do
            if not seen[spec] then
                seen[spec] = true
                out[#out + 1] = spec
            end
        end
    end
    table.sort(out)
    return out
end

-- The spec whose lists are shown: the one clicked, or the one the player's talents say
function O.Spec()
    return O.spec or C.Spec()
end

function O.Boss(entry)
    local spec = O.Spec()
    local plan = spec and ns.BossPlan(entry, spec)
    if plan then ns.Use(plan, { entry[2], spec }) end
end

local function BossTooltip(self)
    local spec = O.Spec()
    local plan = spec and ns.BossPlan(self.entry, spec)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.entry[2])
    if plan then
        GameTooltip:AddLine("What the top " .. plan.top .. " " .. spec .. " logs bring, " .. ns.Bosses.updated, 0.64, 0.67, 0.71)
        for _, id in ipairs((S.FromPlan(plan))) do
            GameTooltip:AddLine(S.Item(id).name, 1, 1, 1)
        end
    else
        GameTooltip:AddLine(spec and ("No " .. spec .. " list yet") or "Pick your spec first", 0.64, 0.67, 0.71)
    end
    GameTooltip:Show()
end

local function MakeBosses(parent)
    local page, raids = CreateFrame("Frame", nil, parent), {}
    page.specs, page.bosses = {}, {}
    for n, spec in ipairs(O.Specs()) do
        local b = MakeRow(page, spec)
        b.spec = spec
        b:SetScript("OnClick", function()
            O.spec = spec
            O.Draw()
        end)
        page.specs[n] = b
    end
    for _, entry in ipairs(ns.Bosses) do
        local raid = raids[#raids]
        if not raid or raid.name ~= entry[1] then
            raid = { name = entry[1], head = Heading(page, entry[1]), list = {} }
            raids[#raids + 1] = raid
        end
        local b = MakeRow(page, entry[2])
        b.entry = entry
        b:SetScript("OnClick", function() O.Boss(entry) end)
        b:SetScript("OnEnter", BossTooltip)
        table.insert(raid.list, b)
        table.insert(page.bosses, b)
    end
    function page.Layout(width)
        local y = Grid(page.specs, 0, width, math.floor(width / math.max(1, #page.specs)) - 4, 28) + 10
        for _, raid in ipairs(raids) do
            raid.head:SetPoint("TOPLEFT", 0, -y)
            y = Grid(raid.list, y + 20, width, 170, 28) + 10
        end
        page:SetSize(width, y)
    end
    function page.Draw()
        local spec, on = O.Spec(), ns.db.boss
        for _, b in ipairs(page.specs) do
            Mark(b, b.spec == spec)
        end
        for _, b in ipairs(page.bosses) do
            Mark(b, on ~= nil and on[1] == b.entry[2] and on[2] == spec)
            b:SetAlpha(spec and ns.BossPlan(b.entry, spec) and 1 or 0.4)
        end
    end
    return page
end

-- ------------------------------------------------------------------ switching pages, and fitting the window's size

-- n: 0 for the bosses, or a category's number
function O.ShowSection(n)
    local f = O.frame
    O.section = n
    f.bossTab.bg:SetShown(n == 0)
    for k, tab in ipairs(f.tabs) do
        tab.selected = k == n
        tab.bg:SetShown(k == n)
    end
    if not f.pages[n] then
        f.pages[n] = n == 0 and MakeBosses(f.scrollChild) or MakeSection(f.scrollChild, D.sections[n])
        f.pages[n]:SetPoint("TOPLEFT")
    end
    for k, page in pairs(f.pages) do
        page:SetShown(k == n)
    end
    f.scroll:SetVerticalScroll(0)
    O.Draw()
end

-- Fits everything to the window's size: how many cards go in a row, how many rows show, and the columns below.
function O.Layout()
    local f = O.frame
    if not (f and f.pages and O.section) then return end
    local width, height = f:GetWidth(), f:GetHeight()
    local inner = width - SIDE * 2
    local shown = Cards() + 1
    local per = math.max(1, math.floor((inner + CARD_GAP) / (CARD_W + CARD_GAP)))
    local rows = math.ceil(shown / per)
    if rows > 1 and (height - TOP - FOOT - 250) / (CARD_H + CARD_GAP) < rows then -- it will scroll: room for the bar
        per = math.max(1, math.floor((inner - 18 + CARD_GAP) / (CARD_W + CARD_GAP)))
        rows = math.ceil(shown / per)
    end
    local fits = math.max(1, math.min(rows, math.floor((height - TOP - FOOT - 250) / (CARD_H + CARD_GAP))))
    for n = 1, shown do
        f.boxes[n]:ClearAllPoints()
        f.boxes[n]:SetPoint("TOPLEFT", ((n - 1) % per) * (CARD_W + CARD_GAP),
            -math.floor((n - 1) / per) * (CARD_H + CARD_GAP))
    end
    local high = fits * (CARD_H + CARD_GAP)
    f.cards:SetSize(inner - (rows > fits and 18 or 0), high - CARD_GAP)
    f.tray:SetSize(inner, rows * (CARD_H + CARD_GAP) - CARD_GAP)

    local top = -(TOP + high + 34)
    f.nav:ClearAllPoints()
    f.nav:SetPoint("TOPLEFT", SIDE, top)
    f.nav:SetPoint("BOTTOMLEFT", SIDE, FOOT)
    f.scroll:ClearAllPoints()
    f.scroll:SetPoint("TOPLEFT", SIDE + NAV + 30, top)
    f.scroll:SetPoint("BOTTOMRIGHT", -SIDE - 20, FOOT)
    local page = f.pages[O.section]
    page.Layout(inner - NAV - 30 - 20)
    f.scrollChild:SetSize(page:GetWidth(), page:GetHeight())
end

-- ------------------------------------------------------------------ the window

local function MakeTab(parent, n, title, icon)
    local tab = CreateFrame("Button", nil, parent)
    tab:SetSize(NAV, 26)
    tab:SetPoint("TOPLEFT", 0, -n * 28)
    tab.bg = tab:CreateTexture(nil, "BACKGROUND")
    tab.bg:SetAllPoints()
    K.Fill(tab.bg, K.BAR, 0.25)
    tab.bg:Hide()
    Hover(tab)
    tab.icon = tab:CreateTexture(nil, "ARTWORK")
    tab.icon:SetSize(20, 20)
    tab.icon:SetPoint("LEFT", 4, 0)
    tab.icon:SetTexture("Interface\\Icons\\" .. icon)
    tab.text = tab:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tab.text:SetPoint("LEFT", tab.icon, "RIGHT", 6, 0)
    tab.text:SetPoint("RIGHT", -20, 0)
    tab.text:SetJustifyH("LEFT")
    tab.text:SetWordWrap(false)
    tab.text:SetText(title)
    K.Color(tab.text, K.TEXT)
    tab.count = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    tab.count:SetPoint("RIGHT", -4, 0)
    K.Color(tab.count, K.BAR)
    tab:SetScript("OnClick", function() O.ShowSection(n) end)
    return tab
end

function O.Window()
    if O.frame then return O.frame end
    local screen = UIParent:GetHeight()
    local f = UI.Panel("WowConsumesOptions", WIDTH,
        screen > MIN_HEIGHT and math.min(HEIGHT, math.floor(screen - 40)) or HEIGHT)
    O.frame = f
    f.title:SetText("Options")
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    f:SetPoint("CENTER")
    K.Resizable(f, "options", MIN_WIDTH, MIN_HEIGHT, O.Layout)

    f.export = UI.Button(f, "Export", 76)
    f.export:SetPoint("TOPRIGHT", -40, -7)
    f.export:SetScript("OnClick", O.Export)
    f.import = UI.Button(f, "Import", 76)
    f.import:SetPoint("RIGHT", f.export, "LEFT", -6, 0)
    f.import:SetScript("OnClick", function() UI.ImportBox() end)
    f.list = UI.Button(f, "Consumes list", 116)
    f.list:SetPoint("RIGHT", f.import, "LEFT", -6, 0)
    f.list:SetScript("OnClick", function() UI.Toggle() end)

    f.cards, f.tray = K.Scroll(f, "WowConsumesCardsScroll")
    f.cards:SetPoint("TOPLEFT", SIDE, -TOP)
    f.boxes = {}

    -- Under the cards: what conflicts, Undo and Clear
    f.clear = UI.Button(f, "Clear", 70)
    f.clear:SetPoint("TOP", f.cards, "BOTTOM", 0, -4)
    f.clear:SetPoint("RIGHT", f, "RIGHT", -SIDE, 0)
    f.clear:SetScript("OnClick", O.Clear)
    f.undo = UI.Button(f, "Undo", 70)
    f.undo:SetPoint("RIGHT", f.clear, "LEFT", -6, 0)
    f.undo:SetScript("OnClick", O.Undo)
    f.message = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.message:SetPoint("TOPLEFT", f.cards, "BOTTOMLEFT", 0, -4)
    f.message:SetPoint("RIGHT", f.undo, "LEFT", -10, 0)
    f.message:SetHeight(24)
    f.message:SetJustifyH("LEFT")

    -- Bosses and the categories down the left, the chosen page on the right
    f.nav, f.navChild = K.Scroll(f, "WowConsumesNavScroll")
    f.nav:SetWidth(NAV)
    f.navChild:SetSize(NAV, (#D.sections + 1) * 28)
    f.bossTab = MakeTab(f.navChild, 0, "Bosses", "inv_misc_head_dragon_01")
    f.tabs, f.pages = {}, {}
    for n, section in ipairs(D.sections) do
        f.tabs[n] = MakeTab(f.navChild, n, section.title, section.icon)
        f.tabs[n]:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(section.limit)
            GameTooltip:AddLine(section.rule, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        f.tabs[n]:SetScript("OnLeave", HideTooltip)
    end
    f.scroll, f.scrollChild = K.Scroll(f, "WowConsumesOptionsScroll")

    -- Reminder settings along the bottom
    local function Check(text, x, tip, get, set)
        local c = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
        c:SetSize(24, 24)
        c:SetPoint("BOTTOMLEFT", x, 14)
        c.label = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        c.label:SetPoint("LEFT", c, "RIGHT", 2, 0)
        c.label:SetText(text)
        K.Color(c.label, K.TEXT)
        c.get = get
        c:SetScript("OnClick", function(self)
            set(self:GetChecked() and true or false)
            ns.Reminder.Update()
        end)
        c:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(tip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        c:SetScript("OnLeave", HideTooltip)
        return c
    end
    f.checks = {
        Check("Reminder", SIDE, "Before a pull, show which of these you're missing",
            function() return not ns.db.reminderOff end, function(on) ns.db.reminderOff = not on or nil end),
        Check("In every raid", 130, "Not just Onyxia, Hyjal Summit and Barrow Deeps",
            function() return ns.db.reminderAnyRaid end, function(on) ns.db.reminderAnyRaid = on or nil end),
    }
    local move = UI.Button(f, "Move reminder", 120)
    move:SetPoint("BOTTOMRIGHT", -26, 14)
    move:SetScript("OnClick", function()
        f:Hide()
        ns.Reminder.SetLocked(false)
    end)

    -- New talents: go back to showing the player's own spec
    f:SetScript("OnEvent", function()
        O.spec = nil
        if f:IsShown() then O.Draw() end
    end)
    for _, e in ipairs({ "TRAIT_CONFIG_UPDATED", "ACTIVE_COMBAT_CONFIG_CHANGED", "PLAYER_TALENT_UPDATE",
        "CHARACTER_POINTS_CHANGED" }) do
        pcall(f.RegisterEvent, f, e)
    end

    O.ShowSection(0)
    return f
end

-- Brings every part of the window in line with the picks.
function O.Draw()
    local f = O.frame
    if not f then return end
    local picks = Picks()
    local why = S.Clashes(picks)
    DrawCards(why)
    local count, bad = #picks, nil
    for n = 1, count do bad = bad or why[n] end
    local boss = ns.db.boss
    f.message:SetText(bad or (boss and boss[1] .. ", " .. boss[2]) or "")
    K.Color(f.message, bad and BAD or K.TEXT)
    f.clear:SetEnabled(count > 0)
    f.export:SetEnabled(count > 0)
    f.undo:SetShown(O.undo ~= nil)

    local at = {}
    for n, id in ipairs(picks) do at[id] = n end
    for id, chips in pairs(O.chips) do
        for _, c in ipairs(chips) do
            Mark(c, at[id] ~= nil, at[id] and why[at[id]])
        end
    end
    for n, tab in ipairs(f.tabs) do
        local k, counted = 0, {}
        for _, row in ipairs(D.sections[n].rows) do
            for _, id in ipairs(row[3]) do
                if at[id] and not counted[id] then
                    counted[id] = true
                    k = k + 1
                end
            end
        end
        tab.count:SetText(k > 0 and k or "")
    end
    for _, c in ipairs(f.checks) do
        c:SetChecked(c.get() and true or false)
    end
    if f.pages[0] then f.pages[0].Draw() end
    O.Layout()
end

function O.Show()
    local f = O.Window()
    f:Show()
    O.Draw()
end

function O.Toggle()
    local f = O.Window()
    if f:IsShown() then f:Hide() else O.Show() end
end

-- /wc reset: back to the first size, in the middle of the screen
function O.Reset()
    if not O.frame then return end
    O.frame:SetSize(WIDTH, HEIGHT)
    O.frame:ClearAllPoints()
    O.frame:SetPoint("CENTER")
    O.Layout()
end

-- A page in the game's own options (Esc > Options > AddOns) that opens this window.
function O.Register()
    local panel = CreateFrame("Frame")
    panel.name = "WoW Consumes"
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("WoW Consumes")
    local open = UI.Button(panel, "Open options", 140)
    open:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -12)
    open:SetScript("OnClick", function()
        if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel then HideUIPanel(SettingsPanel) end
        if InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() and HideUIPanel then
            HideUIPanel(InterfaceOptionsFrame)
        end
        O.Show()
    end)
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
    O.panel = panel
end
