-- WoW Consumes: the "What Am I Missing?" window (the list: what to get of it) and the Import box.

local _, ns = ...
local C = ns.C
local UI = {}
ns.UI = UI

local MISSING = "|T" .. ns.Skin.CROSS .. ":14:14|t"
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local GOOD, BAD, DIM = "|cff56b4e9", "|cffef7d45", "|cffa3abb5" -- K.GOOD, K.BAD and K.DIM, for inline text
local K = ns.Skin
local Panel, Button = K.Panel, K.Button -- the site's look (Skin.lua)

UI.Panel, UI.Button = Panel, Button

-- An Auctionator shopping list: "name^term^term", pasted in Auctionator's Shopping tab under Import. A term is
-- Auctionator's advanced search, 14 fields split by ";": the exact name in quotes, then category, item levels, levels,
-- crafted levels, prices, quality, tier, expansion and, last, how many to buy. Importing a list of the same name
-- again replaces its items. entries: { {id =, qty =}, ... }. A Blasted Lands buff is listed as the parts to hand
-- in for it, less those in the bags (Stack.Shopping).
function ns.AuctionatorString(listName, entries)
    local terms = { listName }
    for _, e in ipairs(ns.Stack.Shopping(entries, C.ItemCount)) do
        local i = ns.Stack.Item(e.id)
        local name = C.ItemInfo(e.id) or (i and i.name) or e.name
        if name then
            name = name:gsub("[%^;\"]", "") -- these would break the string
            terms[#terms + 1] = '"' .. name .. '"' .. string.rep(";", 13) .. (e.qty or 1)
        end
    end
    return table.concat(terms, "^")
end

local function ShowItemTooltip(owner, itemID)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then
        GameTooltip:SetItemByID(itemID)
    else
        GameTooltip:SetHyperlink("item:" .. itemID)
    end
    GameTooltip:Show()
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

local function Name(itemID, fallback)
    local name, _, quality = C.ItemInfo(itemID)
    if not name then
        C.LoadItem(itemID, UI.Soon)
        return fallback or ("Item " .. itemID .. " (loading)")
    end
    local color = _G.ITEM_QUALITY_COLORS and quality and _G.ITEM_QUALITY_COLORS[quality]
    return color and color.hex and (color.hex .. name .. "|r") or name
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

-- ---------------------------------------------------------------- what am I missing?

-- The addon's list window (it took the Consumes list's place in 1.6.0): what you're short of from the list's Bring
-- part, each with how many more to get; under a Blasted Lands buff, the parts to hand in for it. Buttons to highlight
-- the list in the bags and to copy what's missing as an Auctionator shopping list.
local ROW_H, PART_H, GAP, TOP, FOOT = 30, 24, 4, 128, 56 -- FOOT: the buttons along the bottom
UI.MISSING_PLACE = { "CENTER", 240, 60 }
UI.GLOW, UI.PULSE = 0.07, 2.4 -- the rows' faint orange, and the seconds it takes to fade and the same to come back
UI.OUTLINE = { K.BAD[1], K.BAD[2], K.BAD[3], 0.45 } -- and its outline, which stays still

-- The faint orange behind what's still to get: on unless the player switched it off (Row glow, top right)
function UI.GlowOn()
    return not ns.db.missingGlowOff
end

function UI.MissingWindow()
    local m = UI.missing
    if m then return m end
    m = Panel("WowConsumesMissing", 460, 260)
    UI.missing = m
    m:SetPoint(UI.MISSING_PLACE[1], UI.MISSING_PLACE[2], UI.MISSING_PLACE[3])
    m:SetFrameStrata("DIALOG")
    m:SetScript("OnDragStop", m.StopMovingOrSizing)
    -- Its name is a heading like the sections' in Options, under the top bar
    m.title:SetText("")
    m.head = K.Heading(m, "What Am I Missing?")
    m.head:SetPoint("TOPLEFT", 24, -48)
    m.title = m.head.text
    m.source = m:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    -- top right: Row glow, on to begin with
    m.glowCheck = K.Check(m)
    m.glowCheck:SetPoint("TOPRIGHT", -24, -50)
    m.glowCheck.label = m.glowCheck:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    m.glowCheck.label:SetPoint("RIGHT", m.glowCheck, "LEFT", -6, 0)
    m.glowCheck.label:SetText("Row glow")
    K.Color(m.glowCheck.label, K.TEXT)
    m.glowCheck:SetHitRectInsets(-math.ceil(m.glowCheck.label:GetStringWidth()) - 9, 0, 0, 0)
    m.glowCheck:SetScript("OnClick", function(self)
        ns.db.missingGlowOff = not self:GetChecked() or nil
        UI.RefreshMissing()
    end)
    m.glowCheck:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("A faint orange glow behind what you still need to get", 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    m.glowCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)
    m.source:SetPoint("TOPLEFT", 24, -82)
    m.source:SetPoint("RIGHT", -24, 0)
    m.source:SetJustifyH("LEFT")
    m.source:SetWordWrap(false)
    K.Color(m.source, K.DIM)
    m.summary = m:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    m.summary:SetPoint("TOPLEFT", 24, -102)
    m.summary:SetPoint("RIGHT", -24, 0)
    m.summary:SetJustifyH("LEFT")
    K.Color(m.summary, K.TEXT)
    -- The rows scroll when there are more than the screen has room for
    m.scroll, m.body = K.Scroll(m, "WowConsumesMissingScroll")
    m.scroll:SetPoint("TOPLEFT", 24, -TOP)
    m.scroll:SetPoint("BOTTOMRIGHT", -24, FOOT + 14)
    m.rows = {}
    m.glow = Button(m, "Highlight in bags", 148)
    m.glow:SetPoint("BOTTOMLEFT", 24, 16)
    m.glow:SetScript("OnClick", function() ns.Highlight.Toggle() end)
    m.export = Button(m, "Export to Auctionator", 190, true, "cross")
    m.export.picture:SetTexture(C.AuctionatorIcon()) -- as on Options' Auctionator button
    m.export.picture:SetSize(20, 20)
    m.export:SetPoint("BOTTOMRIGHT", -24, 16)
    m.export:SetScript("OnClick", function() UI.ExportMissing() end)
    m.export:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Copy what you're missing as an Auctionator shopping list, with how many of each to buy",
            1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    m.export:SetScript("OnLeave", function() GameTooltip:Hide() end)
    m:HookScript("OnShow", function() UI.RefreshMissing() end)
    ns.Highlight.Label() -- it may be on already
    return m
end

local function MissingRow(m, n)
    local r = m.rows[n]
    if r then return r end
    r = CreateFrame("Button", nil, m.body)
    K.Round(r, 8, K.SOFT, 0.05)
    K.Hover(r, 8)
    r.icon = K.Icon(r, 26)
    r.count = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.count:SetPoint("RIGHT", -10, 0)
    r.count:SetJustifyH("RIGHT")
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
    r.name:SetPoint("RIGHT", r.count, "LEFT", -8, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    -- the glow: a faint orange wash that slowly fades in and out
    r.glow = K.Shape(r, "BORDER", "fill", 8)
    r.glow:SetVertexColor(K.BAD[1], K.BAD[2], K.BAD[3], UI.GLOW)
    r.glow:Hide()
    r.pulse = r.glow:CreateAnimationGroup()
    r.pulse:SetLooping("BOUNCE")
    r.fade = r.pulse:CreateAnimation("Alpha")
    r.fade:SetFromAlpha(1)
    r.fade:SetToAlpha(0.3)
    r.fade:SetDuration(UI.PULSE)
    r:SetScript("OnEnter", function(self)
        if self.itemID then ShowItemTooltip(self, self.itemID) end
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    m.rows[n] = r
    return r
end

-- What to get: { {id, qty, have, short}, ... }, as Highlight in bags says it in chat
function UI.Missing()
    return ns.Highlight.Missing()
end

-- The parts to hand in for a Blasted Lands buff you're short of: { {id, name, qty, have, ready}, ... }, or nil
function UI.Parts(e)
    local turnin = ns.Stack.TURNINS[e.id]
    if not turnin then return nil end
    local out = {}
    for _, p in ipairs(turnin) do
        local need, have = p[3] * e.short, C.ItemCount(p[1]) or 0
        out[#out + 1] = { id = p[1], name = p[2], qty = need, have = have, ready = have >= need }
    end
    return out
end

function UI.RefreshMissing()
    local m = UI.missing
    if not (m and m:IsShown()) then return end
    local plan = ns.plan
    local missing = plan and UI.Missing() or {}
    for _, r in ipairs(m.rows) do
        r:Hide()
        r.pulse:Stop()
    end
    m.source:SetText(plan and ns.Title(plan) or "")
    if not plan then
        m.summary:SetText("No list yet. Pick a boss in Options, or import a list.")
    elseif #missing == 0 then
        m.summary:SetText(GOOD .. "All set:|r your bags hold everything on the list.")
    else
        m.summary:SetText("Short of " .. BAD .. #missing .. "|r of " .. #plan.bring
            .. (#plan.bring == 1 and " item" or " items"))
    end
    local n, y = 0, 0
    local wide = m:GetWidth() - 48
    local glow = UI.GlowOn()
    m.glowCheck:SetChecked(glow)
    local function shine(r, on)
        r.glow:SetShown(on)
        r:SetBorder(on and not r.part and UI.OUTLINE or nil) -- the parts' rows go without, so the items stand out
        if on then
            if not r.pulse:IsPlaying() then r.pulse:Play() end
        else
            r.pulse:Stop()
        end
    end
    local function place(r, height, indent)
        r:SetSize(wide - indent, height)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", m.body, "TOPLEFT", indent, -y)
        r:Show()
        y = y + height + GAP
    end
    for _, e in ipairs(missing) do
        n = n + 1
        local r = MissingRow(m, n)
        r.itemID, r.part = e.id, nil
        r.icon:SetSize(22, 22)
        r.icon:ClearAllPoints()
        r.icon:SetPoint("LEFT", 5, 0)
        r.icon:SetTexture(select(4, C.ItemInfo(e.id)) or QUESTION)
        r.name:SetText(Name(e.id))
        r.count:SetText(UI.CountText({ qty = e.qty, have = e.have }))
        shine(r, glow)
        place(r, ROW_H, 0)
        -- a Blasted Lands buff: what to hand in for the ones still to get, a line each
        for _, p in ipairs(UI.Parts(e) or {}) do
            n = n + 1
            local s = MissingRow(m, n)
            s.itemID, s.part = p.id, true
            s.icon:SetSize(16, 16)
            s.icon:ClearAllPoints()
            s.icon:SetPoint("LEFT", 6, 0)
            s.icon:SetTexture(select(4, C.ItemInfo(p.id)) or QUESTION)
            s.name:SetText(p.qty .. " x " .. Name(p.id, p.name))
            s.count:SetText(UI.CountText(p))
            shine(s, glow and not p.ready) -- a part you've enough of doesn't glow
            place(s, PART_H, 30)
        end
    end
    m.export:SetEnabled(#missing > 0)
    m.glow:SetEnabled(plan ~= nil)
    m.body:SetSize(wide, math.max(1, y - GAP))
    local screen, high = UIParent:GetHeight(), math.max(190, TOP + y - GAP + 14 + FOOT)
    if screen > 400 then high = math.min(high, math.floor(screen - 40)) end
    m:SetHeight(high)
end

-- Called whenever the list or the bags change
function UI.Refresh()
    UI.RefreshMissing()
end

function UI.ToggleMissing()
    local m = UI.MissingWindow()
    m:SetShown(not m:IsShown())
    UI.RefreshMissing()
end

function UI.ShowMissing()
    UI.MissingWindow():Show()
    UI.RefreshMissing()
end

-- Back where it opens to begin with (/wc reset)
function UI.ResetMissing()
    local m = UI.missing
    if not m then return end
    m:ClearAllPoints()
    m:SetPoint(UI.MISSING_PLACE[1], UI.MISSING_PLACE[2], UI.MISSING_PLACE[3])
end

-- The old names, for anything still calling them: the list window is What Am I Missing? now
UI.Toggle, UI.Show = UI.ToggleMissing, UI.ShowMissing

function UI.MissingString()
    local entries = {}
    for _, e in ipairs(UI.Missing()) do entries[#entries + 1] = { id = e.id, qty = e.short } end
    return ns.AuctionatorString("WoW Consumes - Missing", entries)
end

function UI.ExportMissing()
    if #UI.Missing() == 0 then
        ns.Say("you have everything on the list.")
        return
    end
    K.ShowCopy(UI.MissingString(), "Ctrl+C, then in Auctionator's Shopping tab: Import, Ctrl+V")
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
