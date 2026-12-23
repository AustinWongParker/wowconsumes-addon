-- WoW Consumes: the round button on the edge of the minimap, with the addon's picture (the Free Action Potion, the
-- site's logo). Click: Options. Right-click: What Am I Missing?. Drag it round the edge; /wc minimap hides it.

local _, ns = ...
local K = ns.Skin
local M = {}
ns.Minimap = M

M.ANGLE = 225 -- where it sits to begin with: degrees round from the right, so the bottom left

local button

-- Where on the edge: the angle the player dragged it to, or the first one
function M.Angle()
    return ns.db.minimapAngle or M.ANGLE
end

function M.Place()
    if not button then return end
    local a = math.rad(M.Angle())
    local r = (Minimap:GetWidth() or 140) / 2 + 10
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

-- While it's dragged: the angle from the minimap's middle to the mouse
local function Follow()
    local mx, my = Minimap:GetCenter()
    local x, y = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    if not (mx and x) then return end
    local angle = math.deg(math.atan2(y / scale - my, x / scale - mx)) % 360
    ns.db.minimapAngle = math.floor(angle + 0.5)
    M.Place()
end

local function Tooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("wowconsumes", K.BAR[1], K.BAR[2], K.BAR[3])
    GameTooltip:AddLine("Track what consumes you need!", 1, 1, 1)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Click: Options", K.DIM[1], K.DIM[2], K.DIM[3])
    GameTooltip:AddLine("Right-click: What Am I Missing?", K.DIM[1], K.DIM[2], K.DIM[3])
    GameTooltip:AddLine("Drag: move it round the minimap", K.DIM[1], K.DIM[2], K.DIM[3])
    GameTooltip:Show()
end

function M.Make()
    if button or not _G.Minimap then return button end
    button = CreateFrame("Button", "WowConsumesMinimapButton", Minimap)
    M.button = button
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    -- the game's own minimap-button look: a dark disc, the picture cut round, and the gold ring over it
    local back = button:CreateTexture(nil, "BACKGROUND")
    back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    back:SetSize(20, 20)
    back:SetPoint("CENTER")
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetTexture(K.LOGO)
    button.icon:SetSize(20, 20)
    button.icon:SetPoint("CENTER")
    button.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    if button.CreateMaskTexture and button.icon.AddMaskTexture then
        local round = button:CreateMaskTexture()
        round:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE",
            "CLAMPTOBLACKADDITIVE")
        round:SetAllPoints(button.icon)
        button.icon:AddMaskTexture(round)
    end
    local ring = button:CreateTexture(nil, "OVERLAY")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetSize(53, 53)
    ring:SetPoint("TOPLEFT")

    button:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then
            ns.UI.ToggleMissing()
        else
            ns.Options.Toggle()
        end
    end)
    button:SetScript("OnDragStart", function(self)
        GameTooltip:Hide()
        self:SetScript("OnUpdate", Follow)
    end)
    button:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)
    button:SetScript("OnEnter", Tooltip)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    M.Place()
    M.Changed()
    return button
end

-- Shown unless the player hid it with /wc minimap
function M.Changed()
    if button then button:SetShown(not ns.db.minimapHide) end
end

-- /wc minimap
function M.Command()
    ns.db.minimapHide = not ns.db.minimapHide or nil
    M.Make()
    M.Changed()
    ns.Say(ns.db.minimapHide and "the minimap button is hidden. /wc minimap brings it back."
        or "the minimap button is back.")
end
