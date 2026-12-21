-- WoW Consumes adapter: ElvUI's bags. Its Bags module keeps BagFrame.Bags[bagID][slotID] = button, with
-- button.BagID and button.SlotID. The window is ElvUI_ContainerFrame. (If ElvUI's bags are turned off,
-- Blizzard's bags show and the Blizzard adapter handles them.)

local _, ns = ...

local function bagFrame()
    local E = type(_G.ElvUI) == "table" and _G.ElvUI[1]
    local B = E and E.GetModule and E:GetModule("Bags", true)
    return B and B.BagFrame
end

ns.AddAdapter({
    name = "ElvUI",
    addons = { "ElvUI" },
    order = 10,
    collect = function(add)
        local frame = ns.Visible(bagFrame())
        if not frame or type(frame.Bags) ~= "table" then
            return
        end
        for bagID, bag in pairs(frame.Bags) do
            if type(bag) == "table" then
                for slotID, button in pairs(bag) do
                    if type(slotID) == "number" and type(button) == "table" then
                        add(button, button.BagID or bagID, button.SlotID or slotID)
                    end
                end
            end
        end
    end,
    anchor = function()
        return ns.Visible(bagFrame()) or ns.Visible(_G.ElvUI_ContainerFrame)
    end,
})
