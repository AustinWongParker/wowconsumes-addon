-- WoW Consumes adapter: AdiBags. Pooled buttons AdiBagsItemButton1, 2, ... with .bag and .slot;
-- the backpack window is AdiBagsContainer1.

local _, ns = ...

ns.AddAdapter({
    name = "AdiBags",
    addons = { "AdiBags" },
    order = 10,
    collect = function(add)
        ns.AddNamed(function(button)
            add(button, button.bag, button.slot)
        end, "AdiBagsItemButton")
    end,
    anchor = function()
        return ns.Visible(_G.AdiBagsContainer1)
    end,
})
