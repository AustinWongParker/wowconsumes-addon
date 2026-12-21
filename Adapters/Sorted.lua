-- WoW Consumes adapter: Sorted. Its source isn't public, so this is a best guess: walk its main window
-- (SortedFrame or SortedPrimaryFrame) for item buttons that say their bag and slot. If that finds nothing,
-- the "Other bag addons" search still runs.

local _, ns = ...

local function window()
    return ns.Visible(_G.SortedFrame) or ns.Visible(_G.SortedPrimaryFrame) or ns.Visible(_G.SortedMainFrame)
end

ns.AddAdapter({
    name = "Sorted",
    addons = { "Sorted" },
    order = 10,
    collect = function(add)
        local frame = window()
        if frame then
            ns.Walk(frame, function(button)
                if button.GetBagID or type(button.bagID) == "number" or type(button.bag) == "number" then
                    add(button)
                end
            end)
        end
    end,
    anchor = window,
})
