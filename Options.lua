-- WoW Consumes: the options window. Cards along the bottom hold the consumes you bring. Above them, pick a boss to
-- fill the cards with what the top logs bring for your class and spec, or pick consumes one by one from the categories.
-- As on the site's "Which Consumes Stack?" page, blue with a tick stacks and orange with a cross conflicts.
-- Typing in the search box along the top narrows the lists down to what matches, from every category, drops down the
-- five closest names, and lights up in gold the tabs down the left that hold a match.

local _, ns = ...
local C, UI, S, D, K = ns.C, ns.UI, ns.Stack, ns.Data, ns.Skin
local O = {}
ns.Options = O

local WIDTH, HEIGHT, MIN_WIDTH, MIN_HEIGHT = 980, 720, 760, 480 -- 760: room for the checks and buttons along the bottom
local CARD_W, CARD_H, CARD_GAP = 84, 88, 8
local STRIP = 74                          -- the strip the cards are in, not counting the cards themselves
local ROW, GAP, TAB = 30, 6, 32           -- the rows of consumes and bosses, and the categories
local TOP, SIDE, NAV, FOOT = 52, 22, 250, 54 -- the title, the sides, the left column, the settings below
local READY, MISSING = K.TICK, K.CROSS
local GOOD, BAD = K.GOOD, K.BAD           -- the site's blue (stacks) and orange (conflicts)
O.CUSTOM = -1                             -- O.section for the player's own lists (0: the bosses)
O.FOUND = -2                              -- O.section while searching: only what the search finds
O.chips = {}                              -- item ID -> every chip button for it (some items sit in two rows)
local SEARCH = 200                        -- how wide the search box is
O.empty = 1                                -- how many empty cards to show at least: clicking the + adds one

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
    while slots[#slots] == false do slots[#slots] = nil end
    return slots
end

-- The cards are no longer a boss's list once the player changes them: they're their own.
local function Touched()
    ns.db.boss, O.undo = nil, nil
    ns.FromCards()
end

function O.Pick(id)
    local at = IndexOf(id)
    if at then
        table.remove(Picks(), at)
    else
        table.insert(Picks(), id) -- it goes on the first empty card
        O.empty = math.max(1, O.empty - 1)
    end
    Touched()
    O.Changed()
    if not at then O.Reveal(id) end
end

-- Clicking the +: one more empty card, every time. From the bosses, that also opens the first category.
function O.AddCard()
    O.empty = O.blanks + 1
    if O.section < 1 and O.section ~= O.FOUND then O.ShowSection(1) else O.Draw() end
    O.RevealCard(O.count)
end

-- Clicking an empty card that isn't the +: takes it away again.
function O.DropCard(n)
    local slots = Slots()
    if n <= #slots then table.remove(slots, n) end
    O.empty = math.max(1, O.blanks - 1)
    O.Draw()
end

-- Puts a consume on card n. One that was there makes way: it's replaced, or swaps places with a consume that's
-- already on another card.
function O.Place(id, n)
    local slots, picks = Slots(), Picks()
    local old, from = slots[n] or nil, nil
    if old == id then return end
    for k, slot in ipairs(slots) do
        if slot == id then from = k end
    end
    for k = #slots + 1, n - 1 do slots[k] = false end
    slots[n] = id
    if from then -- the same consumes, so it's still the same list
        slots[from] = old or false
        O.Draw()
        return
    end
    if old then
        picks[IndexOf(old)] = id
    else
        table.insert(picks, id)
        O.empty = math.max(1, O.empty - 1)
    end
    Touched()
    O.Changed()
end

-- Swaps the whole list, keeping the old one for Undo. boss: {boss, spec} if it's a boss's list, and base: what its
-- bosses take (Raid.lua).
function O.Replace(picks, boss, base)
    -- The same list again (a double click) keeps what Undo already has.
    if (#Picks() > 0 or ns.plan) and table.concat(picks, ",") ~= table.concat(Picks(), ",") then
        O.undo = { picks = ns.db.picks, slots = ns.db.slots, boss = ns.db.boss, base = ns.db.base,
            plan = ns.plan }
    end
    ns.db.picks, ns.db.slots, ns.db.boss, O.empty = picks, nil, boss, 1
    ns.db.from, ns.db.base = nil, base
end

function O.Undo()
    local u = O.undo
    if not u then return end
    ns.db.picks, ns.db.slots, ns.db.boss, O.undo = u.picks, u.slots, u.boss, nil
    ns.db.base = u.base
    ns.SetPlan(ns.Raid.Count(u.plan, u.base)) -- the raid's length or wipes may have changed since
    O.Changed()
end

function O.Clear()
    O.Replace({})
    ns.SetPlan(nil)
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

local function ItemTooltip(self, extra, color, more)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then
        GameTooltip:SetItemByID(self.itemID)
    else
        GameTooltip:SetHyperlink("item:" .. self.itemID)
    end
    if extra then
        GameTooltip:AddLine(extra, color[1], color[2], color[3], true)
    end
    if more then GameTooltip:AddLine(more, K.DIM[1], K.DIM[2], K.DIM[3], true) end
    GameTooltip:Show()
end

local function HideTooltip()
    GameTooltip:Hide()
end

-- ------------------------------------------------------------------ the cards

-- A card's colours: blue, or orange with a thick outline for a conflict. Under the mouse a full one turns orange with a
-- minus, since a click removes it, and so does an empty one. The last empty one has the +. Tan: under the mouse, or
-- where a dragged consume would land.
local function Paint(b)
    local full, over = b.itemID ~= nil, b.over
    local drop = O.dropOn == b
    local remove = over and not drop and not b.last
    b.icon:SetShown(full)
    b.icon:SetAlpha(remove and 0.25 or 1)
    b.need:SetAlpha(remove and 0 or 1)
    b.mark:SetShown(full and not remove)
    b.plus:SetText(b.last and "+" or "–")
    b.plus:SetShown(remove or b.last)
    b.plus:ClearAllPoints()
    b.plus:SetPoint("CENTER", full and b.icon or b, "CENTER")
    if drop then
        b:SetFill(K.BAR, 0.4)
        b:SetBorder(K.BAR, true)
        K.Color(b.plus, K.BAR)
    elseif full or remove then
        local c = (over or b.why) and BAD or GOOD
        b:SetFill(c, over and 0.3 or 0.16)
        b:SetBorder(c, over or b.why ~= nil)
        K.Color(b.plus, K.TEXT)
    else
        b:SetFill(K.BAR, over and 0.3 or 0.12)
        b:SetBorder(over and K.BAR or nil)
        K.Color(b.plus, K.BAR)
    end
end

local function MakeCard(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(CARD_W, CARD_H)
    K.Round(b, 12, K.SOFT, 0.05)
    b.icon = K.Icon(b, 40)
    b.icon:SetPoint("TOP", 0, -8)
    b.name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.name:SetPoint("TOPLEFT", 5, -50)
    b.name:SetPoint("BOTTOMRIGHT", -5, 4)
    b.name:SetJustifyH("CENTER")
    b.name:SetJustifyV("MIDDLE")
    K.Color(b.name, K.TEXT)
    b.need = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.need:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", -1, 1)
    b.mark = b:CreateTexture(nil, "OVERLAY")
    b.mark:SetSize(18, 18)
    b.mark:SetPoint("TOPRIGHT", -3, -3)
    b.plus = b:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    b.plus:SetPoint("CENTER")
    b.plus:SetText("+")
    b:SetScript("OnClick", function(self)
        if self.itemID then
            O.Pick(self.itemID)
        elseif self.last then
            O.AddCard()
        else
            O.DropCard(self.slot)
        end
        HideTooltip()
    end)
    b:SetScript("OnEnter", function(self)
        self.over = true
        Paint(self)
        if self.itemID then
            ItemTooltip(self, self.why or "Click to remove", self.why and BAD or GOOD, ns.Raid.Why(self.itemID))
        end
    end)
    b:SetScript("OnLeave", function(self)
        self.over = nil
        Paint(self)
        HideTooltip()
    end)
    return b
end

-- item ID -> how many to bring, from the list the cards came from
local function Needs()
    local out = {}
    if ns.plan then
        for _, alts in ipairs(ns.plan.bring) do
            for _, a in ipairs(alts) do out[a.id] = a.qty end
        end
    end
    return out
end

-- The cards as an Auctionator shopping list: "WoW Consumes^term^term", pasted in Auctionator's Shopping tab under
-- Import. A term is Auctionator's advanced search, 14 fields split by ";": the exact name in quotes, then category,
-- item levels, levels, crafted levels, prices, quality, tier, expansion and, last, how many to buy. Importing it
-- again replaces that list's items, so the list stays in step with the cards.
function O.AuctionatorString()
    local needs, entries = Needs(), {}
    for _, id in ipairs(Picks()) do entries[#entries + 1] = { id = id, qty = needs[id] or 1 } end
    return ns.AuctionatorString("WoW Consumes", entries)
end

function O.Auctionator()
    if #Picks() == 0 then
        ns.Say("add some consumes to your cards first.")
        return
    end
    K.ShowCopy(O.AuctionatorString(), "Ctrl+C, then in Auctionator's Shopping tab: Import, Ctrl+V")
end

-- The cards, and the empty ones: gaps where a consume was taken out, then more at the end until there are O.empty of
-- them (one, unless the player clicked the + for more). The last empty one is the +.
local function DrawCards()
    local f, slots, why, needs = O.frame, Slots(), O.why, Needs()
    local gaps, last = 0, nil
    for n, id in ipairs(slots) do
        if not id then gaps, last = gaps + 1, n end
    end
    local count = #slots + math.max(0, O.empty - gaps)
    if count > #slots then last = count end
    O.count, O.blanks = count, math.max(gaps, O.empty)
    local per = math.max(1, math.floor((f:GetWidth() - SIDE * 2 - 24 + CARD_GAP) / (CARD_W + CARD_GAP)))
    for n = 1, math.max(count, #f.boxes) do
        local b = f.boxes[n] or MakeCard(f.tray)
        f.boxes[n] = b
        local id = n <= count and slots[n] or nil
        b.last = n == last
        b.slot, b.itemID, b.why = n, id, id and why[IndexOf(id)] or nil
        b:SetPoint("TOPLEFT", ((n - 1) % per) * (CARD_W + CARD_GAP), -math.floor((n - 1) / per) * (CARD_H + CARD_GAP))
        b.need:SetText(id and (needs[id] or 1) > 1 and ("x" .. needs[id]) or "")
        if id then
            local i = S.Item(id)
            b.icon:SetTexture("Interface\\Icons\\" .. (i and i.icon or "inv_misc_questionmark"))
            b.mark:SetTexture(b.why and MISSING or READY)
            b.name:SetText(i and i.name or "Item " .. id)
        else
            b.name:SetText("")
        end
        Paint(b)
        b:SetShown(n <= count)
    end
    local rows = math.ceil(count / per)
    f.per = per
    f.tray:SetSize(per * (CARD_W + CARD_GAP), rows * (CARD_H + CARD_GAP) - CARD_GAP)
    return rows
end

-- ------------------------------------------------------------------ the pages: shared parts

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

-- A section's name: larger tan text over a thin straight line, as wide as the name.
-- h.Place(y) puts it y down and returns where the section's rows start.
local HEAD, UNDER, BETWEEN = 24, 12, 18 -- the name and its line, the room under them, and before the next section's
local LEVEL = 4 -- how far under a button's top a name starts, to be level with it
local function Heading(parent, text)
    local h = CreateFrame("Frame", nil, parent)
    h.text = h:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    h.text:SetPoint("TOPLEFT", 0, -1)
    h.text:SetText(text)
    K.Color(h.text, K.BAR)
    h:SetSize(math.max(20, math.ceil(h.text:GetStringWidth() or 0)), HEAD)
    h.line = h:CreateTexture(nil, "ARTWORK")
    h.line:SetColorTexture(K.BAR[1], K.BAR[2], K.BAR[3], 0.7)
    h.line:SetPoint("BOTTOMLEFT")
    h.line:SetPoint("BOTTOMRIGHT")
    h.line:SetHeight(1)
    function h.Place(y)
        h:SetPoint("TOPLEFT", 0, -y)
        return y + HEAD + UNDER
    end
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

-- The card under the mouse
local function CardUnder()
    if not O.frame.cards:IsMouseOver() then return end -- it may be scrolled out of sight
    for _, b in ipairs(O.frame.boxes) do
        if b:IsShown() and b:IsMouseOver() then return b end
    end
end

-- While a consume is dragged from a list, its icon follows the mouse and the card it would land on lights up.
local function DragChip()
    local x, y = GetCursorPosition()
    local scale = O.ghost:GetEffectiveScale()
    O.ghost:ClearAllPoints()
    O.ghost:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    local was = O.dropOn
    O.dropOn = CardUnder()
    if was ~= O.dropOn then
        if was then Paint(was) end
        if O.dropOn then Paint(O.dropOn) end
    end
end

local function StopChip(self)
    if not self.dragging then return end
    self.dragging = nil
    self:SetScript("OnUpdate", nil)
    O.ghost:Hide()
    local card = O.dropOn
    O.dropOn = nil
    if card then Paint(card) end
end

local function DropChip(self)
    if not self.dragging then return end
    DragChip(self)
    local card = O.dropOn
    StopChip(self)
    if card then
        O.Place(self.itemID, card.slot)
    elseif O.frame.strip:IsMouseOver() and not IndexOf(self.itemID) then
        O.Pick(self.itemID) -- beside the cards: on the next empty one
    end
end

local function GrabChip(self)
    HideTooltip()
    if not O.ghost then
        O.ghost = CreateFrame("Frame", nil, UIParent)
        O.ghost:SetSize(40, 40)
        O.ghost:SetFrameStrata("TOOLTIP")
        O.ghost:EnableMouse(false)
        O.ghost.icon = K.Icon(O.ghost, 40)
        O.ghost.icon:SetPoint("CENTER")
    end
    O.ghost.icon:SetTexture("Interface\\Icons\\" .. S.Item(self.itemID).icon)
    O.ghost:Show()
    self.dragging = true
    self:SetScript("OnUpdate", DragChip)
    DragChip(self)
end

local function MakeChip(parent, id, note)
    local i = S.Item(id)
    local c = MakeRow(parent, i.name, "Interface\\Icons\\" .. i.icon)
    c.itemID = id
    c:SetScript("OnClick", function(self) O.Pick(self.itemID) end)
    c:RegisterForDrag("LeftButton")
    c:SetScript("OnDragStart", GrabChip)
    c:SetScript("OnDragStop", DropChip)
    c:SetScript("OnHide", StopChip)
    c:SetScript("OnEnter", function(self)
        ItemTooltip(self, note ~= "" and note or nil, GOOD)
    end)
    O.chips[id] = O.chips[id] or {}
    table.insert(O.chips[id], c)
    return c
end

-- ------------------------------------------------------------------ budget options

-- Under a consume, with Budget options on: a cheaper, weaker one that does its job (wowconsumes.com's budget options,
-- Budget.lua), set in, with a green arrow from the consume above down into it.
local INDENT = 30                          -- how far in a budget option sits under its consume
local GREEN = K.TRIAD_GREEN                -- the tan's triad: apart from the site's blue and orange
local GREEN_TEXT = string.format("|cff%02x%02x%02x", GREEN[1] * 255, GREEN[2] * 255, GREEN[3] * 255)
local WHITE = "Interface\\Buttons\\WHITE8X8"

function O.BudgetOn()
    return ns.db.budget == true
end

local function MakeBudget(page, alt)
    local id, name, icon, note = alt[1], alt[2], alt[3], alt[4]
    local c
    if S.Item(id) then
        c = MakeChip(page, id, "Budget option: " .. note) -- picked with a click or a drag, like any consume
    else
        -- one the addon has no details for, so it can't go on a card: shown for what to buy
        c = MakeRow(page, name, "Interface\\Icons\\" .. icon)
        c.itemID = id
        c:SetScript("OnEnter", function(self)
            ItemTooltip(self, "Budget option: " .. note .. "\nThe addon has no details for it, so it can't go on a card.",
                GREEN)
        end)
    end
    c.budget, c.note = true, note
    c.text:SetText(GREEN_TEXT .. "Budget|r  " .. name)
    -- the arrow: down from the consume above (or the budget option above), then across, to a head pointing in
    c.down = c:CreateTexture(nil, "ARTWORK")
    c.down:SetTexture(WHITE)
    c.down:SetVertexColor(GREEN[1], GREEN[2], GREEN[3], 0.9)
    c.down:SetWidth(2)
    c.down:SetPoint("BOTTOM", c, "LEFT", 16 - INDENT, -1)
    c.across = c:CreateTexture(nil, "ARTWORK")
    c.across:SetTexture(WHITE)
    c.across:SetVertexColor(GREEN[1], GREEN[2], GREEN[3], 0.9)
    c.across:SetHeight(2)
    c.across:SetPoint("LEFT", c, "LEFT", 15 - INDENT, 0)
    c.across:SetPoint("RIGHT", c, "LEFT", -6, 0)
    c.head = c:CreateTexture(nil, "ARTWORK")
    c.head:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
    c.head:SetVertexColor(GREEN[1], GREEN[2], GREEN[3], 1)
    c.head:SetSize(10, 10)
    c.head:SetPoint("LEFT", c, "LEFT", -9, 0)
    c:Hide()
    return c
end

-- The page's chips in columns, from y down, each with its budget options under it while they're on. Returns where
-- the next thing goes.
local function BudgetGrid(chips, y, width)
    local cols, w = Columns(width, 185)
    local on = O.BudgetOn()
    for first = 1, #chips, cols do
        local most = 0
        for k = first, math.min(first + cols - 1, #chips) do
            local c = chips[k]
            local x = (k - first) * (w + GAP)
            c:SetWidth(w)
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", x, -y)
            for n, b in ipairs(c.budgets) do
                b:SetShown(on)
                if on then
                    b:SetWidth(w - INDENT)
                    b:ClearAllPoints()
                    b:SetPoint("TOPLEFT", x + INDENT, -y - n * (ROW + GAP))
                    -- the first reaches up to the consume, the next to the one above it
                    b.down:SetHeight(ROW / 2 + GAP + (n > 1 and ROW / 2 or 0) + 1)
                end
            end
            if on then most = math.max(most, #c.budgets) end
        end
        y = y + (most + 1) * (ROW + GAP)
    end
    return y
end

local function MakeSection(parent, section)
    local page, rows = CreateFrame("Frame", nil, parent), {}
    -- top right: shows or hides the budget options under every consume (every category's, kept per character)
    page.budget = UI.Button(page, "Budget options", 156, true, "copper")
    page.budget:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, 0)
    page.budget:SetScript("OnClick", function()
        ns.db.budget = not O.BudgetOn() or nil
        O.Layout()
    end)
    page.budget:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(O.BudgetOn() and "Hide the budget options"
            or "Show a cheaper, weaker choice under each consume that has one, from wowconsumes.com", 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    page.budget:SetScript("OnLeave", HideTooltip)
    for n, row in ipairs(section.rows) do
        rows[n] = { head = Heading(page, row[1]), chips = {} }
        for k, id in ipairs(row[3]) do
            local c = MakeChip(page, id, row[2])
            c.budgets = {}
            for m, alt in ipairs(ns.Budget and ns.Budget.items[id] or {}) do
                c.budgets[m] = MakeBudget(page, alt)
            end
            rows[n].chips[k] = c
        end
    end
    function page.Layout(width)
        local on = O.BudgetOn()
        page.budget:SetText(on and "Budget options: on" or "Budget options")
        if on then K.Tint(page.budget, GREEN) else
            page.budget.tint = nil
            page.budget:GetScript("OnEnable")(page.budget)
        end
        local y = LEVEL -- the first name is level with the Budget options button
        for _, row in ipairs(rows) do
            y = BudgetGrid(row.chips, row.head.Place(y), width) + BETWEEN
        end
        page:SetSize(width, y)
    end
    return page
end

-- ------------------------------------------------------------------ the bosses

-- The class whose lists are shown: the one clicked, or the player's own
function O.Class()
    return O.class or (C.Class())
end

function O.SetClass(token)
    O.class, O.spec = token ~= C.Class() and token or nil, nil
    O.Draw()
    O.Layout()
end

-- The specs the site has lists for, for the class shown (or this one), in A to Z order
function O.Specs(class)
    class = class or O.Class()
    local seen, out = {}, {}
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

-- The spec whose lists are shown: the one clicked, or the one the player's talents say (another class's: its first)
function O.Spec()
    if O.spec then return O.spec end
    if O.class then return O.Specs()[1] end
    return C.Spec()
end

-- Which bosses are on the cards, as { name = true }: only while the cards are still their list, for the spec shown.
local function Chosen()
    local on, out = ns.db.boss, {}
    if on and on[2] == O.Spec() and on.class == O.class then
        for _, name in ipairs(on.set or { on[1] }) do out[name] = true end
    end
    return out
end

local function HasList(entry)
    local spec = O.Spec()
    return spec and ns.BossPlan(entry, spec, O.Class()) ~= nil
end

-- Puts the lists of these bosses together on the cards, or empties the cards if there are none.
local function Choose(chosen)
    local entries, set = {}, {}
    for _, entry in ipairs(ns.Bosses) do
        if chosen[entry[2]] and HasList(entry) then
            entries[#entries + 1] = entry
            set[#set + 1] = entry[2]
        end
    end
    if #entries == 0 then
        O.Clear()
        return
    end
    local spec = O.Spec()
    local label = #entries == 1 and set[1] or #entries .. " bosses"
    local plan, base = ns.BossesPlan(entries, spec, label, O.Class())
    ns.Use(plan, { label, spec, set = set, class = O.class }, base)
end

-- For Change bosses (Menu.lua), which is always for the player's own class, whatever class Options shows.
-- The spec: the one clicked in Options, the one the cards are for, or the one the talents say.
function O.OwnSpec()
    if O.spec and not O.class then return O.spec end
    local on = ns.db.boss
    if on and on.set and not on.class then return on[2] end
    return C.Spec()
end

-- Which bosses the cards are for, as { name = true }, if they're the player's own class's and this spec's
function O.OnCards(spec)
    local on, out = ns.db.boss, {}
    if on and on.set and on[2] == spec and not on.class then
        for _, name in ipairs(on.set) do out[name] = true end
    end
    return out
end

-- Puts just these bosses on the cards. Returns false, and changes nothing, if there's no list for any of them.
function O.Only(entries, spec)
    local chosen, any = {}, false
    for _, entry in ipairs(entries) do
        if ns.BossPlan(entry, spec, (C.Class())) then chosen[entry[2]], any = true, true end
    end
    if not any then return false end
    O.class, O.spec = nil, spec
    Choose(chosen)
    if O.frame then O.Layout() end -- another class may have been showing
    return true
end

-- Clicking a boss adds it to the ones on the cards, or takes it off.
function O.Boss(entry)
    if not HasList(entry) then return end
    local chosen = Chosen()
    chosen[entry[2]] = not chosen[entry[2]] or nil
    Choose(chosen)
end

-- Every boss of a raid at once: takes them all off if they're all on. Returns whether they're all on.
local function AllOn(entries)
    local chosen, any = Chosen(), false
    for _, entry in ipairs(entries) do
        if HasList(entry) then
            any = true
            if not chosen[entry[2]] then return false end
        end
    end
    return any
end

function O.Raid(entries)
    local chosen, on = Chosen(), AllOn(entries)
    for _, entry in ipairs(entries) do chosen[entry[2]] = not on or nil end
    Choose(chosen)
end

local function BossTooltip(self)
    local spec, class = self.spec or O.Spec(), self.spec and C.Class() or O.Class()
    local plan = spec and ns.BossPlan(self.entry, spec, class)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.entry[2])
    if plan then
        GameTooltip:AddLine("What the top " .. plan.top .. " " .. spec .. " " .. plan.class .. " logs bring", 0.64, 0.67, 0.71)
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

-- Change bosses (Menu.lua) uses the same rows
O.MakeRow, O.Mark, O.Grid, O.BossTooltip = MakeRow, Mark, Grid, BossTooltip

-- A class: its icon, with its name in the tooltip
local function MakeClass(parent, token, n)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(ROW, ROW)
    b:SetPoint("TOPLEFT", (n - 1) * (ROW + 4), 0)
    K.Round(b, 8, K.SOFT, 0.05)
    b.icon = K.Icon(b, 24)
    b.icon:SetPoint("CENTER")
    b.icon:SetTexture("Interface\\Icons\\classicon_" .. token:lower())
    K.Hover(b, 8)
    b.token = token
    b:SetScript("OnClick", function() O.SetClass(token) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(C.ClassName(token))
        if token == C.Class() then GameTooltip:AddLine("Your class", 0.64, 0.67, 0.71) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", HideTooltip)
    return b
end

local function MakeBosses(parent)
    local page, raids = CreateFrame("Frame", nil, parent), {}
    page.classes, page.specs, page.bosses = {}, {}, {}
    local tokens = {}
    for token in pairs(ns.Bosses.specs) do tokens[#tokens + 1] = token end
    table.sort(tokens)
    for n, token in ipairs(tokens) do page.classes[n] = MakeClass(page, token, n) end
    page.class = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    page.class:SetPoint("LEFT", page.classes[#tokens], "RIGHT", 8, 0)
    K.Color(page.class, K.TEXT)
    -- A button per spec of the class shown. They're used again for the next class.
    local made = {}
    local function Specs()
        if page.token == O.Class() then return end
        page.token = O.Class()
        page.specs = {}
        for _, b in ipairs(made) do b:Hide() end
        for n, spec in ipairs(O.Specs()) do
            local b = made[n]
            if not b then
                b = MakeRow(page, "", "")
                b:SetScript("OnClick", function(self)
                    O.spec = self.spec
                    O.Draw()
                end)
                made[n] = b
            end
            b.spec = spec
            b.text:SetText(spec)
            b.icon:SetTexture("Interface\\Icons\\" .. ns.Bosses.specs[page.token][spec])
            b:Show()
            page.specs[n] = b
        end
    end
    Specs()
    for _, entry in ipairs(ns.Bosses) do
        local raid = raids[#raids]
        if not raid or raid.name ~= entry[1] then
            raid = { name = entry[1], head = Heading(page, entry[1]), list = {}, entries = {} }
            raids[#raids + 1] = raid
        end
        local b = MakeRow(page, entry[2], K.MEDIA .. "boss-" .. entry[4] .. ".tga")
        b.entry = entry
        b:SetScript("OnClick", function() O.Boss(entry) end)
        b:SetScript("OnEnter", BossTooltip)
        table.insert(raid.list, b)
        table.insert(raid.entries, entry)
        table.insert(page.bosses, b)
    end
    page.clear = UI.Button(page, "Clear bosses", 124, true, "cross")
    page.clear:SetFrameLevel(page:GetFrameLevel() + 5) -- over the heading beside it
    page.clear:SetScript("OnClick", function() Choose({}) end)
    page.all = {}
    for _, raid in ipairs(raids) do
        if #raid.entries > 1 then
            local b = MakeRow(page, "", READY)
            K.Color(b.text, K.BAR)
            b.entries = raid.entries
            b:SetScript("OnClick", function(self) O.Raid(self.entries) end)
            table.insert(raid.list, b)
            table.insert(page.all, b)
        end
    end
    function page.Layout(width)
        -- All in one row, unless that would cut their names off
        local least = math.max(140, math.floor(width / math.max(1, #page.specs)) - GAP)
        local y = Grid(page.specs, ROW + GAP + 4, width, least) + 12
        page.clear:SetPoint("TOPRIGHT", 0, LEVEL - y) -- level with the first raid's name
        for _, raid in ipairs(raids) do
            y = Grid(raid.list, raid.head.Place(y), width, 185) + BETWEEN
        end
        page:SetSize(width, y)
    end
    function page.Draw()
        Specs()
        local spec, chosen = O.Spec(), Chosen()
        page.class:SetText(C.ClassName(page.token))
        for _, b in ipairs(page.classes) do
            b.on = b.token == page.token
            b:SetFill(b.on and GOOD or K.SOFT, b.on and 0.16 or 0.05)
            b:SetBorder(b.on and GOOD or nil, true)
            b.icon:SetAlpha(b.on and 1 or K.OFF)
        end
        for _, b in ipairs(page.specs) do
            Mark(b, b.spec == spec)
        end
        for _, b in ipairs(page.bosses) do
            Mark(b, chosen[b.entry[2]] == true)
            b:SetAlpha(HasList(b.entry) and 1 or K.OFF)
        end
        page.clear:SetEnabled(next(chosen) ~= nil)
        for _, b in ipairs(page.all) do
            local on = AllOn(b.entries)
            b.text:SetText(on and "Deselect all bosses" or "Select all bosses")
            b.icon:SetTexture(on and MISSING or READY)
        end
    end
    return page
end

-- ------------------------------------------------------------------ the player's own lists

local function SmallButton(row, tip, click)
    local b = CreateFrame("Button", nil, row)
    b:SetSize(22, 22)
    b:SetFrameLevel(row:GetFrameLevel() + 2)
    K.Hover(b, 8)
    b:SetScript("OnClick", click)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(tip)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", HideTooltip)
    return b
end

local function MakeListRow(page)
    local c = MakeRow(page, "", "")
    c:SetScript("OnClick", function(self) ns.Custom.Load(self.list) end)
    c:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.list.name)
        for _, id in ipairs((S.FromPlan(ns.Custom.Plan(self.list)))) do
            GameTooltip:AddLine(S.Item(id).name, 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    -- Deleting takes two clicks on the cross.
    c.delete = SmallButton(c, "Delete", function()
        if c.sure then
            c.sure = nil
            HideTooltip()
            ns.Custom.Delete(c.list)
        else
            c.sure = true
            page.Draw()
        end
    end)
    c.delete:SetPoint("RIGHT", -4, 0)
    c.delete:SetScript("OnLeave", function()
        HideTooltip()
        c.sure = nil
        page.Draw()
    end)
    c.delete.text = c.delete:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    c.delete.text:SetPoint("CENTER")
    c.delete.text:SetText("x")
    K.Color(c.delete.text, K.DIM)
    c.rename = SmallButton(c, "Rename or change its icon", function() ns.Custom.AskRename(c.list) end)
    c.rename:SetPoint("RIGHT", c.delete, "LEFT", -2, 0)
    local note = c.rename:CreateTexture(nil, "ARTWORK")
    note:SetSize(14, 14)
    note:SetPoint("CENTER")
    note:SetTexture("Interface\\Buttons\\UI-GuildButton-PublicNote-Up")
    c.mark:ClearAllPoints()
    c.mark:SetPoint("RIGHT", c.rename, "LEFT", -4, 0)
    c.text:SetPoint("RIGHT", c.mark, "LEFT", -4, 0)
    return c
end

local function MakeCustom(parent)
    local page = CreateFrame("Frame", nil, parent)
    page.rows = {}
    page.save = UI.Button(page, "Save my cards as a list", 200)
    page.save:SetPoint("TOPLEFT")
    page.save:SetScript("OnClick", ns.Custom.AskSave)
    function page.Draw()
        local all, on = ns.Custom.All(), ns.Custom.On()
        for n = 1, math.max(#all, #page.rows) do
            local c, l = page.rows[n] or MakeListRow(page), all[n]
            page.rows[n] = c
            c.list = l
            c:SetShown(l ~= nil)
            if l then
                c.icon:SetTexture("Interface\\Icons\\" .. ns.Custom.Icon(l))
                Mark(c, l.name == on)
                c.text:SetText(c.sure and "Click x again to delete" or l.name)
                if c.sure then
                    c:SetFill(BAD, 0.3)
                    c:SetBorder(BAD)
                end
            end
        end
        page.save:SetEnabled(ns.plan ~= nil)
    end
    function page.Layout(width)
        local all = {}
        for n = 1, #ns.Custom.All() do all[n] = page.rows[n] end
        page:SetSize(width, Grid(all, 38, width, 190))
    end
    page.Draw()
    return page
end

-- ------------------------------------------------------------------ switching pages, and fitting the window's size

-- ------------------------------------------------------------------ what a search finds

-- The page shown while searching: the consumes that match, under their category's name
local function MakeFound(parent)
    local page, heads, made, shown = CreateFrame("Frame", nil, parent), {}, {}, {}
    page.none = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    page.none:SetPoint("TOPLEFT", 0, -6)
    K.Color(page.none, K.DIM)
    -- Shows the rows for what O.Find found. Each is made the first time it's needed.
    function page.Fill()
        local any = false
        shown = {}
        for n, section in ipairs(D.sections) do
            made[n] = made[n] or {}
            local list, placed = {}, {}
            for _, row in ipairs(section.rows) do
                for _, id in ipairs(row[3]) do
                    if O.found[id] and not placed[id] then
                        placed[id], any = true, true
                        if not made[n][id] then
                            made[n][id] = MakeChip(page, id, row[2])
                            made[n][id]:SetScript("OnClick", function(self)
                                O.DoneTyping()
                                O.Pick(self.itemID)
                            end)
                        end
                        list[#list + 1] = made[n][id]
                    end
                end
            end
            for id, c in pairs(made[n]) do c:SetShown(placed[id] == true) end
            if #list > 0 then heads[n] = heads[n] or Heading(page, section.title) end
            if heads[n] then heads[n]:SetShown(#list > 0) end
            shown[n] = list
        end
        page.none:SetShown(not any)
        page.none:SetText("No consumes match \"" .. (O.query or "") .. "\"")
    end
    function page.Layout(width)
        local names = O.frame.search.list
        local y = names:IsShown() and names:GetHeight() or 0 -- under the names dropped down, not behind them
        for n, list in ipairs(shown) do
            if #list > 0 then
                y = Grid(list, heads[n].Place(y), width, 185) + BETWEEN
            end
        end
        page:SetSize(width, math.max(y, 40))
    end
    return page
end

local function Open(n)
    local f = O.frame
    O.section = n
    f.bossTab.bg:SetShown(n == 0)
    f.customTab.bg:SetShown(n == O.CUSTOM)
    for k, tab in ipairs(f.tabs) do
        tab.selected = k == n
        tab.bg:SetShown(k == n)
    end
    if not f.pages[n] then
        f.pages[n] = n == 0 and MakeBosses(f.scrollChild) or n == O.CUSTOM and MakeCustom(f.scrollChild)
            or n == O.FOUND and MakeFound(f.scrollChild) or MakeSection(f.scrollChild, D.sections[n])
        f.pages[n]:SetPoint("TOPLEFT")
    end
    for k, page in pairs(f.pages) do
        page:SetShown(k == n)
    end
    f.scroll:ScrollTo(0)
    O.Draw()
end

-- n: 0 for the bosses, O.CUSTOM for the player's own lists, or a category's number. Ends a search.
function O.ShowSection(n)
    O.EndSearch()
    Open(n)
end

-- Draws the cards and fits everything to the window's size. The strip the cards are in grows upwards to two rows (one
-- in a short window), then scrolls. The lists above it get shorter, but they stay where they are.
function O.Layout()
    local f = O.frame
    if not (f and f.pages and O.section) then return end
    -- The search box: in the middle, or as near as the link and the buttons leave room for in a narrow window
    local wide = f:GetWidth()
    local from, to = 48 + f.link:GetWidth() + 12, wide - 334 - 12 -- 334: Test, Import, Export and the corner's two
    local box = math.min(SEARCH, to - from)
    f.search:SetWidth(box)
    f.search:SetPoint("TOPLEFT", math.floor(math.max(from, math.min(to - box, (wide - box) / 2))), -10)
    local rows = math.min(DrawCards(), f:GetHeight() < 600 and 1 or 2)
    local high = STRIP + rows * (CARD_H + CARD_GAP) - CARD_GAP
    f.strip:SetHeight(high)
    f.nav:SetPoint("BOTTOMLEFT", SIDE, FOOT + high + 10)
    f.scroll:SetPoint("BOTTOMRIGHT", -SIDE - 14, FOOT + high + 10)
    local page = f.pages[O.section]
    page.Layout(f:GetWidth() - SIDE * 2 - NAV - 30 - 14)
    f.scrollChild:SetSize(page:GetWidth(), page:GetHeight())
end

-- Scrolls the cards to the one with this item if it's out of sight.
function O.Reveal(id)
    for n, slot in ipairs(Slots()) do
        if slot == id then O.RevealCard(n) end
    end
end

function O.RevealCard(at)
    local f = O.frame
    if not (f and f.per and at) then return end
    local top = math.floor((at - 1) / f.per) * (CARD_H + CARD_GAP)
    local now, high = f.cards:GetVerticalScroll(), f.cards:GetHeight()
    if top < now then
        f.cards:ScrollTo(top)
    elseif top + CARD_H > now + high then
        if f.cards.UpdateScrollChildRect then f.cards:UpdateScrollChildRect() end -- it may have just got longer
        f.cards:ScrollTo(top + CARD_H - high)
    end
end

-- ------------------------------------------------------------------ the window

-- The tabs down the left, top to bottom: the order the player dragged them into, then any that aren't in it yet.
-- ns.db.tabs holds their titles.
local function TabOrder()
    local f, out, placed = O.frame, {}, {}
    for _, title in ipairs(ns.db.tabs or {}) do
        local tab = f.byTitle[title]
        if tab and not placed[tab] then
            placed[tab] = true
            out[#out + 1] = tab
        end
    end
    for _, tab in ipairs(f.allTabs) do
        if not placed[tab] then out[#out + 1] = tab end
    end
    return out
end

-- Extra room under My Consumes - Custom, with a line in it, so the categories read as their own group
local SPLIT = 12

-- How tall a tab's place in the list is: the custom tab's has the extra room under it
local function TabSpace(tab)
    return TAB + (tab == O.frame.customTab and SPLIT or 0)
end

function O.PlaceTabs()
    local y = 0
    for _, tab in ipairs(TabOrder()) do
        if not tab.dragging then tab:SetPoint("TOPLEFT", 0, -y) end
        y = y + TabSpace(tab)
    end
end

-- Which place in the list is this far down from its top
local function PlaceAt(down)
    local order, y = TabOrder(), 0
    for n, tab in ipairs(order) do
        y = y + TabSpace(tab)
        if down < y then return n end
    end
    return #order
end

-- Puts a tab in another place; the ones between make room.
function O.MoveTab(tab, to)
    local titles = {}
    for _, t in ipairs(TabOrder()) do
        if t ~= tab then titles[#titles + 1] = t.title end
    end
    table.insert(titles, math.max(1, math.min(#titles + 1, to)), tab.title)
    ns.db.tabs = titles
    O.PlaceTabs()
end

-- While dragged, a tab follows the mouse up and down.
local function DragTab(tab)
    local list = O.frame.navChild
    local _, y = GetCursorPosition()
    local down = list:GetTop() - y / list:GetEffectiveScale()
    local most = (#O.frame.allTabs - 1) * TAB + SPLIT
    tab:SetPoint("TOPLEFT", 0, -math.max(0, math.min(most, down - TAB / 2)))
    local to = PlaceAt(down)
    if to ~= tab.at then
        tab.at = to
        O.MoveTab(tab, to)
    end
end

local function DropTab(tab)
    if not tab.dragging then return end
    tab.dragging, tab.at = nil, nil
    tab:SetScript("OnUpdate", nil)
    tab:SetFrameLevel(tab.level)
    tab:SetFill(K.BAR, 0.25)
    tab:SetBorder(nil)
    tab.bg:SetShown(tab.page == O.section)
    O.PlaceTabs()
end

-- n: the page it opens
local function MakeTab(parent, n, title, icon)
    local tab = CreateFrame("Button", nil, parent)
    tab:SetSize(NAV, TAB - 2)
    tab.page, tab.title = n, title
    table.insert(O.frame.allTabs, tab)
    O.frame.byTitle[title] = tab
    tab:RegisterForDrag("LeftButton")
    tab:SetScript("OnDragStart", function(self)
        HideTooltip()
        self.dragging, self.level = true, self:GetFrameLevel()
        self:SetFrameLevel(self.level + 5)
        self:SetFill(K.PANEL, 1)
        self:SetBorder(K.BAR)
        self.bg:Show()
        self:SetScript("OnUpdate", DragTab)
    end)
    tab:SetScript("OnDragStop", DropTab)
    tab:SetScript("OnHide", DropTab)
    tab:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local section = D.sections[n]
        GameTooltip:SetText(section and section.limit or title)
        if section then GameTooltip:AddLine(section.rule, 1, 1, 1, true) end
        GameTooltip:AddLine("Drag to move", 0.64, 0.67, 0.71)
        GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", HideTooltip)
    K.Round(tab, 8, K.BAR, 0.25)
    tab.bg:Hide()
    K.Hover(tab, 8)
    tab.icon = K.Icon(tab, 22)
    tab.icon:SetPoint("LEFT", 5, 0)
    tab.icon:SetTexture("Interface\\Icons\\" .. icon)
    tab.text = tab:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tab.text:SetPoint("LEFT", tab.icon, "RIGHT", 8, 0)
    tab.text:SetPoint("RIGHT", n > 0 and -48 or -9, 0)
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

-- The raid, above the cards: how long it is and how many wipes to expect, each with N/A to leave it out. The amounts
-- of a boss list on the cards follow them (Raid.lua).
local function Hours(n)
    return { n, n .. (n == 1 and " hour" or " hours") }
end
O.HOURS = { { nil, "N/A" }, Hours(1), Hours(1.5), Hours(2), Hours(2.5), Hours(3), Hours(3.5), Hours(4), Hours(5),
    Hours(6), Hours(8) }
O.WIPES = { { nil, "N/A" } }
for _, n in ipairs({ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 15, 20 }) do
    O.WIPES[#O.WIPES + 1] = { n, n .. (n == 1 and " wipe" or " wipes") }
end

local function MakeRaid(strip)
    local function pick(text, after, width, choices, get, set, tip)
        local label = strip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        if after then
            label:SetPoint("LEFT", after, "RIGHT", 12, 0)
        else
            label:SetPoint("LEFT", strip, "TOPLEFT", 12, -20) -- in the middle of the buttons' row
        end
        label:SetText(text)
        K.Color(label, K.BAR)
        local b = K.Dropdown(strip, width, choices, get, set)
        b:SetPoint("LEFT", label, "RIGHT", 8, 0)
        b:SetScript("OnEnter", function(self)
            if self.cover:IsShown() then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(text, 1, 1, 1)
            GameTooltip:AddLine(tip, K.DIM[1], K.DIM[2], K.DIM[3], true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", HideTooltip)
        return b
    end
    local raid = {}
    raid.hours = pick("Raid length", nil, 82, O.HOURS, function() return ns.db.raidHours end,
        function(n) ns.Raid.Set(n, ns.db.raidWipes) end,
        "How long you'll be raiding. A flask lasts 2 hours, so 3 hours takes 2 of them, not one for every boss. "
        .. "N/A: count one for every boss.")
    raid.wipes = pick("Expected wipes", raid.hours, 82, O.WIPES, function() return ns.db.raidWipes end,
        function(n) ns.Raid.Set(ns.db.raidHours, n) end,
        "How many times you think the raid will wipe. Each wipe takes another of everything you lose when you die, "
        .. "and another pull's potions. Flasks stay on. N/A: don't count wipes.")
    raid.note = strip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    raid.note:SetPoint("RIGHT", strip, "TOPRIGHT", -12, -49) -- the row under, at the end
    raid.note:SetJustifyH("RIGHT")
    raid.note:SetWordWrap(false)
    K.Color(raid.note, K.DIM)
    function raid.Draw()
        raid.hours:Refresh()
        raid.wipes:Refresh()
        local what = ns.Raid.Summary()
        raid.note:SetText(what and "Amounts for " .. what or "Pick bosses to use these")
    end
    return raid
end

function O.Window()
    if O.frame then return O.frame end
    local screen = UIParent:GetHeight()
    local f = UI.Panel("WowConsumesOptions", WIDTH,
        screen > MIN_HEIGHT and math.min(HEIGHT, math.floor(screen - 40)) or HEIGHT)
    O.frame = f
    local on = ns.db.boss
    if on and on.set then O.class, O.spec = on.class, on[2] end -- the bosses that were picked last time
    f.title:SetText("Options")
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    f:SetPoint("CENTER")
    K.Resizable(f, "options", MIN_WIDTH, MIN_HEIGHT, O.Layout)

    -- The version at the bottom, as on wowconsumes.com: "v1.9.0 · What's new" opens the list of releases. A tan dot
    -- beside it until this character has looked at the newest one.
    f.news = CreateFrame("Button", nil, f)
    f.news:SetPoint("BOTTOM", 0, 3)
    f.news:SetHeight(16)
    f.version = f.news:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.version:SetPoint("CENTER")
    f.version:SetText("v" .. C.Version() .. "  \194\183  What's new")
    K.Color(f.version, K.DIM)
    f.news:SetWidth(math.max(120, (f.version:GetStringWidth() or 0) + 8))
    f.news:SetAlpha(0.75)
    f.news.dot = f.news:CreateTexture(nil, "OVERLAY")
    f.news.dot:SetSize(5, 5)
    f.news.dot:SetPoint("LEFT", f.version, "RIGHT", 4, 4)
    f.news.dot:SetTexture(K.MEDIA .. "fill4.tga")
    f.news.dot:SetVertexColor(K.BAR[1], K.BAR[2], K.BAR[3], 1)
    f.news.dot:SetShown(ns.db.seenVersion ~= C.Version())
    f.news:SetScript("OnEnter", function(self)
        self:SetAlpha(1)
        K.Color(f.version, K.TEXT)
    end)
    f.news:SetScript("OnLeave", function(self)
        self:SetAlpha(0.75)
        K.Color(f.version, K.DIM)
    end)
    f.news:SetScript("OnClick", function() O.ToggleNews() end)

    f.export = UI.Button(f, "Export", 88, true, "export")
    f.export:SetPoint("TOPRIGHT", -72, -10)
    f.minimize = K.Corner(f, "–", K.TEXT, O.Minimize)
    f.minimize:SetPoint("RIGHT", f.close, "LEFT", -2, 0)
    f.export:SetScript("OnClick", O.Export)
    f.import = UI.Button(f, "Import", 88, true, "import")
    f.import:SetPoint("RIGHT", f.export, "LEFT", -6, 0)
    f.import:SetScript("OnClick", function() UI.ImportBox() end)
    -- Out of the way while testing, back when it ends
    f.test = UI.Button(f, "Test", 74, true)
    f.test:SetPoint("RIGHT", f.import, "LEFT", -6, 0)
    f.test:SetScript("OnClick", function()
        if ns.Reminder.testing then
            ns.Reminder.Test(false)
            O.Draw()
        else
            ns.Reminder.SetLocked(true)
            if ns.Reminder.Test(true, O.Show) then f:Hide() end
        end
    end)
    f.test:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("See the icons as if you were missing all of these before a pull", 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    f.test:SetScript("OnLeave", HideTooltip)

    -- A small search box in the middle of the top (O.Layout puts it there)
    f.title:SetText("")
    f.search = O.MakeSearch(f)

    -- The cards: a strip along the bottom. Above them, a row with the raid's length and wipes and the buttons, then
    -- what the cards are for or what conflicts.
    local strip = CreateFrame("Frame", nil, f)
    strip:SetPoint("BOTTOMLEFT", SIDE, FOOT)
    strip:SetPoint("BOTTOMRIGHT", -SIDE, FOOT)
    strip:SetHeight(STRIP + CARD_H)
    K.Round(strip, 12, K.SOFT, 0.03)
    f.strip = strip
    f.cards, f.tray = K.Scroll(strip, "WowConsumesCardsScroll")
    f.cards:SetPoint("TOPLEFT", 10, -64)
    f.cards:SetPoint("BOTTOMRIGHT", -14, 10)
    f.boxes = {}
    f.raid = MakeRaid(strip)
    f.clear = UI.Button(strip, "Clear", 72, true, "cross")
    f.clear:SetPoint("TOPRIGHT", -10, -7)
    f.clear:SetScript("OnClick", O.Clear)
    local move = UI.Button(strip, "Move icons", 92, true)
    move:SetPoint("RIGHT", f.clear, "LEFT", -6, 0)
    move:SetScript("OnClick", function()
        f:Hide()
        ns.Reminder.Test(false)
        ns.Reminder.SetLocked(false)
    end)
    f.auction = UI.Button(strip, "Auctionator", 92, true)
    f.auction:SetPoint("RIGHT", move, "LEFT", -6, 0)
    f.auction:SetScript("OnClick", O.Auctionator)
    f.auction:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Copy your cards as an Auctionator shopping list, with how many of each to buy", 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    f.auction:SetScript("OnLeave", HideTooltip)
    f.undo = UI.Button(strip, "Undo", 74, true, "undo")
    f.undo:SetPoint("RIGHT", f.auction, "LEFT", -6, 0)
    f.undo:SetScript("OnClick", O.Undo)
    f.message = strip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.message:SetPoint("TOPLEFT", 12, -36)
    f.message:SetPoint("RIGHT", f.raid.note, "LEFT", -10, 0)
    f.message:SetHeight(26)
    f.message:SetJustifyH("LEFT")

    -- Bosses and the categories down the left, the chosen page on the right
    f.nav, f.navChild = K.Scroll(f, "WowConsumesNavScroll")
    f.nav:SetWidth(NAV)
    f.nav:SetPoint("TOPLEFT", SIDE, -TOP)
    f.navChild:SetSize(NAV, (#D.sections + 2) * TAB + SPLIT)
    f.allTabs, f.byTitle = {}, {}
    f.bossTab = MakeTab(f.navChild, 0, "Bosses - Preloaded Consumes", "inv_misc_head_dragon_01")
    f.bossTab.text:SetPoint("RIGHT", -6, 0) -- it has no count, so its name can use that room
    f.customTab = MakeTab(f.navChild, O.CUSTOM, "My Consumes - Custom", "inv_misc_book_09")
    f.customTab.text:SetPoint("RIGHT", -6, 0)
    -- A line in the middle of the room under it keeps the custom lists apart from the categories.
    -- It's on the tab itself, so it goes where the tab is dragged.
    local mid = -math.floor((2 + SPLIT) / 2) + 1 -- the room is the usual 2 between tabs, plus SPLIT
    f.customTab.line = f.customTab:CreateTexture(nil, "ARTWORK")
    f.customTab.line:SetPoint("TOPLEFT", f.customTab, "BOTTOMLEFT", 6, mid)
    f.customTab.line:SetPoint("TOPRIGHT", f.customTab, "BOTTOMRIGHT", -6, mid)
    f.customTab.line:SetHeight(2)
    f.customTab.line:SetColorTexture(K.BAR[1], K.BAR[2], K.BAR[3], 0.8)
    f.tabs, f.pages = {}, {}
    for n, section in ipairs(D.sections) do
        f.tabs[n] = MakeTab(f.navChild, n, section.title, section.icon)
    end
    O.PlaceTabs()
    f.scroll, f.scrollChild = K.Scroll(f, "WowConsumesOptionsScroll")
    f.scroll:SetPoint("TOPLEFT", SIDE + NAV + 30, -TOP)

    -- The reminder's settings along the bottom. Players see it called "Consume icons".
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
        Check("Consume icons", SIDE, function() return not ns.db.reminderOff end,
            function(on) ns.db.reminderOff = not on or nil end,
            "Shows icons for the consumes you're missing, while you're out of combat"),
    }
    for n, place in ipairs({ { "raid", "Raids", 152 }, { "dungeon", "Dungeons", 220 }, { "world", "Open world", 314 } }) do
        f.checks[n + 1] = Check(place[2], place[3], function() return ns.Reminder.Places()[place[1]] end,
            function(on) ns.Reminder.Places()[place[1]] = on end, "Show the icons here")
    end
    f.list = UI.Button(f, "What Am I Missing?", 150, true)
    K.Tint(f.list, K.TRIAD_PURPLE)
    f.list:SetPoint("BOTTOMRIGHT", -30, 14)
    f.list:SetScript("OnClick", function() UI.ToggleMissing() end)
    f.glow = UI.Button(f, "Highlight in bags", 148)
    f.glow:SetPoint("RIGHT", f.list, "LEFT", -6, 0)
    f.glow:SetScript("OnClick", function() ns.Highlight.Toggle() end)
    ns.Highlight.Label() -- it may be on already

    -- New talents: go back to showing the player's own spec
    f:SetScript("OnEvent", function()
        if O.class then return end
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
    O.why = why
    local count, bad = #picks, nil
    for n = 1, count do bad = bad or why[n] end
    local boss = ns.db.boss
    f.message:SetText(bad or (boss and boss[1] .. (boss[2] ~= ns.Custom.KIND and ", " .. boss[2] or "")
        .. (boss.class and " " .. C.ClassName(boss.class) or "")) or "")
    K.Color(f.message, bad and BAD or K.TEXT)
    f.clear:SetEnabled(count > 0)
    f.auction:SetEnabled(count > 0)
    f.export:SetEnabled(count > 0)
    f.test:SetEnabled(count > 0)
    f.test:SetText(ns.Reminder.testing and "End test" or "Test")
    f.undo:SetShown(O.undo ~= nil)
    f.raid.Draw()

    if O.section == O.FOUND then f.pages[O.FOUND].Fill() end
    local at = {}
    for n, id in ipairs(picks) do at[id] = n end
    for id, chips in pairs(O.chips) do
        for _, c in ipairs(chips) do
            Mark(c, at[id] ~= nil, at[id] and why[at[id]])
        end
    end
    for n, tab in ipairs(f.tabs) do
        local k, total, counted = 0, 0, {}
        for _, row in ipairs(D.sections[n].rows) do
            for _, id in ipairs(row[3]) do
                if not counted[id] then
                    counted[id] = true
                    total = total + 1
                    if at[id] then k = k + 1 end
                end
            end
        end
        tab.count:SetText(k .. "/" .. total)
        K.Color(tab.count, k > 0 and K.BAR or K.DIM)
    end
    for _, c in ipairs(f.checks) do
        c:SetChecked(c.get() and true or false)
    end
    for n = 2, #f.checks do
        f.checks[n]:SetEnabled(not ns.db.reminderOff)
        f.checks[n]:SetAlpha(ns.db.reminderOff and K.OFF or 1)
    end
    if f.pages[0] then f.pages[0].Draw() end
    if f.pages[O.CUSTOM] then f.pages[O.CUSTOM].Draw() end
    O.PaintSearch()
    O.Layout()
end

-- ------------------------------------------------------------------ the search box

-- How close a name is to what was typed: 0 is the very name, then names that start with it, names with a word that
-- does, and names with it (or all of its words) somewhere. nil: not at all.
local function Closeness(name, query)
    name = name and name:lower()
    if not name then return nil end
    if name == query then return 0 end
    local at = name:find(query, 1, true)
    if at == 1 then return 1 end
    if name:find(" " .. query, 1, true) then return 2 end
    if at then return 3 end
    for word in query:gmatch("%S+") do
        if not name:find(word, 1, true) then return nil end
    end
    return 4
end

-- What a search finds: item ID -> true for each consume whose name (or whose row, like "Agility") matches; for each
-- category's number how many of its consumes match; what was searched for; and the same consumes as a list, closest
-- first: { { id =, name =, close = }, ... }. A category whose own name is typed ("food") counts whole if nothing in
-- it matches by itself. Once a consume's whole name is typed, it's the only one.
function O.Find(text)
    local query = (text or ""):lower():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    local items, tabs, list, best = {}, {}, {}, {}
    if #query < 2 then return items, tabs, "", list end
    local function add(id, name, close)
        local b = best[id]
        if not b then
            b = { id = id, name = name, close = close }
            best[id], list[#list + 1] = b, b
        elseif close < b.close then
            b.name, b.close = name, close
        end
    end
    for _, section in ipairs(D.sections) do
        local any = false
        for _, row in ipairs(section.rows) do
            for _, id in ipairs(row[3]) do
                local i = S.Item(id)
                local name, there = i and i.name or "Item " .. id, (C.ItemInfo(id)) -- there: in the game's language
                local close = Closeness(name, query)
                local other = Closeness(there, query)
                if other and (not close or other < close) then name, close = there, other end
                if not close and Closeness(row[1] .. " " .. name, query) then close = 5 end
                if close then
                    any = true
                    add(id, name, close)
                end
            end
        end
        if not any and Closeness(section.title, query) then
            for _, row in ipairs(section.rows) do
                for _, id in ipairs(row[3]) do
                    local i = S.Item(id)
                    add(id, i and i.name or "Item " .. id, 6)
                end
            end
        end
    end
    -- Of two as close, the shorter name: less of it is left to type
    table.sort(list, function(a, b)
        if a.close ~= b.close then return a.close < b.close end
        if #a.name ~= #b.name then return #a.name < #b.name end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    if list[1] and list[1].close == 0 then
        while list[#list].close > 0 do list[#list] = nil end
    end
    for _, b in ipairs(list) do items[b.id] = true end
    for n, section in ipairs(D.sections) do
        local count, counted = 0, {}
        for _, row in ipairs(section.rows) do
            for _, id in ipairs(row[3]) do
                if items[id] and not counted[id] then
                    counted[id] = true
                    count = count + 1
                end
            end
        end
        if count > 0 then tabs[n] = count end
    end
    return items, tabs, query, list
end

-- A gold bar down the left edge and a gold outline: the search found it
local function Found(c, on)
    if on and not c.find then
        c.find = c:CreateTexture(nil, "OVERLAY")
        c.find:SetTexture("Interface\\Buttons\\WHITE8X8")
        c.find:SetPoint("TOPLEFT", 1, -5)
        c.find:SetPoint("BOTTOMLEFT", 1, 5)
        c.find:SetWidth(3)
        c.find:SetVertexColor(K.FIND[1], K.FIND[2], K.FIND[3], 1)
    end
    if c.find then c.find:SetShown(on) end
    c.found = on or nil
    if on then
        c:SetBorder(K.FIND, true)
    end
end

-- Lights up the tabs that hold what the last search found
function O.PaintSearch()
    local f = O.frame
    if not (f and f.tabs) then return end
    local tabs = O.foundTabs or {}
    for n, tab in ipairs(f.tabs) do
        local hit = tabs[n] ~= nil
        Found(tab, hit)
        if not hit and not tab.dragging then tab:SetBorder(nil) end
    end
end

-- The closest names, dropped down under the search box while typing. A click fills in the name.
O.CLOSEST = 5
local HINT = 28 -- how tall each is

local function MakeHints(box)
    local list = CreateFrame("Frame", nil, box)
    list:SetFrameStrata("FULLSCREEN_DIALOG")
    list:SetPoint("TOP", box, "BOTTOM", 0, -4) -- wider than the box, under its middle
    list:EnableMouse(true)
    list:SetScript("OnHide", function(self) self:Hide() end) -- the window closed: don't come back with it
    K.Round(list, 8, K.PANEL, 1, K.BAR)
    list.rows = {}
    for n = 1, O.CLOSEST do
        local r = CreateFrame("Button", nil, list)
        r:SetHeight(HINT)
        r:SetPoint("TOPLEFT", 4, -4 - (n - 1) * HINT)
        r:SetPoint("RIGHT", -4, 0)
        K.Hover(r, 4)
        r.icon = K.Icon(r, 20)
        r.icon:SetPoint("LEFT", 6, 0)
        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.text:SetPoint("LEFT", 34, 0)
        r.text:SetPoint("RIGHT", -6, 0)
        r.text:SetJustifyH("LEFT")
        r.text:SetWordWrap(false)
        K.Color(r.text, K.TEXT)
        r:SetScript("OnClick", function(self)
            box:SetText(self.name)
            O.Search(self.name)
            O.DoneTyping()
        end)
        list.rows[n] = r
    end
    list:Hide()
    return list
end

-- The name with what was typed in gold
local function Lit(name, query)
    local from, to = name:lower():find(query, 1, true)
    if not from then return name end
    return name:sub(1, from - 1) .. string.format("|cff%02x%02x%02x", K.FIND[1] * 255, K.FIND[2] * 255, K.FIND[3] * 255)
        .. name:sub(from, to) .. "|r" .. name:sub(to + 1)
end

-- Shows the closest names while there's something to choose: not once a whole name is there
local function ShowHints(box)
    local list, close = box.list, O.closest or {}
    local count = math.min(#close, O.CLOSEST)
    if count == 0 or close[1].close == 0 then
        list:Hide()
        return
    end
    for n, r in ipairs(list.rows) do
        local b = close[n]
        if b then
            local i = S.Item(b.id)
            r.name = b.name
            r.icon:SetTexture("Interface\\Icons\\" .. (i and i.icon or "inv_misc_questionmark"))
            r.text:SetText(Lit(b.name, O.query))
        end
        r:SetShown(b ~= nil)
    end
    list:SetSize(math.max(240, box:GetWidth() or 0), count * HINT + 8)
    list:Show()
end

-- Puts the list of names away and lets go of the keyboard; what was found stays
function O.DoneTyping()
    local box = O.frame.search
    box.list:Hide()
    box:ClearFocus()
    if O.section == O.FOUND then O.Layout() end -- the finds move up into its place
end

-- Typing: narrow the lists down to what matches. Nothing (or one letter) typed: back to the page from before.
function O.Search(text)
    local f = O.frame
    if not (f and f.search and f.tabs and O.section) then return end -- the window isn't finished yet
    O.found, O.foundTabs, O.query, O.closest = O.Find(text)
    local box = f.search
    box.hint:SetShown((text or "") == "" and not box.focused)
    box.clear:SetShown((text or "") ~= "")
    ShowHints(box)
    if O.query ~= "" then
        if O.section ~= O.FOUND then O.before = O.section end
        Open(O.FOUND)
    elseif O.section == O.FOUND then
        Open(O.before or 0)
    else
        O.Draw()
    end
end

-- Forgets the search, without changing the page
function O.EndSearch()
    local box = O.frame.search
    if (O.query or "") == "" and box:GetText() == "" then return end
    O.found, O.foundTabs, O.query, O.closest = {}, {}, "", {}
    box:SetText("")
    box.hint:SetShown(not box.focused)
    box.clear:Hide()
    O.DoneTyping()
end

function O.ClearSearch()
    local box = O.frame and O.frame.search
    if not box then return end
    box:SetText("")
    O.Search("")
end

function O.MakeSearch(f)
    local box = K.Edit(f)
    box:SetHeight(26)
    box:SetAutoFocus(false)
    box:SetMaxLetters(40)
    box:SetTextInsets(30, 28, 0, 0)
    box.glass = box:CreateTexture(nil, "OVERLAY")
    box.glass:SetSize(14, 14)
    box.glass:SetPoint("LEFT", 10, 0)
    box.glass:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    box.glass:SetVertexColor(K.DIM[1], K.DIM[2], K.DIM[3])
    box.hint = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    box.hint:SetPoint("LEFT", 30, 0)
    box.hint:SetPoint("RIGHT", -28, 0)
    box.hint:SetJustifyH("LEFT")
    box.hint:SetWordWrap(false)
    box.hint:SetText("Search consumes...")
    K.Color(box.hint, K.DIM)
    box.clear = K.Corner(box, "x", K.BAD, O.ClearSearch)
    box.clear:SetSize(22, 22)
    box.clear:SetPoint("RIGHT", -3, 0)
    box.clear:Hide()
    box.list = MakeHints(box)
    f:HookScript("OnMouseDown", function() O.DoneTyping() end) -- a click elsewhere in the window
    box:SetScript("OnTextChanged", function(self) O.Search(self:GetText()) end)
    box:SetScript("OnEnterPressed", function() O.DoneTyping() end)
    box:SetScript("OnEscapePressed", function(self)
        if self:GetText() ~= "" then O.ClearSearch() end
        self:ClearFocus()
    end)
    box:SetScript("OnEditFocusGained", function(self)
        self.focused = true
        self.hint:Hide()
        ShowHints(self)
        if O.section == O.FOUND then O.Layout() end
    end)
    box:SetScript("OnEditFocusLost", function(self)
        self.focused = nil
        self.hint:SetShown(self:GetText() == "")
        -- Not under the mouse: that click is choosing a name. The finds stay where they are, as the click may be on one.
        if not (self.list.IsMouseOver and self.list:IsMouseOver()) then self.list:Hide() end
    end)
    box:SetScript("OnEnter", function(self)
        if self.list:IsShown() then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Search the consumes", 1, 1, 1)
        GameTooltip:AddLine("Type part of a name or a stat. The lists narrow down to what matches as you type, and the tabs on the left "
            .. "that hold a match light up in gold.",
            0.64, 0.67, 0.71, true)
        GameTooltip:Show()
    end)
    box:SetScript("OnLeave", HideTooltip)
    return box
end

-- Shrinks the window to a small bar with the site's name, where the window's corner was or where the bar was last
-- dragged. Clicking the bar brings the window back.
function O.Minimize()
    local f, m = O.frame, O.mini
    if not m then
        m = CreateFrame("Button", "WowConsumesMini", UIParent)
        O.mini = m
        m:SetFrameStrata("DIALOG")
        m:SetClampedToScreen(true)
        m:SetMovable(true)
        K.Round(m, 12, K.BG, 0.97, K.LINE)
        K.Hover(m, 12)
        local logo = K.Icon(m, 26)
        logo:SetPoint("LEFT", 12, 0)
        logo:SetTexture(K.LOGO)
        m.text = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        m.text:SetPoint("LEFT", logo, "RIGHT", 8, 0)
        m.text:SetText("wowconsumes.com")
        K.Color(m.text, K.BAR)
        m.restore = K.Corner(m, "+", K.TEXT, O.Show)
        m.restore:SetPoint("RIGHT", -8, 0)
        m:SetSize(12 + 26 + 8 + math.max(130, m.text:GetStringWidth()) + 10 + 26 + 8, 44)
        m:SetScript("OnClick", O.Show)
        m:RegisterForDrag("LeftButton")
        m:SetScript("OnDragStart", m.StartMoving)
        m:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            ns.db.miniPos = { self:GetLeft(), self:GetTop() }
        end)
    end
    local at = ns.db.miniPos or { f:GetLeft(), f:GetTop() }
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at[1] or 0, at[2] or 0)
    f:Hide()
    m:Show()
end

-- ------------------------------------------------------------------ what's new

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
local function When(date)
    local y, m, d = (date or ""):match("^(%d+)-(%d+)-(%d+)$")
    if not y then return "" end
    return tonumber(d) .. " " .. MONTHS[tonumber(m)] .. " " .. y
end

-- A small window of releases, newest first: the version and its date in tan, then a line for each change.
function O.News()
    local n = O.news
    if n then return n end
    n = K.Panel("WowConsumesNews", 400, 440)
    O.news = n
    n.title:SetText("What's new")
    n:SetScript("OnDragStop", n.StopMovingOrSizing)
    local scroll, child = K.Scroll(n, "WowConsumesNewsList")
    scroll:SetPoint("TOPLEFT", 24, -50)
    scroll:SetPoint("BOTTOMRIGHT", -30, 18)
    n.scroll, n.lines = scroll, {}
    local width = 400 - 24 - 30
    child:SetWidth(width)
    local y = 0
    local function line(text, font, color, indent)
        local fs = child:CreateFontString(nil, "OVERLAY", font)
        fs:SetPoint("TOPLEFT", indent, -y)
        fs:SetWidth(width - indent)
        fs:SetJustifyH("LEFT")
        fs:SetText(text)
        K.Color(fs, color)
        n.lines[#n.lines + 1] = fs
        y = y + math.max(14, (fs.GetStringHeight and fs:GetStringHeight()) or 0) + 3
        return fs
    end
    for k, r in ipairs(ns.Changelog.Releases(C.Version())) do
        if k > 1 then y = y + 8 end
        line("v" .. r[1] .. (r[2] and ("   |cffa3abb5" .. When(r[2]) .. "|r") or ""), "GameFontNormal", K.BAR, 0)
        for _, note in ipairs(r[3]) do
            line("\194\183  " .. note, "GameFontHighlightSmall", K.TEXT, 8)
        end
    end
    child:SetHeight(math.max(10, y))
    return n
end

function O.ToggleNews()
    local n = O.News()
    if n:IsShown() then
        n:Hide()
        return
    end
    n:ClearAllPoints()
    n:SetPoint("BOTTOM", O.frame, "BOTTOM", 0, 26)
    n.scroll:ScrollTo(0)
    n:Show()
    ns.db.seenVersion = C.Version()
    O.frame.news.dot:Hide()
end

function O.Show()
    local f = O.Window()
    if O.mini then O.mini:Hide() end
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
    O.PlaceTabs()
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
