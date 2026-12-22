-- WoW Consumes: the main window (the imported list) and the Import box.

local _, ns = ...
local C, Parse = ns.C, ns.Parse
local UI = {}
ns.UI = UI

local READY = "|T" .. ns.Skin.TICK .. ":14:14|t"
local MISSING = "|T" .. ns.Skin.CROSS .. ":14:14|t"
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local GOOD, BAD, DIM = "|cff56b4e9", "|cffef7d45", "|cffa3abb5" -- K.GOOD, K.BAD and K.DIM, for inline text
local WIDTH, ROW, ALT_ROW = 380, 24, 20

UI.WIDTH, UI.HEIGHT = WIDTH, 420 -- the Consumes list before anyone resizes it
local K = ns.Skin
local Panel, Button = K.Panel, K.Button -- the site's look (Skin.lua)

UI.Panel, UI.Button = Panel, Button

local function ShowItemTooltip(owner, itemID)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then
        GameTooltip:SetItemByID(itemID)
    else
        GameTooltip:SetHyperlink("item:" .. itemID)
    end
    GameTooltip:Show()
end

-- ---------------------------------------------------------------- main window

function UI.Window()
    if UI.frame then
        return UI.frame
    end
    local f = Panel("WowConsumesFrame", UI.WIDTH, UI.HEIGHT)
    UI.frame = f
    f.title:SetText("Consumes list")
    f.SavePlace = function(self)
        local point, _, relPoint, x, y = self:GetPoint()
        ns.db.pos = { point, relPoint, x, y }
    end
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self:SavePlace()
    end)
    f:HookScript("OnShow", function() UI.Refresh() end)
    K.Resizable(f, "list", 370, 230, function() UI.Fit() end)

    f.source = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.source:SetPoint("TOP", 0, -48)
    K.Color(f.source, K.DIM)

    -- The list scrolls with the mouse wheel when it's longer than the window.
    local scroll, content = K.Scroll(f)
    f.content = content
    scroll:SetPoint("TOPLEFT", 20, -70)
    scroll:SetPoint("BOTTOMRIGHT", -20, 80)
    f.content:SetHeight(10)
    f.scroll = scroll

    f.empty = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.empty:SetPoint("TOPLEFT", 24, -52)
    K.Color(f.empty, K.TEXT)
    f.empty:SetPoint("RIGHT", -24, 0)
    f.empty:SetJustifyH("LEFT")
    f.empty:SetText("No list yet. Pick a boss in Options, or import a list.")

    local options = Button(f, "Options", 84, true)
    options:SetPoint("BOTTOMLEFT", 18, 16)
    options:SetScript("OnClick", function() ns.Options.Toggle() end)
    f.save = Button(f, "Make into Custom List", 180, true)
    f.save:SetPoint("BOTTOMLEFT", 18, 48)
    f.save:SetPoint("RIGHT", -24, 0)
    f.save:SetScript("OnClick", function() ns.Custom.AskSave() end)
    f.glow = Button(f, "Highlight in bags", 148)
    f.glow:SetPoint("BOTTOMRIGHT", -24, 16)
    f.glow:SetScript("OnClick", function() ns.Highlight.Toggle() end)

    local pos = ns.db.pos
    if pos then
        f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        f:SetPoint("CENTER")
    end
    f.lines = {}
    UI.Fit()
    return f
end

-- The parts that don't stretch by themselves when the window is resized
function UI.Fit()
    local f = UI.frame
    if not (f and f.content) then return end
    f.source:SetWidth(f:GetWidth() - 40)
    f.content:SetWidth(f:GetWidth() - 40)
end

-- How you stand on one item, for its row: "Get 3 more (2/5)" in orange when you're short, "Ready (6)" in blue
-- when you've enough, and "not needed" when another choice in its group already covers it.
function UI.CountText(row, covered)
    if row.ready then
        return GOOD .. "Ready|r  " .. DIM .. "(" .. row.have .. ")|r"
    elseif covered then
        return DIM .. "not needed  (" .. row.have .. "/" .. row.qty .. ")|r"
    end
    return BAD .. "Get " .. (row.qty - row.have) .. " more|r  " .. DIM .. "(" .. row.have .. "/" .. row.qty .. ")|r"
end

-- One line of the list: icon, name, how many to get, mark. Reused between refreshes.
local function Line(f, i)
    local line = f.lines[i]
    if line then
        return line
    end
    line = CreateFrame("Button", nil, f.content)
    line:SetHeight(ROW)
    line.icon = K.Icon(line, 20)
    line.mark = line:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    line.mark:SetPoint("RIGHT", 0, 0)
    line.mark:SetWidth(18)
    line.count = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    line.count:SetPoint("RIGHT", line.mark, "LEFT", -4, 0)
    line.count:SetJustifyH("RIGHT")
    line.name = line:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    line.name:SetPoint("RIGHT", line.count, "LEFT", -6, 0)
    line.name:SetJustifyH("LEFT")
    line.name:SetWordWrap(false)
    K.Color(line.name, K.TEXT)
    K.Color(line.count, K.DIM)
    -- Behind a row you're short of: an orange wash and a bar down its left edge, pulsing for what you must bring.
    line.short = line:CreateTexture(nil, "BACKGROUND")
    line.short:SetTexture(WHITE)
    line.short:SetPoint("TOPLEFT", -4, 0)
    line.short:SetPoint("BOTTOMRIGHT", 2, 0)
    line.short:SetVertexColor(K.BAD[1], K.BAD[2], K.BAD[3], 0.16)
    line.bar = line:CreateTexture(nil, "BORDER")
    line.bar:SetTexture(WHITE)
    line.bar:SetPoint("TOPLEFT", line.short, "TOPLEFT")
    line.bar:SetPoint("BOTTOMLEFT", line.short, "BOTTOMLEFT")
    line.bar:SetWidth(3)
    line.bar:SetVertexColor(K.BAD[1], K.BAD[2], K.BAD[3], 1)
    local pulse = line:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.35)
    fade:SetDuration(0.8)
    line.pulse = pulse
    line.short:Hide()
    line.bar:Hide()
    line:SetScript("OnEnter", function(self)
        if self.itemID then
            ShowItemTooltip(self, self.itemID)
        end
    end)
    line:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.lines[i] = line
    return line
end

local function Name(itemID)
    local name, _, quality = C.ItemInfo(itemID)
    if not name then
        C.LoadItem(itemID, UI.Soon)
        return "Item " .. itemID .. " (loading)"
    end
    local color = _G.ITEM_QUALITY_COLORS and quality and _G.ITEM_QUALITY_COLORS[quality]
    return color and color.hex and (color.hex .. name .. "|r") or name
end

-- Fills the window from the saved plan and the bags. Cheap enough to run on every bag update.
function UI.Refresh()
    local f = UI.frame
    if not f or not f:IsShown() then
        return
    end
    local plan = ns.plan
    for _, line in ipairs(f.lines) do
        line:Hide()
    end
    f.empty:SetShown(plan == nil)
    f.glow:SetEnabled(plan ~= nil)
    f.save:SetEnabled(plan ~= nil)
    if not plan then
        f.source:SetText("")
        f.content:SetHeight(10)
        return
    end
    f.source:SetText(ns.Title(plan))

    local n, y = 0, 0
    local function header(text)
        n = n + 1
        local line = Line(f, n)
        line.itemID = nil
        line:SetHeight(ROW)
        line.icon:Hide()
        line.name:ClearAllPoints()
        line.name:SetPoint("LEFT", 0, 0)
        line.name:SetPoint("RIGHT", line.count, "LEFT", -6, 0)
        line.name:SetText("|cffc69b6d" .. text .. "|r")
        line.count:SetText("")
        line.mark:SetText("")
        line.short:Hide()
        line.bar:Hide()
        line.pulse:Stop()
        line:SetPoint("TOPLEFT", 0, -y)
        line:SetPoint("RIGHT", f.content, "RIGHT")
        line:Show()
        y = y + ROW
    end
    local short = 0 -- groups in Bring that nothing in the bags covers
    local function item(row, isAlt, covered, optional)
        n = n + 1
        local line = Line(f, n)
        line.itemID = row.id
        local indent = isAlt and 26 or 0
        line:SetHeight(isAlt and ALT_ROW or ROW)
        line.icon:Show()
        line.icon:SetSize(isAlt and 16 or 20, isAlt and 16 or 20)
        line.icon:ClearAllPoints()
        line.icon:SetPoint("LEFT", indent + (isAlt and 22 or 0), 0)
        line.icon:SetTexture(select(4, C.ItemInfo(row.id)) or QUESTION)
        line.name:ClearAllPoints()
        line.name:SetPoint("LEFT", line.icon, "RIGHT", 6, 0)
        line.name:SetPoint("RIGHT", line.count, "LEFT", -6, 0)
        line.name:SetText((isAlt and "|cffa3abb5or|r " or "") .. Name(row.id))
        line.count:SetText(UI.CountText(row, covered))
        line.mark:SetText(row.ready and READY or (covered and "" or MISSING))
        -- Short and not covered by another choice: wash the row orange; pulse it if it's in Bring.
        local isShort = not row.ready and not covered
        line.short:SetShown(isShort)
        line.short:SetAlpha(optional and 0.5 or 1)
        line.bar:SetShown(isShort and not optional)
        if isShort and not optional then
            if not line.pulse:IsPlaying() then line.pulse:Play() end
        else
            line.pulse:Stop()
        end
        line:SetPoint("TOPLEFT", 0, -y)
        line:SetPoint("RIGHT", f.content, "RIGHT")
        line:Show()
        y = y + (isAlt and ALT_ROW or ROW)
    end
    local function section(title, groups, optional)
        if #groups == 0 then
            return
        end
        header(title)
        for _, alts in ipairs(groups) do
            local ready, rows = Parse.status(alts, C.ItemCount)
            if not ready and not optional then
                short = short + 1
            end
            for i, row in ipairs(rows) do
                item(row, i > 1, ready, optional)
            end
            y = y + 4
        end
    end
    section("Bring", plan.bring)
    section("Optional", plan.optional, true)
    if #plan.bring > 0 then
        f.source:SetText(ns.Title(plan) .. DIM .. "  ·  |r" .. (short == 0 and (GOOD .. "All set|r")
            or (BAD .. "Short of " .. short .. " of " .. #plan.bring .. "|r")))
    end
    if n == 0 then
        header("This list has no items.")
    end
    f.content:SetHeight(math.max(10, y))
    if not (ns.db.sizes and ns.db.sizes.list) then -- as long as its list, until the player resizes it
        f:SetHeight(math.min(560, math.max(250, y + 70 + 86)))
    end
end

-- Item names arrive a moment after they're asked for: refresh once for a batch of them.
local pending = false
function UI.Soon()
    if pending then
        return
    end
    pending = true
    C.After(0.2, function()
        pending = false
        UI.Refresh()
    end)
end

function UI.Toggle()
    local f = UI.Window()
    f:SetShown(not f:IsShown())
end

function UI.Show()
    UI.Window():Show()
end

-- ---------------------------------------------------------------- import box

function UI.ImportBox(text)
    local box = UI.box
    if not box then
        box = Panel("WowConsumesImport", 440, 190)
        UI.box = box
        box:SetPoint("CENTER", 0, 120)
        box:SetFrameStrata("FULLSCREEN_DIALOG")
        box:SetScript("OnDragStop", box.StopMovingOrSizing)
        box.title:SetText("Import")
        local help = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        help:SetPoint("TOPLEFT", 24, -50)
        K.Color(help, K.TEXT)
        help:SetPoint("RIGHT", -24, 0)
        help:SetJustifyH("LEFT")
        help:SetText("Paste a list from wowconsumes.com or a friend (Ctrl+V).")

        local edit = K.Edit(box)
        edit:SetPoint("TOPLEFT", 24, -76)
        edit:SetPoint("RIGHT", -24, 0)
        edit:SetAutoFocus(true)
        edit:SetMaxLetters(4000)
        edit:SetScript("OnEscapePressed", function() box:Hide() end)
        edit:SetScript("OnEnterPressed", function() UI.DoImport() end)
        edit:SetScript("OnTextChanged", function(_, byUser)
            if byUser then
                box.error:SetText("")
            end
        end)
        box.edit = edit

        box.error = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        box.error:SetPoint("TOPLEFT", 24, -114)
        box.error:SetPoint("RIGHT", -24, 0)
        box.error:SetJustifyH("LEFT")
        K.Color(box.error, K.BAD)

        local ok = Button(box, "Import", 100)
        ok:SetPoint("BOTTOMRIGHT", box, "BOTTOM", -4, 16)
        ok:SetScript("OnClick", function() UI.DoImport() end)
        local cancel = Button(box, "Cancel", 100, true)
        cancel:SetPoint("BOTTOMLEFT", box, "BOTTOM", 4, 16)
        cancel:SetScript("OnClick", function() box:Hide() end)
    end
    box.error:SetText("")
    box.edit:SetText(text or "")
    box:Show()
    box.edit:SetFocus()
    box.edit:HighlightText()
end

function UI.DoImport()
    local box = UI.box
    local ok, err = ns.Import(box.edit:GetText())
    if ok then
        box:Hide()
    else
        box.error:SetText(MISSING .. " " .. err)
    end
end
