-- WoW Consumes: the options window. Pick the consumes you bring, the way the site's "Which Consumes Stack?" page
-- works: click one to add it to your list at the top, click it again (or its box) to take it out. Blue with a ✓
-- stacks; orange with a ✗ conflicts with another pick. The Raid Consumes reminder checks the list before pulls.

local _, ns = ...
local UI, S, D, K = ns.UI, ns.Stack, ns.Data, ns.Skin
local O = {}
ns.Options = O

local WIDTH, HEIGHT = 720, 580
local BOX, BOX_GAP, PER_ROW = 36, 4, 16
local READY = "Interface\\RaidFrame\\ReadyCheck-Ready"
local MISSING = "Interface\\RaidFrame\\ReadyCheck-NotReady"
local GOOD, BAD = K.GOOD, K.BAD  -- the site's blue (stacks) and orange (conflicts)
O.chips = {}                     -- item ID -> every chip button for it (some items sit in two rows)

local function Picks()
    ns.db.picks = ns.db.picks or {}
    return ns.db.picks
end

local function IndexOf(id)
    for n, p in ipairs(Picks()) do
        if p == id then return n end
    end
end

function O.Pick(id)
    local at = IndexOf(id)
    if at then
        table.remove(Picks(), at)
    else
        table.insert(Picks(), id)
    end
    O.Changed()
end

function O.Clear()
    wipe(Picks())
    O.Changed()
end

function O.Changed()
    if O.frame then O.Draw() end
    if ns.Reminder and ns.Reminder.Rebuild then ns.Reminder.Rebuild() end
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

-- ------------------------------------------------------------------ the boxes at the top

local function MakeBox(parent, n)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(BOX, BOX)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    K.Border(b, K.EDGE)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 3, -3)
    b.icon:SetPoint("BOTTOMRIGHT", -3, 3)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    -- the site's round mark at the top right corner
    b.mark = b:CreateTexture(nil, "OVERLAY")
    b.mark:SetSize(16, 16)
    b.mark:SetPoint("CENTER", b, "TOPRIGHT", -1, -1)
    b.number = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.number:SetPoint("CENTER")
    K.Color(b.number, K.EDGE)
    b:SetPoint("TOPLEFT", ((n - 1) % PER_ROW) * (BOX + BOX_GAP), -math.floor((n - 1) / PER_ROW) * (BOX + BOX_GAP))
    b:SetScript("OnClick", function(self)
        if self.itemID then O.Pick(self.itemID) end
    end)
    b:SetScript("OnEnter", function(self)
        if not self.itemID then return end
        ItemTooltip(self, self.why or "Stacks with everything else you picked. Click to remove.",
            self.why and BAD or GOOD)
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function DrawBoxes(why)
    local f = O.frame
    local picks = Picks()
    local shown = math.max(5, #picks)
    for n = 1, math.max(shown, #f.boxes) do
        local b = f.boxes[n]
        if n <= shown then
            b = b or MakeBox(f.tray, n)
            f.boxes[n] = b
            local id = picks[n]
            b.itemID, b.why = id, id and why[n] or nil
            if id then
                b.icon:SetTexture("Interface\\Icons\\" .. S.Item(id).icon)
                b.icon:Show()
                Tint(b.bg, why[n] and BAD or GOOD, 0.16)
                b:SetBorder(why[n] and BAD or GOOD, why[n] and 2 or 1)
                b.mark:SetTexture(why[n] and MISSING or READY)
                b.mark:Show()
                b.number:SetText("")
            else
                b.icon:Hide()
                b.mark:Hide()
                b.bg:SetColorTexture(1, 1, 1, 0.05)
                b:SetBorder(K.EDGE, 1)
                b.number:SetText(n)
            end
            b:Show()
        elseif b then
            b:Hide()
        end
    end
    local rows = math.ceil(shown / PER_ROW)
    f.tray:SetHeight(rows * (BOX + BOX_GAP))
end

-- ------------------------------------------------------------------ the categories and their consumes

local function MakeChip(parent, id)
    local i = S.Item(id)
    local c = CreateFrame("Button", nil, parent)
    c:SetSize(186, 26)
    c.bg = c:CreateTexture(nil, "BACKGROUND")
    c.bg:SetAllPoints()
    K.Border(c, K.LINE)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(20, 20)
    c.icon:SetPoint("LEFT", 3, 0)
    c.icon:SetTexture("Interface\\Icons\\" .. i.icon)
    c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    c.text = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    c.text:SetPoint("LEFT", c.icon, "RIGHT", 5, 0)
    c.text:SetPoint("RIGHT", -16, 0)
    c.text:SetJustifyH("LEFT")
    c.text:SetText(i.name)
    K.Color(c.text, K.TEXT)
    c.mark = c:CreateTexture(nil, "OVERLAY")
    c.mark:SetSize(12, 12)
    c.mark:SetPoint("RIGHT", -3, 0)
    local hover = c:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.08)
    c.itemID = id
    c:SetScript("OnClick", function(self) O.Pick(self.itemID) end)
    c:SetScript("OnEnter", function(self)
        ItemTooltip(self, self.on and "In your list. Click to remove." or "Click to add to your list.", GOOD)
    end)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    O.chips[id] = O.chips[id] or {}
    table.insert(O.chips[id], c)
    return c
end

-- One category's page: its rule, then a row per stat with that row's consumes, two to a line.
local function MakePage(parent, section)
    local page = CreateFrame("Frame", nil, parent)
    page:SetWidth(470)
    local rule = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    rule:SetPoint("TOPLEFT", 0, 0)
    rule:SetWidth(460)
    rule:SetJustifyH("LEFT")
    rule:SetText("|cffc69b6d" .. section.limit .. ".|r " .. section.rule)
    K.Color(rule, K.DIM)
    local y = 34
    for _, row in ipairs(section.rows) do
        local label = page:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        label:SetPoint("TOPLEFT", 0, -y - 7)
        label:SetWidth(84)
        label:SetJustifyH("LEFT")
        label:SetText(row[1])
        K.Color(label, K.BAR)
        for k, id in ipairs(row[3]) do
            local c = MakeChip(page, id)
            c:SetPoint("TOPLEFT", 88 + ((k - 1) % 2) * 190, -y - math.floor((k - 1) / 2) * 28)
        end
        y = y + math.ceil(#row[3] / 2) * 28
        if row[2] ~= "" then
            local note = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            note:SetPoint("TOPLEFT", 88, -y)
            note:SetWidth(370)
            note:SetJustifyH("LEFT")
            note:SetText(row[2])
            y = y + 16
        end
        y = y + 6
    end
    page:SetHeight(y)
    return page
end

function O.ShowSection(n)
    local f = O.frame
    O.section = n
    for k, tab in ipairs(f.tabs) do
        tab.selected = k == n
        tab.bg:SetShown(k == n)
    end
    for k, page in pairs(f.pages) do
        page:SetShown(k == n)
    end
    if not f.pages[n] then
        f.pages[n] = MakePage(f.scrollChild, D.sections[n])
        f.pages[n]:SetPoint("TOPLEFT")
    end
    f.scrollChild:SetHeight(f.pages[n]:GetHeight())
    f.scroll:SetVerticalScroll(0)
    O.Draw()
end

-- ------------------------------------------------------------------ the window

function O.Window()
    if O.frame then return O.frame end
    local f = UI.Panel("WowConsumesOptions", WIDTH, HEIGHT)
    O.frame = f
    f.title:SetText("Options")

    -- Import and the imported list sit in the top bar, by the close button
    f.import = UI.Button(f, "Import", 80)
    f.import:SetPoint("TOPRIGHT", -40, -7)
    f.import:SetScript("OnClick", function() UI.ImportBox() end)
    f.list = UI.Button(f, "Consumes list", 120)
    f.list:SetPoint("RIGHT", f.import, "LEFT", -6, 0)
    f.list:SetScript("OnClick", function() UI.Toggle() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    f:SetPoint("CENTER")

    local intro = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    intro:SetPoint("TOPLEFT", 24, -50)
    K.Color(intro, K.DIM)
    intro:SetPoint("RIGHT", -24, 0)
    intro:SetJustifyH("LEFT")
    intro:SetText("Pick the consumes you bring, like Which Consumes Stack? on wowconsumes.com. Blue with a tick stacks;"
        .. " orange with a cross conflicts with another pick. Before a pull, the Raid Consumes reminder shows any of"
        .. " these you're missing. Picks that conflict count as one: whichever you have. Import brings in a boss's list"
        .. " from the site.")

    f.tray = CreateFrame("Frame", nil, f)
    f.tray:SetPoint("TOPLEFT", 26, -100)
    f.tray:SetSize(PER_ROW * (BOX + BOX_GAP), BOX)
    f.boxes = {}

    f.message = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.message:SetPoint("TOPLEFT", f.tray, "BOTTOMLEFT", 0, -6)
    f.message:SetPoint("RIGHT", -110, 0)
    f.message:SetJustifyH("LEFT")
    f.clear = UI.Button(f, "Clear", 80)
    f.clear:SetPoint("TOPRIGHT", f.tray, "BOTTOMRIGHT", 14, -2)
    f.clear:SetScript("OnClick", O.Clear)

    -- Categories down the left, the chosen one's consumes on the right
    f.tabs, f.pages = {}, {}
    local top = -214
    for n, section in ipairs(D.sections) do
        local tab = CreateFrame("Button", nil, f)
        tab:SetSize(178, 26)
        tab:SetPoint("TOPLEFT", 20, top - (n - 1) * 28)
        tab.bg = tab:CreateTexture(nil, "BACKGROUND")
        tab.bg:SetAllPoints()
        K.Fill(tab.bg, K.BAR, 0.25)
        tab.bg:Hide()
        local hover = tab:CreateTexture(nil, "HIGHLIGHT")
        hover:SetAllPoints()
        hover:SetColorTexture(1, 1, 1, 0.08)
        tab.icon = tab:CreateTexture(nil, "ARTWORK")
        tab.icon:SetSize(20, 20)
        tab.icon:SetPoint("LEFT", 4, 0)
        tab.icon:SetTexture("Interface\\Icons\\" .. section.icon)
        tab.text = tab:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tab.text:SetPoint("LEFT", tab.icon, "RIGHT", 6, 0)
        tab.text:SetPoint("RIGHT", -22, 0)
        tab.text:SetJustifyH("LEFT")
        tab.text:SetText(section.title)
        K.Color(tab.text, K.TEXT)
        tab.count = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        tab.count:SetPoint("RIGHT", -4, 0)
        K.Color(tab.count, K.BAR)
        tab:SetScript("OnClick", function() O.ShowSection(n) end)
        f.tabs[n] = tab
    end

    f.scroll = CreateFrame("ScrollFrame", "WowConsumesOptionsScroll", f, "UIPanelScrollFrameTemplate")
    f.scroll:SetPoint("TOPLEFT", 212, top)
    f.scroll:SetPoint("BOTTOMRIGHT", -38, 64)
    f.scrollChild = CreateFrame("Frame", nil, f.scroll)
    f.scrollChild:SetSize(470, 10)
    f.scroll:SetScrollChild(f.scrollChild)

    -- Reminder settings along the bottom
    local function Check(text, x, get, set)
        local c = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
        c:SetSize(24, 24)
        c:SetPoint("BOTTOMLEFT", x, 18)
        c.label = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        c.label:SetPoint("LEFT", c, "RIGHT", 2, 0)
        c.label:SetText(text)
        K.Color(c.label, K.TEXT)
        c.get = get
        c:SetScript("OnClick", function(self)
            set(self:GetChecked() and true or false)
            ns.Reminder.Update()
        end)
        return c
    end
    f.checks = {
        Check("Show the reminder", 20, function() return not ns.db.reminderOff end,
            function(on) ns.db.reminderOff = not on or nil end),
        Check("In any raid, not just Onyxia, Hyjal Summit and Barrow Deeps", 170,
            function() return ns.db.reminderAnyRaid end, function(on) ns.db.reminderAnyRaid = on or nil end),
    }
    local move = UI.Button(f, "Move reminder", 120)
    move:SetPoint("BOTTOMRIGHT", -20, 18)
    move:SetScript("OnClick", function()
        f:Hide()
        ns.Reminder.SetLocked(false)
    end)

    O.ShowSection(1)
    return f
end

-- Brings every part of the window in line with the picks.
function O.Draw()
    local f = O.frame
    local picks = Picks()
    local why = S.Clashes(picks)
    DrawBoxes(why)
    local count, bad = #picks, nil
    for n = 1, count do bad = bad or why[n] end
    f.message:SetText(bad or (count > 0 and (count .. " chosen. Everything stacks.")
        or "Nothing chosen yet. Pick a category below and click consumes to add them."))
    K.Color(f.message, bad and BAD or K.TEXT)
    f.clear:SetEnabled(count > 0)

    local at = {}
    for n, id in ipairs(picks) do at[id] = n end
    for id, chips in pairs(O.chips) do
        for _, c in ipairs(chips) do
            local n = at[id]
            c.on = n ~= nil
            if n then
                Tint(c.bg, why[n] and BAD or GOOD, 0.16)
                c:SetBorder(why[n] and BAD or GOOD)
                c.mark:SetTexture(why[n] and MISSING or READY)
                c.mark:Show()
            else
                c.bg:SetColorTexture(1, 1, 1, 0.05)
                c:SetBorder(K.LINE)
                c.mark:Hide()
            end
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

-- A page in the game's own options (Esc > Options > AddOns) that opens this window.
function O.Register()
    local panel = CreateFrame("Frame")
    panel.name = "WoW Consumes"
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("WoW Consumes")
    local text = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    text:SetWidth(560)
    text:SetJustifyH("LEFT")
    text:SetText("Pick the consumes you bring and set up the Raid Consumes reminder. You can also type /wc options.")
    local open = UI.Button(panel, "Open options", 140)
    open:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -12)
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
