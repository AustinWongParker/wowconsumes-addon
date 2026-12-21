-- Pretend versions of each bag addon, shaped the way its adapter expects (see Adapters/), for tests/test_addon.lua.
-- Each entry: loaded = the addon folders the game would report, make(stub, bags) = makes the window and buttons
-- for bags 0-1, slots 1-6, sets WC_OPEN / WC_CLOSE, and returns { {button=, bag=, slot=}, ... }.

local fakes = {}

-- A window (hidden until WC_OPEN) and 12 buttons in it, each made by button(window, bag, slot, i).
local function grid(stub, windowName, button)
    local window = CreateFrame("Frame", windowName, UIParent)
    window:Hide()
    local list = {}
    local i = 0
    for bag = 0, 1 do
        for slot = 1, 6 do
            i = i + 1
            list[#list + 1] = { button = button(window, bag, slot, i), bag = bag, slot = slot }
        end
    end
    WC_OPEN = function() window:Show() end
    WC_CLOSE = function() window:Hide() end
    return list, window
end

-- GetChildren for walking adapters: the stub keeps a parent pointer only.
local function children(frame, kids)
    frame.GetChildren = function() return unpack(kids) end
end

fakes.Bagnon = { loaded = { Bagnon = true, BagBrother = true }, make = function(stub)
    local list, window = grid(stub, "BagnonInventory1", function(window, bag, slot)
        local b = CreateFrame("Button", nil, window)
        b.bag = bag
        b:SetID(slot)
        b.IsCached = function() return false end
        return b
    end)
    local byBag = {}
    for _, e in ipairs(list) do
        byBag[e.bag] = byBag[e.bag] or {}
        byBag[e.bag][e.slot] = e.button
    end
    window.ItemGroup = { byBag = byBag }
    Bagnon = { Frames = { Get = function(_, id) return id == "inventory" and window or nil end } }
    return list
end }

fakes.Combuctor = { loaded = { Combuctor = true }, make = function(stub)
    -- No Frames table: found by name, CombuctorContainerItem1, 2, ...
    Combuctor = {}
    return grid(stub, "CombuctorInventory1", function(window, bag, slot, i)
        local b = CreateFrame("Button", "CombuctorContainerItem" .. i, window)
        b.GetBag = function() return bag end
        b:SetID(slot)
        return b
    end)
end }

fakes.Baganator = { loaded = { Baganator = true }, make = function(stub, bags)
    local kids = {}
    local list, window = grid(stub, "Baganator_CategoryViewBackpackViewFrameblizzard", function(window, bag, slot)
        local holder = CreateFrame("Frame", nil, window)
        local b = CreateFrame("ItemButton", nil, holder)
        children(holder, { b })
        kids[#kids + 1] = holder
        -- BGR.itemID follows the pretend bags, as Baganator's does after a refresh.
        b.BGR = setmetatable({}, { __index = function(_, k) if k == "itemID" then return bags[bag] and bags[bag][slot] end end })
        return b
    end)
    children(window, kids)
    return list
end }

fakes.ArkInventory = { loaded = { ArkInventory = true }, make = function(stub)
    local list = grid(stub, "ARKINV_Frame1", function(window, bag, slot)
        local b = CreateFrame("Button", nil, window)
        b.ARK_Data = { loc_id = 1, blizzard_id = bag, slot_id = slot }
        return b
    end)
    ArkInventory = { Const = { Location = { Bag = 1 } }, API = {
        LocationIsOffline = function() return false end,
        ItemFrameLoadedIterate = function()
            local i = 0
            return function()
                i = i + 1
                if list[i] then return "f" .. i, list[i].button, 1 end
            end
        end,
    } }
    return list
end }

fakes.AdiBags = { loaded = { AdiBags = true }, make = function(stub)
    return grid(stub, "AdiBagsContainer1", function(window, bag, slot, i)
        local b = CreateFrame("Button", "AdiBagsItemButton" .. i, window)
        b.bag, b.slot = bag, slot
        return b
    end)
end }

fakes.BetterBags = { loaded = { BetterBags = true }, make = function(stub)
    local list = grid(stub, "BetterBagsBagBackpack", function(window, bag, slot)
        return CreateFrame("ItemButton", nil, window)
    end)
    local items = {}
    for _, e in ipairs(list) do
        local data = { bagid = e.bag, slotid = e.slot }
        items[e.bag .. "_" .. e.slot] = { button = e.button, GetItemData = function() return data end }
    end
    local addon = { Bags = { Backpack = { currentView = { itemsByBagAndSlot = items } } } }
    LibStub = function(name)
        return name == "AceAddon-3.0" and { GetAddon = function(_, n) return n == "BetterBags" and addon or nil end } or nil
    end
    return list
end }

fakes.Inventorian = { loaded = { Inventorian = true }, make = function(stub)
    return grid(stub, "InventorianBagFrame", function(window, bag, slot, i)
        local b = CreateFrame("Button", "InventorianItemButton" .. i, window)
        b.bag, b.slot = bag, slot
        return b
    end)
end }

fakes.Sorted = { loaded = { Sorted = true }, make = function(stub)
    local kids = {}
    local list, window = grid(stub, "SortedFrame", function(window, bag, slot)
        local b = CreateFrame("Button", nil, window)
        b.bagID, b.slotID = bag, slot
        kids[#kids + 1] = b
        return b
    end)
    children(window, kids)
    return list
end }

fakes.LiteBag = { loaded = { LiteBag = true }, make = function(stub)
    local kids = {}
    local list, window = grid(stub, "LiteBagBackpack", function(window, bag, slot)
        local b = CreateFrame("ItemButton", nil, window)
        b.GetBagID = function() return bag end
        b:SetID(slot)
        kids[#kids + 1] = b
        return b
    end)
    children(window, kids)
    return list
end }

fakes.ElvUI = { loaded = { ElvUI = true }, make = function(stub)
    local list, window = grid(stub, "ElvUI_ContainerFrame", function(window, bag, slot)
        local b = CreateFrame("Button", nil, window)
        b.BagID, b.SlotID = bag, slot
        return b
    end)
    window.Bags = {}
    for _, e in ipairs(list) do
        window.Bags[e.bag] = window.Bags[e.bag] or {}
        window.Bags[e.bag][e.slot] = e.button
    end
    local B = { BagFrame = window }
    ElvUI = { { GetModule = function(_, name) return name == "Bags" and B or nil end } }
    return list
end }

fakes.EllesmereUI = { loaded = { EllesmereUIBags = true, EllesmereUI = true }, make = function(stub)
    local list = grid(stub, "EUI_MainBagFrame", function(window, bag, slot)
        return CreateFrame("Button", nil, window)
    end)
    local callbacks = {}
    EUI_Bags = {
        RegisterItemOverlayIcon = function(name, fn) callbacks[name] = fn end,
        RefreshInventory = function()
            for _, fn in pairs(callbacks) do
                for _, e in ipairs(list) do fn(e.button, { bag = e.bag, slot = e.slot }) end
                fn(CreateFrame("Button"), { bag = 0, slot = 0 }) -- a placeholder: ignored
            end
        end,
    }
    return list
end }

fakes.OneWoWBags = { loaded = { OneWoW_Bags = true }, make = function(stub)
    local list = grid(stub, "OneWoW_BagsMainWindow", function(window, bag, slot)
        return CreateFrame("Button", nil, window)
    end)
    local callbacks = {}
    OneWoW_Bags_API = {
        RegisterItemButtonCallback = function(name, fn) callbacks[name] = fn end,
        FireCallbacksOnAllButtons = function()
            for _, fn in pairs(callbacks) do
                for _, e in ipairs(list) do fn(e.button, e.bag, e.slot) end
            end
        end,
    }
    return list
end }

-- An addon WoW Consumes doesn't know: found by the "Other bag addons" search through all frames.
fakes.Unknown = { loaded = {}, noAnchor = true, make = function(stub)
    local list = grid(stub, "SomeBagsWindow", function(window, bag, slot)
        local b = CreateFrame("Button", nil, window)
        b.GetBagID = function() return bag end
        b:SetID(slot)
        return b
    end)
    EnumerateFrames = function(after)
        local i = 0
        if after then
            for k, f in ipairs(stub.frames) do if f == after then i = k end end
        end
        return stub.frames[i + 1]
    end
    return list
end }

return fakes
