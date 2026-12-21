-- WoW Consumes adapter: OneWoW Bags. Its API calls back with (button, bagID, slotID) whenever it draws a
-- button; the buttons seen are remembered here. The window is OneWoW_BagsMainWindow.

local _, ns = ...

local seen = setmetatable({}, { __mode = "k" })
local registered = false

local function register()
    local api = _G.OneWoW_Bags_API
    if registered or not (api and api.RegisterItemButtonCallback) then
        return
    end
    registered = true
    api.RegisterItemButtonCallback("WowConsumes", function(button, bag, slot)
        if type(button) == "table" then
            seen[button] = { bag, slot }
        end
    end)
    if api.FireCallbacksOnAllButtons then
        pcall(api.FireCallbacksOnAllButtons)
    end
end

ns.AddAdapter({
    name = "OneWoW Bags",
    addons = { "OneWoW_Bags" },
    order = 10,
    collect = function(add)
        register()
        if not ns.Visible(_G.OneWoW_BagsMainWindow) then
            return
        end
        for button, at in pairs(seen) do
            add(button, at[1], at[2])
        end
    end,
    anchor = function()
        return ns.Visible(_G.OneWoW_BagsMainWindow)
    end,
})
