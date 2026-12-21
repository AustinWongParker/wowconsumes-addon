-- WoW Consumes adapter: LiteBag. It shows Blizzard's own combined bag (ContainerFrameCombinedBags) and its
-- buttons, which the Blizzard adapter already handles; older LiteBag versions had their own LiteBagBackpack
-- window, walked here.

local _, ns = ...

ns.AddAdapter({
    name = "LiteBag",
    addons = { "LiteBag" },
    order = 10,
    collect = function(add)
        local frame = ns.Visible(_G.LiteBagBackpack) or ns.Visible(_G.LiteBagInventory)
        if frame then
            ns.Walk(frame, function(button)
                if button.GetBagID then
                    add(button)
                end
            end)
        end
    end,
    anchor = function()
        return ns.Visible(_G.LiteBagBackpack) or ns.Visible(_G.LiteBagInventory)
            or ns.Visible(_G.ContainerFrameCombinedBags)
    end,
})
