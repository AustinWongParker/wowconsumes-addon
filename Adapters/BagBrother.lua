-- WoW Consumes adapters: Bagnon and Combuctor, which share the BagBrother framework.
-- Their inventory window is Addon.Frames:Get("inventory"); its ItemGroup.byBag[bag][slot] holds the buttons.
-- Buttons are named <Addon>ContainerItem1, 2, ... (searched by name if the tables aren't there).
-- A window showing another character's bags (button:IsCached()) is left alone.

local _, ns = ...

local function inventory(addon)
    local frames = addon and addon.Frames
    if frames and frames.Get then
        local ok, frame = pcall(frames.Get, frames, "inventory")
        if ok and type(frame) == "table" then
            return frame
        end
    end
end

local function make(title, folder)
    ns.AddAdapter({
        name = title,
        addons = { folder },
        order = 10,
        collect = function(add)
            local addon = _G[folder]
            local frame = ns.Visible(inventory(addon))
            local function addButton(button, bag)
                if button.IsCached and button:IsCached() then
                    return -- another character's bags
                end
                if bag == nil then
                    bag = type(button.bag) == "number" and button.bag
                        or (button.GetBag and button:GetBag()) or nil
                end
                add(button, bag, button.GetID and button:GetID() or nil)
            end
            local group = frame and frame.ItemGroup
            if group and type(group.byBag) == "table" then
                for bag, slots in pairs(group.byBag) do
                    if type(slots) == "table" then
                        for _, button in pairs(slots) do
                            if type(button) == "table" then
                                addButton(button, type(bag) == "number" and bag or nil)
                            end
                        end
                    end
                end
                return
            end
            if group and type(group.buttons) == "table" then
                for _, button in pairs(group.buttons) do
                    if type(button) == "table" then
                        addButton(button)
                    end
                end
                return
            end
            ns.AddNamed(function(button) addButton(button) end, folder .. "ContainerItem")
        end,
        anchor = function()
            return ns.Visible(inventory(_G[folder])) or ns.Visible(_G[folder .. "Inventory1"])
        end,
    })
end

make("Bagnon", "Bagnon")
make("Combuctor", "Combuctor")
