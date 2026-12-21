-- WoW Consumes adapter: any other bag addon. Used only when no other adapter found a shown item button.
-- Looks through all frames (at most every 2 seconds, and only while highlighting) for item buttons that say
-- which bag they belong to (GetBagID, .bagID or .bag). Without a frame to dock to, the button beside the bags
-- doesn't show: /wc button puts a movable one on screen instead.

local _, ns = ...

local cache, scannedAt = {}, -10

local function isBagSlotButton(button)
    -- The equipped-bag slots on the bag bar also have GetBagID: skip them.
    local name = button.GetName and button:GetName() or ""
    return name:find("Bag%d*Slot$") or name:find("^CharacterBag") or name:find("ReagentBag")
end

local function looksLikeItemButton(f)
    if type(f) ~= "table" or not f.GetObjectType then
        return false
    end
    local kind = f:GetObjectType()
    if kind ~= "Button" and kind ~= "ItemButton" and kind ~= "CheckButton" then
        return false
    end
    if not (f.GetBagID or type(f.bagID) == "number" or type(f.bag) == "number") then
        return false
    end
    return not isBagSlotButton(f)
end

local function scan()
    cache = {}
    if not _G.EnumerateFrames then
        return
    end
    local f = EnumerateFrames()
    while f do
        if looksLikeItemButton(f) then
            cache[#cache + 1] = f
        end
        f = EnumerateFrames(f)
    end
end

ns.AddAdapter({
    name = "Other bag addons",
    order = 100,
    fallback = true,
    collect = function(add)
        local now = GetTime()
        if now - scannedAt > 2 then
            scannedAt = now
            scan()
        end
        for _, button in ipairs(cache) do
            add(button)
        end
    end,
})
