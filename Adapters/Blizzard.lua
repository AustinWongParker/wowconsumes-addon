-- WoW Consumes adapter: Blizzard's own bags, separate (ContainerFrame1-13) and combined (ContainerFrameCombinedBags).
-- Always on; it lists nothing while a bag addon has hidden these frames.

local _, ns = ...

local function shown(frame)
    return frame and frame.IsShown and frame:IsShown() and frame
end

local function frames()
    local list = {}
    local combined = shown(_G.ContainerFrameCombinedBags)
    if combined then
        list[#list + 1] = combined
    end
    for i = 1, (_G.NUM_CONTAINER_FRAMES or 13) do
        local f = shown(_G["ContainerFrame" .. i])
        if f then
            list[#list + 1] = f
        end
    end
    return list
end

ns.AddAdapter({
    name = "Blizzard bags",
    order = 90,
    collect = function(add)
        for _, frame in ipairs(frames()) do
            if frame.EnumerateValidItems then
                -- Modern bags (WoW Forever, retail): buttons know their bag (GetBagID) and slot (GetID).
                for _, button in frame:EnumerateValidItems() do
                    add(button)
                end
            else
                -- Older bags: ContainerFrame<n>Item<m>, the frame's ID is the bag, the button's ID the slot.
                local name, bag = frame:GetName(), frame:GetID()
                for j = 1, (frame.size or 36) do
                    local button = name and _G[name .. "Item" .. j]
                    if button then
                        add(button, bag, button:GetID())
                    end
                end
            end
        end
    end,
    anchor = function()
        return shown(_G.ContainerFrameCombinedBags) or shown(_G.ContainerFrame1) or frames()[1]
    end,
})
