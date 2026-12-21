-- WoW Consumes: the options window. Cards at the top hold the consumes you bring. Below them, pick a boss to fill the
-- cards with what the top logs bring for your class and spec, or pick consumes one by one from the categories.
-- As on the site's "Which Consumes Stack?" page, blue with a tick stacks and orange with a cross conflicts.

local _, ns = ...
local C, UI, S, D, K = ns.C, ns.UI, ns.Stack, ns.Data, ns.Skin
local O = {}
ns.Options = O

local WIDTH, HEIGHT, MIN_WIDTH, MIN_HEIGHT = 760, 690, 640, 480
local START = 5                           -- cards that are always there; + adds more
local CARD_W, CARD_H, CARD_GAP = 84, 94, 10
local ROW, GAP, TAB = 30, 6, 32           -- the rows of consumes and bosses, and the categories
local TOP, SIDE, NAV, FOOT = 52, 22, 222, 54 -- above the cards, the sides, the left column, the settings below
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

-- What's on each card: an item ID, or false for an empty one. A card keeps its place, so removing one leaves a gap
-- that the next consume fills. Kept in line with the picks, whatever changed them.
local function Slots()
    ns.db.slots = ns.db.slots or {}
    local slots, placed = ns.db.slots, {}
    for n, id in ipairs(slots) do
        if id and (placed[id] or not IndexOf(id)) then slots[n] = false end
        if slots[n] then placed[id] = true end
    end
    local free = 1
    for _, id in ipairs(Picks()) do
        if not placed[id] then
            while slots[free] do free = free + 1 end
            slots[free] = id
        end
    end
    for n = #slots + 1, START do slots[n] = false end
    return slots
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
    if not at then O.Reveal(id) end
end

-- + adds an empty card; clicking an empty one past the first five takes it away
function O.AddCard()
    table.insert(Slots(), false)
    O.Draw()
    O.Reveal(nil)
end

function O.RemoveCard(n)
    if #Slots() > START and not Slots()[n] then table.remove(Slots(), n) end
    O.Draw()
end

-- Swaps the whole list, keeping the old one for Undo. boss: {boss, spec} if it's a boss's list.
function O.Replace(picks, boss)
    -- The same list again (a double click) keeps what Undo already has.
    if (#Picks() > 0 or ns.plan) and table.concat(picks, ",") ~= table.concat(Picks(), ",") then
        O.undo = { picks = ns.db.picks, slots = ns.db.slots, boss = ns.db.boss, plan = ns.plan }
    end
    ns.db.picks, ns.db.slots, ns.db.boss = picks, nil, boss
end

function O.Undo()
    local u = O.undo
    if not u then return end
    ns.db.picks, ns.db.slots, ns.db.boss, O.undo = u.picks, u.slots, u.boss, nil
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

-- ------------------------------------------------------------------ the cards at the top

local function MakeCard(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(CARD_W, CARD_H)
    K.Round(b, 12, K.SOFT, 0.05)
    b.icon = K.Icon(b, 46)
    b.icon:SetPoint("TOP", 0, -9)
    b.name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.name:SetPoint("TOPLEFT", 5, -57)
    b.name:SetPoint("BOTTOMRIGHT", -5, 4)
    b.name:SetJustifyH("CENTER")
    b.name:SetJustifyV("MIDDLE")
    K.Color(b.name, K.TEXT)
    b.need = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.need:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", -1, 1)
    b.mark = b:CreateTexture(nil, "OVERLAY")
    b.mark:SetSize(18, 18)
    b.mark:SetPoint("TOPRIGHT", -3, -3)
    b.number = b:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    b.number:SetPoint("CENTER")
    K.Hover(b, 12)
    b:SetScript("OnClick", function(self)
        if self.itemID then
            O.Pick(self.itemID)
        elseif self.plus then
            O.AddCard()
        elseif self.extra then
            O.RemoveCard(self.slot)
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
    local slots, needs = Slots(), Needs()
    local count = #slots
    for n = 1, math.max(count + 1, #f.boxes) do
        local b = f.boxes[n]
        if n <= count + 1 then
            b = b or MakeCard(f.tray)
            f.boxes[n] = b
            local id = slots[n] or nil
            local bad = id and why[IndexOf(id)] or nil
            b.slot, b.itemID, b.why = n, id, bad
            b.plus, b.extra = n == count + 1, not id and n > START and n <= count
            b.icon:SetShown(id ~= nil)
            b.mark:SetShown(id ~= nil)
            b.need:SetText(id and (needs[id] or 1) > 1 and ("x" .. needs[id]) or "")
            if id then
                local i = S.Item(id)
                b.icon:SetTexture("Interface\\Icons\\" .. (i and i.icon or "inv_misc_questionmark"))
                b.name:SetText(i and i.name or "Item " .. id)
                b:SetFill(bad and BAD or GOOD, 0.16)
                b:SetBorder(bad and BAD or GOOD, bad ~= nil)
                b.mark:SetTexture(bad and MISSING or READY)
                b.number:SetText("")
            else
                b.name:SetText("")
                b:SetFill(b.plus and K.BAR or K.SOFT, b.plus and 0.16 or 0.05)
                b:SetBorder(nil)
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
    local cols = math.max(1, math.floor((width + GAP) / (least + GAP)))
    return cols, math.floor((width - (cols - 1) * GAP) / cols)
end

-- Puts a list of buttons in columns from y down; returns where the next thing goes.
local function Grid(list, y, width, least)
    local cols, w = Columns(width, least)
    for k, b in ipairs(list) do
        b:SetWidth(w)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", ((k - 1) % cols) * (w + GAP), -y - math.floor((k - 1) / cols) * (ROW + GAP))
    end
    return y + math.ceil(#list / cols) * (ROW + GAP)
end

local function Heading(parent, text)
    local h = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h:SetJustifyH("LEFT")
    h:SetText(text)
    K.Color(h, K.BAR)
    return h
end

-- A row with an icon and a name, for a consume, a boss or a spec
local function MakeRow(parent, text, icon)
    local c = CreateFrame("Button", nil, parent)
    c:SetHeight(ROW)
    K.Round(c, 8, K.SOFT, 0.05)
    c.text = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if icon then
        c.icon = K.Icon(c, 22)
        c.icon:SetPoint("LEFT", 5, 0)
        c.icon:SetTexture(icon)
    end
    c.text:SetPoint("LEFT", icon and 34 or 12, 0)
    c.text:SetPoint("RIGHT", -22, 0)
    c.text:SetJustifyH("LEFT")
    c.text:SetWordWrap(false)
    c.text:SetText(text)
    K.Color(c.text, K.TEXT)
    c.mark = c:CreateTexture(nil, "OVERLAY")
    c.mark:SetSize(13, 13)
    c.mark:SetPoint("RIGHT", -7, 0)
    c.mark:SetTexture(READY)
    c.mark:Hide()
    K.Hover(c, 8)
    c:SetScript("OnLeave", HideTooltip)
    return c
end

-- Coloured when it's on (or conflicts), plain when not
local function Mark(c, on, bad)
    c.on = on
    if on then
        c:SetFill(bad and BAD or GOOD, 0.16)
        c:SetBorder(bad and BAD or GOOD)
        c.mark:SetTexture(bad and MISSING or READY)
    else
        c:SetFill(K.SOFT, 0.05)
        c:SetBorder(nil)
    end
    c.mark:SetShown(on)
end

-- ------------------------------------------------------------------ one category's consumes

local function MakeChip(parent, id, note)
    local i = S.Item(id)
    local c = MakeRow(parent, i.name, "Interface\\Icons\\" .. i.icon)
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
            y = Grid(row.chips, y + 22, width, 156) + 12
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
        GameTooltip:AddLine("What the top " .. plan.top .. " " .. spec .. " logs bring", 0.64, 0.67, 0.71)
        local y, m, d = ns.Bosses.updated:match("(%d+)-(%d+)-(%d+)")
        local month = ("JanFebMarAprMayJunJulAugSepOctNovDec"):sub(m * 3 - 2, m * 3)
        GameTooltip:AddLine("Last updated " .. month .. " " .. tonumber(d) .. ", " .. y, 0.64, 0.67, 0.71)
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
        local b = MakeRow(page, spec, "Interface\\Icons\\" .. ns.Bosses.specs[C.Class()][spec])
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
        local b = MakeRow(page, entry[2], K.MEDIA .. "boss-" .. entry[4] .. ".tga")
        b.entry = entry
        b:SetScript("OnClick", function() O.Boss(entry) end)
        b:SetScript("OnEnter", BossTooltip)
        table.insert(raid.list, b)
        table.insert(page.bosses, b)
    end
    function page.Layout(width)
        local y = Grid(page.specs, 0, width, math.floor(width / math.max(1, #page.specs)) - GAP) + 12
        for _, raid in ipairs(raids) do
            raid.head:SetPoint("TOPLEFT", 0, -y)
            y = Grid(raid.list, y + 22, width, 156) + 12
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
    f.scroll:ScrollTo(0)
    O.Draw()
end

-- Fits everything to the window's size: how many cards go in a row, and the columns below. The cards get two rows (one
-- in a short window) however many there are, and scroll past that, so changing them moves nothing else.
function O.Layout()
    local f = O.frame
    if not (f and f.pages and O.section) then return end
    local width, height = f:GetWidth(), f:GetHeight()
    local inner = width - SIDE * 2
    local shown = #Slots() + 1
    local per = math.max(1, math.floor((inner - 14 + CARD_GAP) / (CARD_W + CARD_GAP))) -- 14: the scroll bar
    local rows = math.ceil(shown / per)
    local fits = math.max(1, math.min(2, math.floor((height - TOP - FOOT - 250) / (CARD_H + CARD_GAP))))
    f.perRow = per
    for n = 1, shown do
        f.boxes[n]:ClearAllPoints()
        f.boxes[n]:SetPoint("TOPLEFT", ((n - 1) % per) * (CARD_W + CARD_GAP),
            -math.floor((n - 1) / per) * (CARD_H + CARD_GAP))
    end
    local high = fits * (CARD_H + CARD_GAP)
    f.cards:SetSize(inner - 14, high - CARD_GAP)
    f.tray:SetSize(inner - 14, rows * (CARD_H + CARD_GAP) - CARD_GAP)

    local top = -(TOP + high + 32)
    f.nav:ClearAllPoints()
    f.nav:SetPoint("TOPLEFT", SIDE, top)
    f.nav:SetPoint("BOTTOMLEFT", SIDE, FOOT)
    f.scroll:ClearAllPoints()
    f.scroll:SetPoint("TOPLEFT", SIDE + NAV + 30, top)
    f.scroll:SetPoint("BOTTOMRIGHT", -SIDE - 14, FOOT)
    local page = f.pages[O.section]
    page.Layout(inner - NAV - 30 - 14)
    f.scrollChild:SetSize(page:GetWidth(), page:GetHeight())
end

-- Scrolls the cards to the one with this item (or to the + at the end) if it's out of sight.
function O.Reveal(id)
    local f = O.frame
    if not (f and f.perRow) then return end
    local at = #Slots() + 1
    for n, slot in ipairs(Slots()) do
        if id and slot == id then at = n end
    end
    local top = math.floor((at - 1) / f.perRow) * (CARD_H + CARD_GAP)
    local now, high = f.cards:GetVerticalScroll(), f.cards:GetHeight()
    if top < now then
        f.cards:ScrollTo(top)
    elseif top + CARD_H > now + high then
        if f.cards.UpdateScrollChildRect then f.cards:UpdateScrollChildRect() end -- it may have just got longer
        f.cards:ScrollTo(top + CARD_H - high)
    end
end

-- ------------------------------------------------------------------ the window

local function MakeTab(parent, n, title, icon)
    local tab = CreateFrame("Button", nil, parent)
    tab:SetSize(NAV, TAB - 2)
    tab:SetPoint("TOPLEFT", 0, -n * TAB)
    K.Round(tab, 8, K.BAR, 0.25)
    tab.bg:Hide()
    K.Hover(tab, 8)
    tab.icon = K.Icon(tab, 22)
    tab.icon:SetPoint("LEFT", 5, 0)
    tab.icon:SetTexture("Interface\\Icons\\" .. icon)
    tab.text = tab:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tab.text:SetPoint("LEFT", tab.icon, "RIGHT", 8, 0)
    tab.text:SetPoint("RIGHT", -20, 0)
    tab.text:SetJustifyH("LEFT")
    tab.text:SetWordWrap(false)
    tab.text:SetText(title)
    K.Color(tab.text, K.TEXT)
    tab.count = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    tab.count:SetPoint("RIGHT", -9, 0)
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

    f.export = UI.Button(f, "Export", 88, true, "export")
    f.export:SetPoint("TOPRIGHT", -44, -10)
    f.export:SetScript("OnClick", O.Export)
    f.import = UI.Button(f, "Import", 88, true, "import")
    f.import:SetPoint("RIGHT", f.export, "LEFT", -6, 0)
    f.import:SetScript("OnClick", function() UI.ImportBox() end)
    f.list = UI.Button(f, "Consumes list", 116, true)
    f.list:SetPoint("RIGHT", f.import, "LEFT", -6, 0)
    f.list:SetScript("OnClick", function() UI.Toggle() end)

    -- The title sits halfway between the link and the buttons
    f.title:ClearAllPoints()
    f.title:SetPoint("LEFT", f.link, "RIGHT", 6, 0)
    f.title:SetPoint("RIGHT", f.list, "LEFT", -6, 0)
    f.title:SetJustifyH("CENTER")

    f.cards, f.tray = K.Scroll(f, "WowConsumesCardsScroll")
    f.cards:SetPoint("TOPLEFT", SIDE, -TOP)
    f.boxes = {}

    -- Under the cards: what conflicts, Undo and Clear
    f.clear = UI.Button(f, "Clear", 70, true)
    f.clear:SetPoint("TOP", f.cards, "BOTTOM", 0, -4)
    f.clear:SetPoint("RIGHT", f, "RIGHT", -SIDE, 0)
    f.clear:SetScript("OnClick", O.Clear)
    f.undo = UI.Button(f, "Undo", 70, true)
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
    f.navChild:SetSize(NAV, (#D.sections + 1) * TAB)
    f.bossTab = MakeTab(f.navChild, 0, "Bosses - Preloaded Consumes", "inv_misc_head_dragon_01")
    f.bossTab.text:SetPoint("RIGHT", -6, 0) -- it has no count, so its name can use that room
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
    local function Check(text, x, get, set, tip)
        local c = K.Check(f)
        c:SetPoint("BOTTOMLEFT", x, 17)
        c.label = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        c.label:SetPoint("LEFT", c, "RIGHT", 7, 0)
        c.label:SetText(text)
        K.Color(c.label, K.TEXT)
        c:SetHitRectInsets(0, -math.ceil(c.label:GetStringWidth()) - 9, 0, 0) -- the words count as the box
        c.get = get
        c:SetScript("OnClick", function(self)
            set(self:GetChecked() and true or false)
            ns.Reminder.Update()
            O.Draw()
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
        Check("Reminder", SIDE, function() return not ns.db.reminderOff end,
            function(on) ns.db.reminderOff = not on or nil end,
            "Shows icons for the consumes you're missing, while you're out of combat"),
    }
    for n, place in ipairs({ { "raid", "Raids", 128 }, { "dungeon", "Dungeons", 212 }, { "world", "Open world", 318 } }) do
        f.checks[n + 1] = Check(place[2], place[3], function() return ns.Reminder.Places()[place[1]] end,
            function(on) ns.Reminder.Places()[place[1]] = on end, "Show the reminder here")
    end
    local move = UI.Button(f, "Move reminder", 124, true)
    move:SetPoint("BOTTOMRIGHT", -30, 14)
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
    for n = 2, #f.checks do
        f.checks[n]:SetEnabled(not ns.db.reminderOff)
        f.checks[n]:SetAlpha(ns.db.reminderOff and 0.4 or 1)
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
