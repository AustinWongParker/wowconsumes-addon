-- WoW Consumes: the game calls it uses, each with a fallback, so it runs whether the client has the modern
-- C_Container / C_Item / C_AddOns calls (WoW Forever, retail) or only the old globals (Classic Era).

local _, ns = ...
local C = {}
ns.C = C

local C_Container, C_Item, C_AddOns = _G.C_Container, _G.C_Item, _G.C_AddOns

function C.IsAddOnLoaded(name)
    local ok, loaded
    if C_AddOns and C_AddOns.IsAddOnLoaded then
        ok, loaded = pcall(C_AddOns.IsAddOnLoaded, name)
    elseif _G.IsAddOnLoaded then
        ok, loaded = pcall(_G.IsAddOnLoaded, name)
    end
    return ok and loaded and true or false
end

-- The item ID in one bag slot, or nil if it's empty.
function C.ItemIDAt(bag, slot)
    if type(bag) ~= "number" or type(slot) ~= "number" then
        return nil
    end
    if C_Container and C_Container.GetContainerItemID then
        return C_Container.GetContainerItemID(bag, slot)
    end
    if _G.GetContainerItemID then
        return _G.GetContainerItemID(bag, slot)
    end
    local link = _G.GetContainerItemLink and _G.GetContainerItemLink(bag, slot)
    return link and tonumber(link:match("item:(%d+)"))
end

-- How many of an item are in the bags (not the bank).
function C.ItemCount(itemID)
    if C_Item and C_Item.GetItemCount then
        return C_Item.GetItemCount(itemID, false) or 0
    end
    return _G.GetItemCount and _G.GetItemCount(itemID, false) or 0
end

-- name, link, quality, icon; nil while the game hasn't loaded the item yet.
function C.ItemInfo(itemID)
    local name, link, quality, _, _, _, _, _, _, icon
    if C_Item and C_Item.GetItemInfo then
        name, link, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(itemID)
    elseif _G.GetItemInfo then
        name, link, quality, _, _, _, _, _, _, icon = _G.GetItemInfo(itemID)
    end
    if not icon then
        if C_Item and C_Item.GetItemIconByID then
            icon = C_Item.GetItemIconByID(itemID)
        elseif _G.GetItemIcon then
            icon = _G.GetItemIcon(itemID)
        end
    end
    return name, link, quality, icon
end

-- Asks the game to load an item, then calls done(itemID) once it has.
function C.LoadItem(itemID, done)
    if _G.Item and _G.Item.CreateFromItemID then
        local ok, item = pcall(_G.Item.CreateFromItemID, _G.Item, itemID)
        if ok and item and item.ContinueOnItemLoad and not (item.IsItemEmpty and item:IsItemEmpty()) then
            item:ContinueOnItemLoad(function() done(itemID) end)
            return
        end
    end
    -- No Item mixin: GET_ITEM_INFO_RECEIVED / ITEM_DATA_LOAD_RESULT (in Core.lua) call done for us.
    ns.waiting = ns.waiting or {}
    ns.waiting[itemID] = done
    if C_Item and C_Item.RequestLoadItemDataByID then
        pcall(C_Item.RequestLoadItemDataByID, itemID)
    else
        C.ItemInfo(itemID)
    end
end

function C.After(seconds, fn)
    if _G.C_Timer and _G.C_Timer.After then
        _G.C_Timer.After(seconds, fn)
    else
        local f, t = CreateFrame("Frame"), 0
        f:SetScript("OnUpdate", function(self, elapsed)
            t = t + elapsed
            if t >= seconds then
                self:SetScript("OnUpdate", nil)
                fn()
            end
        end)
    end
end

function C.OpenBags()
    if _G.OpenAllBags then
        pcall(_G.OpenAllBags)
    elseif _G.OpenBackpack then
        pcall(_G.OpenBackpack)
    end
end

-- Runs fn; on an error, says so once per source instead of letting it break the rest of the addon.
-- Returns true and fn's first result, or false.
local reported = {}
function C.Safe(source, fn, ...)
    local ok, result = pcall(fn, ...)
    if not ok then
        if not reported[source] then
            reported[source] = true
            print("|cffff7f00WoW Consumes:|r the " .. source .. " part hit an error and was skipped: " .. tostring(result))
        end
        return false
    end
    return true, result
end
