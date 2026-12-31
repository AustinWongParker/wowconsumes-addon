-- WoW Consumes: the look shared by every window, taken from wowconsumes.com (web/css/style.css): dark panels,
-- rounded shapes, tan buttons, blue for "stacks" and orange for "conflicts". Every window's top bar carries the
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
K.FIND = hex("ffd100")     -- gold: what the search found
-- The tan's triad: the same strength of colour a third of the way round the colour wheel each way (tan 31 degrees,
-- these 151 and 271). Purple marks What Am I Missing?, apart from the tan Highlight button but in step with it.
K.TRIAD_GREEN = hex("6dc69b")
K.TRIAD_PURPLE = hex("9b6dc6")
K.BUTTON_TEXT = hex("1b1204")
K.LOGO = "Interface\\Icons\\inv_potion_04" -- Free Action Potion, the site's logo
K.URL = "https://wowconsumes.com"
K.SOFT = { 1, 1, 1 }        -- white, used faintly: cards, rows, quiet buttons
local WHITE = "Interface\\Buttons\\WHITE8X8"
K.MEDIA = "Interface\\AddOns\\WowConsumes\\Media\\" -- made by addon/make_media.py
local MEDIA = K.MEDIA
-- A blue tick and an orange cross: the game's own are green and red, which many colourblind players can't tell apart.
K.TICK, K.CROSS = MEDIA .. "tick.tga", MEDIA .. "cross.tga"
K.COPPER = "Interface\\MoneyFrame\\UI-CopperIcon"
K.TEXT_HIGH = 12           -- how tall the buttons' text is, for a picture in line with it
K.OFF = 0.55                -- how faded something that can't be used is: still easy to read

function K.Color(fs, c)
    fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
end

-- ------------------------------------------------------------------ rounded shapes

-- A white rounded shape from Media (kind: fill, ring or thick) that covers its frame. Only its middle stretches, so
-- the corners stay round at any size. radius: 4, 8 or 12.
local function Shape(f, layer, kind, radius)
    local t = f:CreateTexture(nil, layer)
    t:SetAllPoints()
    if t.SetTextureSliceMargins then
        t:SetTexture(MEDIA .. kind .. radius .. ".tga")
        t:SetTextureSliceMargins(radius, radius, radius, radius)
        if t.SetTextureSliceMode then t:SetTextureSliceMode(0) end -- 0: stretched
    elseif kind == "fill" then
        t:SetTexture(WHITE) -- an old client: square, but it works
    else
        t:SetAlpha(0)
    end
    return t
end

K.Shape = Shape

-- Gives a frame a rounded background and outline. f:SetFill(colour, alpha) and f:SetBorder(colour or nil, thick)
-- change them; nil means no outline.
function K.Round(f, radius, fill, alpha, border)
    f.bg = Shape(f, "BACKGROUND", "fill", radius)
    f.ring = Shape(f, "BORDER", "ring", radius)
    f.SetFill = function(self, c, a)
        self.bg:SetVertexColor(c[1], c[2], c[3], a or c[4] or 1)
    end
    f.SetBorder = function(self, c, thick)
        self.ring:SetShown(c ~= nil)
        if not c then return end
        if self.ring.SetTextureSliceMargins then
            self.ring:SetTexture(MEDIA .. (thick and "thick" or "ring") .. radius .. ".tga")
        end
        self.ring:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
    end
    f:SetFill(fill, alpha)
    f:SetBorder(border)
end

-- A section's name: larger tan text over a thin straight line, as wide as the name
K.HEAD = 24
function K.Heading(parent, text)
    local h = CreateFrame("Frame", nil, parent)
    h.text = h:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    h.text:SetPoint("TOPLEFT", 0, -1)
    h.text:SetText(text)
    K.Color(h.text, K.BAR)
    h:SetSize(math.max(20, math.ceil(h.text:GetStringWidth() or 0)), K.HEAD)
    h.line = h:CreateTexture(nil, "ARTWORK")
    h.line:SetColorTexture(K.BAR[1], K.BAR[2], K.BAR[3], 0.7)
    h.line:SetPoint("BOTTOMLEFT")
    h.line:SetPoint("BOTTOMRIGHT")
    h.line:SetHeight(1)
    return h
end

-- A soft glow under the mouse
function K.Hover(f, radius)
    Shape(f, "HIGHLIGHT", "fill", radius):SetVertexColor(1, 1, 1, 0.08)
end

-- An item icon with rounded corners
function K.Icon(parent, size)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetSize(size, size)
    t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    if parent.CreateMaskTexture and t.AddMaskTexture then
        local mask = parent:CreateMaskTexture()
        mask:SetTexture(MEDIA .. "mask.tga", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(t)
        t:AddMaskTexture(mask)
    end
    return t
end

-- A pill-shaped button: tan with dark text like the site's, or soft and dark if it's quiet. picture: a white picture
-- from Media to put before the text; "cross" is the orange X on buttons that say Clear, and "copper" the game's copper coin, both as big as the text. template and name: for a secure button, which a click can use an item from.
function K.Button(parent, text, width, quiet, picture, template, name)
    local b = CreateFrame("Button", name, parent, template)
    b:SetSize(width or 110, 26)
    K.Round(b, 12, quiet and K.SOFT or K.BAR, quiet and 0.09 or 1)
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.label:SetPoint("CENTER", picture and 9 or 0, 0)
    K.Color(b.label, quiet and K.TEXT or K.BUTTON_TEXT)
    b.label:SetShadowOffset(0, 0)
    b:SetFontString(b.label)
    b:SetText(text)
    if picture then
        b.picture = b:CreateTexture(nil, "OVERLAY")
        b.picture:SetSize(15, 15)
        b.picture:SetPoint("RIGHT", b.label, "LEFT", -5, 0)
        b.picture:SetTexture(MEDIA .. picture .. ".tga")
        local c = quiet and K.BAR or K.BUTTON_TEXT
        b.picture:SetVertexColor(c[1], c[2], c[3])
        if picture == "cross" or picture == "copper" then -- they have their own colours
            if picture == "copper" then b.picture:SetTexture(K.COPPER) end
            b.label:SetPoint("CENTER", 8, 0)
            b.picture:SetSize(K.TEXT_HIGH, K.TEXT_HIGH)
            b.picture:SetPoint("RIGHT", b.label, "LEFT", -4, 0)
            b.picture:SetVertexColor(1, 1, 1)
        end
    end
    K.Hover(b, 12)
    -- Switched off, it's a plain dark button with light grey text: fading a tan one made its dark text unreadable.
    b:SetScript("OnEnable", function(self)
        if self.tint then
            self:SetFill(self.tint, 1)
        else
            self:SetFill(quiet and K.SOFT or K.BAR, quiet and 0.09 or 1)
        end
        self:SetBorder(nil)
        K.Color(self.label, (quiet and not self.tint) and K.TEXT or K.BUTTON_TEXT)
        if self.picture then self.picture:SetAlpha(1) end
    end)
    b:SetScript("OnDisable", function(self)
        self:SetFill(K.SOFT, 0.04)
        self:SetBorder(K.LINE)
        K.Color(self.label, K.DIM)
        if self.picture then self.picture:SetAlpha(K.OFF) end
    end)
    return b
end

-- Gives a button its own colour (one of K.TRIAD_...), with the tan buttons' dark text. Switched off it's dark like
-- the others.
function K.Tint(b, color)
    b.tint = color
    if b:IsEnabled() ~= false then
        b:GetScript("OnEnable")(b)
    end
end

-- A rounded box to type or paste in
function K.Edit(parent)
    local e = CreateFrame("EditBox", nil, parent)
    e:SetHeight(30)
    e:SetFontObject("ChatFontNormal")
    e:SetTextInsets(10, 10, 0, 0)
    K.Round(e, 8, K.SOFT, 0.07, K.LINE)
    return e
end

-- A rounded tick box
function K.Check(parent)
    local c = CreateFrame("CheckButton", nil, parent)
    c:SetSize(20, 20)
    K.Round(c, 4, K.SOFT, 0.09, K.EDGE)
    K.Hover(c, 4)
    c:SetCheckedTexture(K.TICK)
    return c
end

-- A button that opens a list to choose one from. choices: { {value, label}, ... }; a nil value is fine for N/A.
-- get() gives the value now, set(value) takes the one clicked. The list opens upwards, and a click anywhere else
-- closes it. b:Refresh() shows the value again after it changed.
local PICK = 22 -- how tall each choice is
function K.Dropdown(parent, width, choices, get, set)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, 26)
    K.Round(b, 8, K.SOFT, 0.09, K.EDGE)
    K.Hover(b, 8)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT", 10, 0)
    b.text:SetPoint("RIGHT", -22, 0)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(false)
    b.arrow = b:CreateTexture(nil, "OVERLAY")
    b.arrow:SetSize(12, 12)
    b.arrow:SetPoint("RIGHT", -7, 0)
    b.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
    if b.arrow.SetRotation then b.arrow:SetRotation(-math.pi / 2) end -- it points right: turn it down
    b.arrow:SetVertexColor(K.BAR[1], K.BAR[2], K.BAR[3], 1)

    -- Covers the screen while the list is open, to catch a click outside it
    local cover = CreateFrame("Button", nil, b)
    cover:SetAllPoints(UIParent)
    cover:SetFrameStrata("FULLSCREEN_DIALOG")
    cover:RegisterForClicks("AnyUp")
    cover:SetScript("OnClick", function(self) self:Hide() end)
    cover:SetScript("OnHide", function(self) self:Hide() end) -- the window closed: don't come back with it
    cover:Hide()
    b.cover = cover
    local list = CreateFrame("Frame", nil, cover)
    list:SetSize(width, #choices * PICK + 8)
    list:SetPoint("BOTTOMLEFT", b, "TOPLEFT", 0, 4)
    list:SetClampedToScreen(true)
    list:EnableMouse(true)
    K.Round(list, 8, K.PANEL, 1, K.BAR)
    b.rows = {}
    for n, choice in ipairs(choices) do
        local r = CreateFrame("Button", nil, list)
        r:SetSize(width - 8, PICK)
        r:SetPoint("TOPLEFT", 4, -4 - (n - 1) * PICK)
        K.Round(r, 4, K.BAR, 0)
        K.Hover(r, 4)
        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.text:SetPoint("LEFT", 7, 0)
        r.text:SetText(choice[2])
        r:SetScript("OnClick", function()
            cover:Hide()
            set(choice[1])
        end)
        b.rows[n] = r
    end
    function b:Refresh()
        local now = get()
        for n, choice in ipairs(choices) do
            local on = choice[1] == now
            if on then self.text:SetText(choice[2]) end
            self.rows[n]:SetFill(K.BAR, on and 0.3 or 0)
            K.Color(self.rows[n].text, on and K.BAR or K.TEXT)
        end
        K.Color(self.text, now == nil and K.DIM or K.TEXT)
        self:SetBorder(now == nil and K.EDGE or K.BAR)
    end
    b:SetScript("OnClick", function()
        GameTooltip:Hide()
        cover:SetShown(not cover:IsShown())
    end)
    b:Refresh()
    return b
end

-- A slider for a whole number: drag it, or turn the mouse wheel over it. set(value) runs with each new one.
function K.Slider(parent, width, low, high, set)
    local s = CreateFrame("Slider", nil, parent)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(width, 16)
    s.track = s:CreateTexture(nil, "BACKGROUND")
    s.track:SetTexture(MEDIA .. "fill4.tga")
    s.track:SetVertexColor(1, 1, 1, 0.15)
    s.track:SetPoint("LEFT")
    s.track:SetPoint("RIGHT")
    s.track:SetHeight(4)
    s:SetThumbTexture(MEDIA .. "fill4.tga")
    local thumb = s:GetThumbTexture()
    if thumb then
        thumb:SetVertexColor(K.BAR[1], K.BAR[2], K.BAR[3], 1)
        thumb:SetSize(10, 16)
    end
    s:SetMinMaxValues(low, high)
    s:SetValueStep(1)
    s:SetObeyStepOnDrag(true)
    s:SetScript("OnValueChanged", function(_, value) set(math.floor(value + 0.5)) end)
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(self, delta)
        self:SetValue(math.max(low, math.min(high, self:GetValue() + delta)))
    end)
    return s
end

-- A box holding text to copy: the site's address, or an exported list.
function K.ShowCopy(text, help)
    local box = _G.WowConsumesLink
    if not box then
        box = CreateFrame("Frame", "WowConsumesLink", UIParent)
        box:SetSize(420, 118)
        box:SetPoint("CENTER", 0, 160)
        box:SetFrameStrata("FULLSCREEN_DIALOG")
        box:EnableMouse(true)
        K.Round(box, 12, K.PANEL, 1, K.BAR)
        box.help = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        box.help:SetPoint("TOP", 0, -14)
        K.Color(box.help, K.TEXT)
        local edit = K.Edit(box)
        edit:SetWidth(380)
        edit:SetPoint("TOP", 0, -38)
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
        close:SetPoint("BOTTOM", 0, 12)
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
    grip:SetPoint("BOTTOMRIGHT", -5, 5)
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

-- A scrolling area with a slim rounded bar on its right, shown only when there's more than fits. The mouse wheel
-- scrolls it too. Returns it and the frame to put things in; scroll:ScrollTo(0) goes back to the top.
function K.Scroll(parent, name)
    local scroll = CreateFrame("ScrollFrame", name, parent)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(10, 10)
    scroll:SetScrollChild(child)

    local bar = CreateFrame("Slider", nil, parent)
    bar:SetOrientation("VERTICAL")
    bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 6, 0)
    bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 6, 0)
    bar:SetWidth(8)
    bar:SetFrameLevel(scroll:GetFrameLevel() + 5)
    bar:SetThumbTexture(MEDIA .. "fill4.tga")
    local thumb = bar:GetThumbTexture()
    if thumb then
        thumb:SetVertexColor(1, 1, 1, 0.25)
        if thumb.SetTextureSliceMargins then thumb:SetTextureSliceMargins(4, 4, 4, 4) end
    end
    bar:SetMinMaxValues(0, 0)
    bar:SetValue(0)
    bar:Hide()
    bar:SetScript("OnValueChanged", function(_, value) scroll:SetVerticalScroll(value) end)
    scroll:SetScript("OnScrollRangeChanged", function(self, _, range)
        range = range or 0
        local high = self:GetHeight()
        bar:SetMinMaxValues(0, range) -- also pulls the list back if it was scrolled past the new end
        bar:SetValue(self:GetVerticalScroll())
        bar:SetShown(range > 1)
        if thumb then thumb:SetSize(8, math.max(24, high * high / math.max(1, high + range))) end
    end)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta) bar:SetValue(bar:GetValue() - delta * 60) end)
    scroll.ScrollTo = function(self, value)
        bar:SetValue(value)
        self:SetVerticalScroll(value)
    end
    scroll.bar = bar
    return scroll, child
end

-- A small button for a window's top right corner: one character, in another colour under the mouse
function K.Corner(parent, text, color, click)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(26, 26)
    K.Hover(b, 12)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    b.text:SetPoint("CENTER")
    b.text:SetText(text)
    K.Color(b.text, K.DIM)
    b:SetScript("OnClick", click)
    b:SetScript("OnEnter", function(self) K.Color(self.text, color) end)
    b:SetScript("OnLeave", function(self) K.Color(self.text, K.DIM) end)
    return b
end

-- A window in the site's style: dark and rounded, with the logo along the top, a wowconsumes.com link, the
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
    K.Round(f, 12, K.BG, 0.97, K.LINE)

    f.logo = K.Icon(f, 26)
    f.logo:SetPoint("TOPLEFT", 14, -10)
    f.logo:SetTexture(K.LOGO)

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

    local close = K.Corner(f, "x", K.BAD, function() f:Hide() end)
    close:SetPoint("TOPRIGHT", -10, -10)
    close:SetFrameLevel(f:GetFrameLevel() + 10)
    f.close = close

    -- The title stops short of the close button, so a long one can't run under it.
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    f.title:SetPoint("LEFT", f.link, "RIGHT", 6, 0)
    f.title:SetPoint("RIGHT", close, "LEFT", -6, 0)
    f.title:SetJustifyH("LEFT")
    f.title:SetWordWrap(false)
    K.Color(f.title, K.TEXT)

    tinsert(UISpecialFrames, name) -- Escape closes it
    return f
end
