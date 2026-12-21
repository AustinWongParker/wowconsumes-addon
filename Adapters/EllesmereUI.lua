-- WoW Consumes adapter: EllesmereUI Bags (standalone "EUI Bags", or part of EllesmereUI). Its
-- EUI_Bags.RegisterItemOverlayIcon(name, fn(button, data)) calls back as it paints each slot, with data.bag and
-- data.slot (bag 0 / slot 0 for placeholders); the buttons seen are remembered here, not on the buttons.
-- The window is EUI_MainBagFrame.

local _, ns = ...

local seen = setmetatable({}, { __mode = "k" })
local registered, refreshed = false, false

local function register()
    local eui = _G.EUI_Bags
    if registered or not (eui and eui.RegisterItemOverlayIcon) then
        return
    end
    registered = true
    eui.RegisterItemOverlayIcon("WowConsumes", function(button, data)
        if type(button) ~= "table" then
            return
        end
        if type(data) == "table" and type(data.slot) == "number" and data.slot > 0 then
            seen[button] = { data.bag, data.slot }
        else
            seen[button] = nil
        end
    end)
end

ns.AddAdapter({
    name = "EllesmereUI Bags",
    addons = { "EllesmereUIBags", "EllesmereUI" },
    order = 10,
    collect = function(add)
        register()
        if not ns.Visible(_G.EUI_MainBagFrame) then
            return
        end
        if not next(seen) and not refreshed and _G.EUI_Bags and _G.EUI_Bags.RefreshInventory then
            refreshed = true -- painted before we registered: ask for one repaint
            pcall(_G.EUI_Bags.RefreshInventory, _G.EUI_Bags)
        end
        for button, at in pairs(seen) do
            add(button, at[1], at[2])
        end
    end,
    anchor = function()
        return ns.Visible(_G.EUI_MainBagFrame)
    end,
})
