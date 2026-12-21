-- WoW Consumes adapter: Inventorian. Pooled buttons InventorianItemButton1, 2, ... with .bag and .slot;
-- the window is InventorianBagFrame.

local _, ns = ...

ns.AddAdapter({
    name = "Inventorian",
    addons = { "Inventorian" },
    order = 10,
    collect = function(add)
        ns.AddNamed(function(button)
            add(button, button.bag, button.slot) -- hidden ones (closed bank, unused) are skipped
        end, "InventorianItemButton")
    end,
    anchor = function()
        return ns.Visible(_G.InventorianBagFrame)
    end,
})
