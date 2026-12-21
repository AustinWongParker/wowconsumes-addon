-- WoW Consumes adapter: Baganator. Its buttons are pooled and change slots as it sorts, so every pass walks the
-- open backpack window (Baganator_SingleViewBackpackViewFrame / Baganator_CategoryViewBackpackViewFrame, maybe
-- with a skin's suffix) and reads each button's item from button.BGR.itemID, or else its bag and slot.

local _, ns = ...

local windows, lookedAt = {}, -100

-- Baganator's backpack windows, found by name (skins add a suffix, so look through the globals now and then).
local function find()
    if GetTime() - lookedAt < 5 and #windows > 0 then
        return windows
    end
    lookedAt = GetTime()
    windows = {}
    for _, name in ipairs({ "Baganator_SingleViewBackpackViewFrame", "Baganator_CategoryViewBackpackViewFrame" }) do
        if type(_G[name]) == "table" then
            windows[#windows + 1] = _G[name]
        end
    end
    if #windows == 0 then
        for key, value in pairs(_G) do
            if type(key) == "string" and type(value) == "table" and key:find("^Baganator_")
                    and key:find("BackpackViewFrame") then
                windows[#windows + 1] = value
            end
        end
    end
    return windows
end

local function open()
    for _, w in ipairs(find()) do
        if ns.Visible(w) then
            return w
        end
    end
end

ns.AddAdapter({
    name = "Baganator",
    addons = { "Baganator" },
    order = 10,
    collect = function(add)
        for _, w in ipairs(find()) do
            if ns.Visible(w) then
                ns.Walk(w, function(button)
                    local info = button.BGR
                    if type(info) == "table" then
                        add(button, nil, nil, info.itemID or false)
                    elseif button.GetBagID or type(button.bagID) == "number" then
                        add(button)
                    end
                end)
            end
        end
    end,
    anchor = open,
})
