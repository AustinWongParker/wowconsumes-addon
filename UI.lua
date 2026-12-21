-- WoW Consumes: the main window (the imported list) and the Import box.

local _, ns = ...
local C, Parse = ns.C, ns.Parse
local UI = {}
ns.UI = UI

local READY = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t"
local MISSING = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:14:14|t"
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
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
    K.Resizable(f, "list", 370, 200, function() UI.Fit() end)

    f.source = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.source:SetPoint("TOP", 0, -48)
    K.Color(f.source, K.DIM)

    -- The list scrolls with the mouse wheel when it's longer than the window.
    local scroll = CreateFrame("ScrollFrame", nil, f)
    scroll:SetPoint("TOPLEFT", 20, -70)
    scroll:SetPoint("BOTTOMRIGHT", -20, 46)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local max = math.max(0, f.content:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.min(max, math.max(0, self:GetVerticalScroll() - delta * ROW * 2)))
    end)
    f.content = CreateFrame("Frame", nil, scroll)
    f.content:SetHeight(10)
    scroll:SetScrollChild(f.content)
    f.scroll = scroll

    f.empty = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.empty:SetPoint("TOPLEFT", 24, -52)
    K.Color(f.empty, K.TEXT)
    f.empty:SetPoint("RIGHT", -24, 0)
    f.empty:SetJustifyH("LEFT")
    f.empty:SetText("No list yet. Pick a boss in Options, or import a list.")

    local import = Button(f, "Import", 90)
    import:SetPoint("BOTTOMLEFT", 18, 16)
    import:SetScript("OnClick", function() UI.ImportBox() end)
    local options = Button(f, "Options", 80)
    options:SetPoint("LEFT", import, "RIGHT", 4, 0)
    options:SetScript("OnClick", function() ns.Options.Toggle() end)
    f.glow = Button(f, "Highlight in bags", 150)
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
    -- A taller window or a shorter list can leave it scrolled past the end
    local max = math.max(0, f.content:GetHeight() - f.scroll:GetHeight())
    if f.scroll:GetVerticalScroll() > max then f.scroll:SetVerticalScroll(max) end
end

-- One line of the list: icon, name, "need / have", mark. Reused between refreshes.
local function Line(f, i)
    local line = f.lines[i]
    if line then
        return line
    end
    line = CreateFrame("Button", nil, f.content)
    line:SetHeight(ROW)
    line.icon = line:CreateTexture(nil, "ARTWORK")
    line.icon:SetSize(20, 20)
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
    if not plan then
        f.source:SetText("")
        f.content:SetHeight(10)
        return
    end
    f.source:SetText(plan.boss .. "  ·  " .. plan.spec .. " " .. plan.class
        .. (plan.boss == ns.SHARED and "" or "  ·  Top " .. plan.top))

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
        line:SetPoint("TOPLEFT", 0, -y)
        line:SetPoint("RIGHT", f.content, "RIGHT")
        line:Show()
        y = y + ROW
    end
    local function item(row, isAlt)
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
        line.count:SetText("need " .. row.qty .. "  ·  have " .. row.have)
        line.mark:SetText(row.ready and READY or MISSING)
        line:SetPoint("TOPLEFT", 0, -y)
        line:SetPoint("RIGHT", f.content, "RIGHT")
        line:Show()
        y = y + (isAlt and ALT_ROW or ROW)
    end
    local function section(title, groups)
        if #groups == 0 then
            return
        end
        header(title)
        for _, alts in ipairs(groups) do
            local _, rows = Parse.status(alts, C.ItemCount)
            for i, row in ipairs(rows) do
                item(row, i > 1)
            end
            y = y + 4
        end
    end
    section("Bring", plan.bring)
    section("Optional", plan.optional)
    if n == 0 then
        header("This list has no items.")
    end
    f.content:SetHeight(math.max(10, y))
    if not (ns.db.sizes and ns.db.sizes.list) then -- as long as its list, until the player resizes it
        f:SetHeight(math.min(560, math.max(220, y + 70 + 52)))
    end
    UI.Fit()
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

        local edit = CreateFrame("EditBox", nil, box, "InputBoxTemplate")
        edit:SetPoint("TOPLEFT", 30, -84)
        edit:SetPoint("RIGHT", -26, 0)
        edit:SetHeight(24)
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
        local cancel = Button(box, "Cancel", 100)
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
