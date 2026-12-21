-- WoW Consumes: saved data, events and the /wc command. Loaded last.

local addonName, ns = ...
local C, Parse, UI = ns.C, ns.Parse, ns.UI

local function Say(text)
    print("|cff33ff99WoW Consumes:|r " .. text)
end
ns.Say = Say

-- Checks a pasted string and, if it's good, saves it for this character. Returns true, or false and why not.
function ns.Import(text)
    local plan, err = Parse.parse(text)
    if not plan then
        return false, err
    end
    ns.db.import = plan.raw
    ns.plan = plan
    ns.wanted = Parse.wanted(plan)
    Say("imported " .. plan.boss .. ", " .. plan.spec .. " " .. plan.class .. ", Top " .. plan.top .. ".")
    UI.Show()
    UI.Refresh()
    ns.Highlight.Changed()
    return true
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("BAG_UPDATE_DELAYED")
pcall(events.RegisterEvent, events, "GET_ITEM_INFO_RECEIVED")
pcall(events.RegisterEvent, events, "ITEM_DATA_LOAD_RESULT")

events:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "ADDON_LOADED" and arg1 == addonName then
        WowConsumesCharDB = WowConsumesCharDB or {}
        ns.db = WowConsumesCharDB
        if ns.db.import then
            local plan = Parse.parse(ns.db.import)
            if plan then
                ns.plan = plan
                ns.wanted = Parse.wanted(plan)
            end
        end
    elseif event == "PLAYER_LOGIN" then
        ns.Highlight.Start()
        ns.Reminder.Start()
        C.Safe("options", ns.Options.Register)
    elseif event == "BAG_UPDATE_DELAYED" then
        UI.Refresh()
        ns.Highlight.Changed()
    elseif event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
        local done = ns.waiting and ns.waiting[arg1]
        if done then
            ns.waiting[arg1] = nil
            if arg2 ~= false then
                done(arg1)
            end
        end
    end
end)

local HELP = {
    "/wc - open WoW Consumes Options: pick your consumes, and Import a list from wowconsumes.com",
    "/wc list - show or hide the imported Consumes list",
    "/wc import - paste a string from wowconsumes.com (or /wc import <string>)",
    "/wc glow - highlight the consumables in your bags (again to stop)",
    "/wc button - show or hide a movable Highlight button, for bag addons WoW Consumes can't attach to",
    "/wc reset - put the window, button and reminder back where they started",
    "/wc clear - forget the imported list",
    "/wc reminder - turn the Raid Consumes reminder on or off (/wc reminder test shows it outside the raids)",
    "/wc reminder unlock - move the reminder (or click the lock at its top right); /wc reminder lock when done",
}

SLASH_WOWCONSUMES1 = "/wc"
SLASH_WOWCONSUMES2 = "/wowconsumes"
SlashCmdList.WOWCONSUMES = function(msg)
    msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local cmd, rest = msg:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    if cmd == "" or cmd == "show" or cmd == "options" or cmd == "config" or cmd == "settings" then
        ns.Options.Toggle()
    elseif cmd == "list" then
        UI.Toggle()
    elseif cmd == "import" then
        if rest ~= "" then
            local ok, err = ns.Import(rest)
            if not ok then
                Say(err)
            end
        else
            UI.ImportBox()
        end
    elseif cmd == "glow" or cmd == "highlight" then
        ns.Highlight.Toggle()
    elseif cmd == "button" then
        ns.db.floating = not ns.db.floating
        ns.Highlight.Changed()
        Say(ns.db.floating and "the Highlight button stays on screen; drag it where you like."
            or "the Highlight button shows only beside your bags.")
    elseif cmd == "reset" then
        ns.db.pos, ns.db.buttonPos, ns.db.reminderPos = nil, nil, nil
        ns.Reminder.Place()
        if UI.frame then
            UI.frame:ClearAllPoints()
            UI.frame:SetPoint("CENTER")
        end
        ns.Highlight.Changed()
    elseif cmd == "clear" then
        ns.db.import, ns.plan, ns.wanted = nil, nil, nil
        ns.Highlight.Stop()
        UI.Refresh()
        Say("forgot the imported list.")
    elseif cmd == "reminder" then
        ns.Reminder.Command(rest)
    elseif cmd == "bags" then
        Say("bag support found: " .. ns.Highlight.Describe())
    else
        for _, line in ipairs(HELP) do
            Say(line)
        end
    end
end
