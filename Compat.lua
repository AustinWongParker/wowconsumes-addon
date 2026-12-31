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

-- ---------------------------------------------------------------- the player's class and spec

-- WoW Forever keeps a class's three talent trees as three groups of one trait tree. Group ID -> the site's spec name.
local TREES = {
    [11328] = "Balance", [11347] = "Feral", [11340] = "Restoration",
    [11372] = "Beast Mastery", [11371] = "Marksmanship", [11370] = "Survival",
    [11582] = "Arcane", [11594] = "Fire", [11601] = "Frost",
    [11486] = "Holy", [11541] = "Protection", [11559] = "Retribution",
    [11608] = "Discipline", [11615] = "Holy", [11622] = "Shadow",
    [11580] = "Assassination", [11573] = "Combat", [11572] = "Subtlety",
    [11326] = "Elemental", [11363] = "Enhancement", [11362] = "Restoration",
    [11629] = "Affliction", [11636] = "Demonology", [11637] = "Destruction",
    [11650] = "Arms", [11657] = "Fury", [11670] = "Protection",
}
local SHREDDING_ATTACKS = 104945 -- the Feral talent that tells a cat (3 points) from a bear

local function ForeverSpec()
    local traits, config = _G.C_Traits, _G.C_ClassTalents.GetActiveConfigID()
    local info = config and traits.GetConfigInfo(config)
    local tree = info and info.treeIDs and info.treeIDs[1]
    if not tree then return nil end
    local ids = {}
    for _, g in ipairs(traits.GetGroupDisplayInfoByTreeID(tree) or {}) do
        if TREES[g.groupID] then ids[#ids + 1] = g.groupID end
    end
    local best, most = nil, 0
    for _, g in ipairs(#ids > 0 and traits.GetGroupCurrencyInfo(config, ids) or {}) do
        local spent = g.currencyInfos and g.currencyInfos[1] and g.currencyInfos[1].spent or 0
        if spent > most then best, most = TREES[g.traitNodeGroupID], spent end
    end
    if best == "Feral" then
        local node = traits.GetNodeInfo(config, SHREDDING_ATTACKS)
        if not (node and (node.ranksPurchased or 0) >= 3) then best = "Guardian" end
    end
    return best
end

local function ClassicSpec()
    local best, most = nil, 0
    for tab = 1, 3 do
        local a, b, c, _, e = _G.GetTalentTabInfo(tab)
        local name, spent = a, c
        if type(a) == "number" then name, spent = b, e end
        if (tonumber(spent) or 0) > most then best, most = name, tonumber(spent) end
    end
    return best and (best:gsub(" Combat$", "")) -- "Feral Combat", "Elemental Combat"; Rogue's is just "Combat"
end

-- The spec with the most talent points, by the site's name for it, or nil if none are spent or the game won't say.
function C.Spec()
    local read
    if _G.C_ClassTalents and _G.C_ClassTalents.GetActiveConfigID and _G.C_Traits
            and _G.C_Traits.GetGroupCurrencyInfo and _G.C_Traits.GetGroupDisplayInfoByTreeID then
        read = ForeverSpec
    elseif _G.GetTalentTabInfo then
        read = ClassicSpec
    end
    local ok, spec = pcall(read or function() end)
    return ok and spec or nil
end

-- "WARRIOR" and "Warrior": the class, never translated.
function C.Class()
    local _, token = UnitClass("player")
    return token, C.ClassName(token)
end

-- The addon's version, from its TOC file
function C.Version()
    local read = _G.C_AddOns and _G.C_AddOns.GetAddOnMetadata or _G.GetAddOnMetadata
    return read and read("WowConsumes", "Version") or ""
end

-- Auctionator's own icon, from its folder. Without Auctionator that picture isn't there: a hammer of the game's.
function C.AuctionatorIcon()
    local read = _G.C_AddOns and _G.C_AddOns.GetAddOnMetadata or _G.GetAddOnMetadata
    local ok, icon = pcall(read, "Auctionator", "IconTexture")
    return ok and icon or "Interface\\Icons\\INV_Hammer_15"
end

function C.ClassName(token)
    token = token or "Unknown"
    return token:sub(1, 1) .. token:sub(2):lower()
end
