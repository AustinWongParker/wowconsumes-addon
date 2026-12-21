-- WoW Consumes adapter: BetterBags. The backpack's current view lists its items in itemsByBagAndSlot; each item
-- has a button and GetItemData() with .bagid and .slotid. The window is BetterBagsBagBackpack.

local _, ns = ...

local function backpack()
    local LibStub = _G.LibStub
    local ace = LibStub and LibStub("AceAddon-3.0", true)
    local addon = ace and ace:GetAddon("BetterBags", true)
    return addon and addon.Bags and addon.Bags.Backpack
end

ns.AddAdapter({
    name = "BetterBags",
    addons = { "BetterBags" },
    order = 10,
    collect = function(add)
        if not ns.Visible(_G.BetterBagsBagBackpack) then
            return
        end
        local bag = backpack()
        local view = bag and bag.currentView
        local items = view and view.itemsByBagAndSlot
        if type(items) == "table" then
            for _, item in pairs(items) do
                local data = (item.GetItemData and item:GetItemData()) or item.currentData or item.data
                local button = item.button or item.frame
                if type(button) == "table" and type(data) == "table" then
                    add(button, data.bagid, data.slotid)
                end
            end
            return
        end
        -- No view table (changed internals): its buttons are BetterBagsItemButton1, 2, ... in holders whose ID is the bag.
        ns.AddNamed(add, "BetterBagsItemButton")
    end,
    anchor = function()
        return ns.Visible(_G.BetterBagsBagBackpack)
    end,
})
