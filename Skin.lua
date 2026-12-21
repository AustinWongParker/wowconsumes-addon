-- WoW Consumes: the look shared by every window, taken from wowconsumes.com (web/css/style.css): dark panels,
-- thin grey lines, tan buttons, blue for "stacks" and orange for "conflicts". Every window's top bar carries the
-- site's Free Action Potion logo and a wowconsumes.com link.

local _, ns = ...
local K = {}
ns.Skin = K

local function hex(h, a)
    return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255, a or 1 }
end

-- The site's colours (style.css :root)
K.BG = hex("15171a")
K.PANEL = hex("1e2125")
K.LINE = hex("33383f")
K.TEXT = hex("eceef0")
K.DIM = hex("a3abb5")
K.BAR = hex("c69b6d")      -- tan: buttons, headings, links
K.EDGE = hex("6b737d")
K.GOOD = hex("56b4e9")     -- blue: stacks
K.BAD = hex("ef7d45")      -- orange: conflicts
K.BUTTON_TEXT = hex("1b1204")
K.LOGO = "Interface\\Icons\\inv_potion_04" -- Free Action Potion, the site's logo
K.URL = "https://wowconsumes.com"
local WHITE = "Interface\\Buttons\\WHITE8X8"

function K.Fill(t, c, alpha)
    t:SetColorTexture(c[1], c[2], c[3], alpha or c[4] or 1)
end

function K.Color(fs, c)
    fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
end

-- A thin border around a frame: four edges, recoloured with frame:SetBorder(colour, size).
function K.Border(f, c, size)
    f.edges = f.edges or {}
    if #f.edges == 0 then
        for n = 1, 4 do
            local t = f:CreateTexture(nil, "BORDER")
            t:SetTexture(WHITE)
            f.edges[n] = t
        end
    end
    f.SetBorder = function(self, colour, px)
        px = px or 1
        local e = self.edges
        e[1]:ClearAllPoints(); e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(px)
        e[2]:ClearAllPoints(); e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(px)
        e[3]:ClearAllPoints(); e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(px)
        e[4]:ClearAllPoints(); e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(px)
        for _, t in ipairs(e) do
            t:SetVertexColor(colour[1], colour[2], colour[3], colour[4] or 1)
        end
    end
    f:SetBorder(c or K.LINE, size)
end

-- A flat tan button with dark text, like the site's buttons.
function K.Button(parent, text, width)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width or 110, 24)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    K.Fill(b.bg, K.BAR)
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.label:SetPoint("CENTER")
    K.Color(b.label, K.BUTTON_TEXT)
    b.label:SetShadowOffset(0, 0)
    b:SetFontString(b.label)
    b:SetText(text)
    local hover = b:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.15)
    b:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
    b:SetScript("OnDisable", function(self) self:SetAlpha(0.55) end)
    return b
end

-- A box holding text to copy: the site's address, or an exported list.
function K.ShowCopy(text, help)
    local box = _G.WowConsumesLink
    if not box then
        box = CreateFrame("Frame", "WowConsumesLink", UIParent)
        box:SetSize(420, 96)
        box:SetPoint("CENTER", 0, 160)
        box:SetFrameStrata("FULLSCREEN_DIALOG")
        box:EnableMouse(true)
        box.bg = box:CreateTexture(nil, "BACKGROUND")
        box.bg:SetAllPoints()
        K.Fill(box.bg, K.PANEL)
        K.Border(box, K.BAR)
        box.help = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        box.help:SetPoint("TOP", 0, -12)
        K.Color(box.help, K.TEXT)
        local edit = CreateFrame("EditBox", nil, box, "InputBoxTemplate")
        edit:SetSize(360, 22)
        edit:SetPoint("TOP", 0, -36)
        edit:SetAutoFocus(true)
        edit:SetScript("OnEscapePressed", function() box:Hide() end)
        edit:SetScript("OnEnterPressed", function() box:Hide() end)
        edit:SetScript("OnTextChanged", function(self, user)
            if user then self:SetText(box.copy); self:HighlightText() end -- keep the text as it is
        end)
        edit:SetScript("OnKeyUp", function(_, key)
            if key == "C" and IsControlKeyDown and IsControlKeyDown() then box:Hide() end
        end)
        box.edit = edit
        local close = K.Button(box, "Close", 80)
        close:SetPoint("BOTTOM", 0, 10)
        close:SetScript("OnClick", function() box:Hide() end)
        tinsert(UISpecialFrames, "WowConsumesLink")
    end
    box.copy = text
    box.help:SetText(help)
    box:Show()
    box.edit:SetText(text)
    box.edit:SetCursorPosition(0)
    box.edit:SetFocus()
    box.edit:HighlightText()
    return box
end

-- Addons can't open a web page, so the link shows the address ready to copy.
function K.ShowLink()
    return K.ShowCopy(K.URL, "Press Ctrl+C, then paste it in your browser")
end

-- Lets a window be resized by the arrow at its bottom right corner, down to minW x minH. The size is saved per
-- character under `key`. onSize runs whenever the size changes, to fit what's inside to it.
function K.Resizable(f, key, minW, minH, onSize)
    f:SetResizable(true)
    if f.SetResizeBounds then
        f:SetResizeBounds(minW, minH)
    elseif f.SetMinResize then
        f:SetMinResize(minW, minH)
    end
    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(18, 18)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetFrameLevel(f:GetFrameLevel() + 20)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then
            grip.from = { f:GetWidth(), f:GetHeight() }
            f:StartSizing("BOTTOMRIGHT")
        end
    end)
    grip:SetScript("OnMouseUp", function()
        local from = grip.from
        grip.from = nil
        if not from then return end
        f:StopMovingOrSizing()
        if f:GetWidth() == from[1] and f:GetHeight() == from[2] then return end -- just a click
        if f.SavePlace then f:SavePlace() end
        ns.db.sizes = ns.db.sizes or {}
        ns.db.sizes[key] = { math.floor(f:GetWidth() + 0.5), math.floor(f:GetHeight() + 0.5) }
    end)
    f.grip = grip
    local saved = ns.db.sizes and ns.db.sizes[key]
    if saved then
        f:SetSize(math.max(minW, saved[1]), math.max(minH, saved[2]))
    end
    f:SetScript("OnSizeChanged", onSize)
end

-- A scrolling area whose bar only shows when there's more than fits. Returns it and the frame to put things in.
function K.Scroll(parent, name)
    local scroll = CreateFrame("ScrollFrame", name, parent, "UIPanelScrollFrameTemplate")
    scroll.scrollBarHideable = true
    if scroll.ScrollBar then scroll.ScrollBar:Hide() end
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(10, 10)
    scroll:SetScrollChild(child)
    return scroll, child
end

-- A window in the site's style: dark, a thin border, and a top bar with the logo, a wowconsumes.com link, the
-- window's own title, and a close button. Escape closes it. Drag the top bar (or anywhere) to move it.
function K.Panel(name, width, height)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetSize(width, height)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true) -- a click brings it in front of the addon's other windows
    f:HookScript("OnShow", function(self) self:Raise() end)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:Hide()
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    K.Fill(f.bg, K.BG, 0.97)
    K.Border(f, K.LINE)

    local bar = f:CreateTexture(nil, "ARTWORK")
    bar:SetPoint("TOPLEFT", 1, -1)
    bar:SetPoint("TOPRIGHT", -1, -1)
    bar:SetHeight(36)
    K.Fill(bar, K.PANEL)
    local under = f:CreateTexture(nil, "ARTWORK")
    under:SetPoint("TOPLEFT", bar, "BOTTOMLEFT")
    under:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT")
    under:SetHeight(1)
    K.Fill(under, K.LINE)

    f.logo = f:CreateTexture(nil, "OVERLAY")
    f.logo:SetSize(24, 24)
    f.logo:SetPoint("TOPLEFT", 10, -7)
    f.logo:SetTexture(K.LOGO)
    f.logo:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    -- wowconsumes.com, as a link
    f.link = CreateFrame("Button", nil, f)
    f.link.text = f.link:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.link.text:SetPoint("LEFT")
    f.link.text:SetText("wowconsumes.com")
    K.Color(f.link.text, K.BAR)
    f.link:SetSize(f.link.text:GetStringWidth() > 0 and f.link.text:GetStringWidth() or 140, 24)
    f.link:SetPoint("LEFT", f.logo, "RIGHT", 8, 0)
    f.link:SetScript("OnClick", K.ShowLink)
    f.link:SetScript("OnEnter", function(self)
        K.Color(self.text, K.TEXT)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Open wowconsumes.com")
        GameTooltip:AddLine("Click to copy the address for your browser.", 1, 1, 1)
        GameTooltip:Show()
    end)
    f.link:SetScript("OnLeave", function(self)
        K.Color(self.text, K.BAR)
        GameTooltip:Hide()
    end)

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    f.title:SetPoint("LEFT", f.link, "RIGHT", 6, 0)
    K.Color(f.title, K.TEXT)

    local close = CreateFrame("Button", nil, f)
    close:SetSize(24, 24)
    close:SetPoint("TOPRIGHT", -8, -7)
    close.text = close:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    close.text:SetPoint("CENTER")
    close.text:SetText("x")
    K.Color(close.text, K.DIM)
    close:SetScript("OnClick", function() f:Hide() end)
    close:SetScript("OnEnter", function(self) K.Color(self.text, K.BAD) end)
    close:SetScript("OnLeave", function(self) K.Color(self.text, K.DIM) end)
    f.close = close

    tinsert(UISpecialFrames, name) -- Escape closes it
    return f
end
