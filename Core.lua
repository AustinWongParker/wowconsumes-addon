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
    local unknown = ns.Use(plan)
    Say("imported " .. plan.boss .. ", " .. plan.spec .. " " .. plan.class .. "."
        .. (unknown > 0 and (" " .. unknown .. " on the list aren't known to this version, so they have no card.") or ""))
    ns.Options.Show()
    return true
end

-- Makes a plan (or nil) the Consumes list, which is also what glows in the bags.
function ns.SetPlan(plan)
    ns.db.import = plan and plan.raw
    ns.plan = plan
    ns.wanted = plan and Parse.wanted(plan)
    if not plan then ns.Highlight.Stop() end
    UI.Refresh()
    ns.Highlight.Changed()
end

-- Puts a plan on the cards as well. boss: {boss, spec} if it's one of the addon's own lists.
-- Returns how many of its consumes have no card because the addon doesn't know them.
function ns.Use(plan, boss)
    local picks, unknown = ns.Stack.FromPlan(plan)
    ns.Options.Replace(picks, boss) -- before the plan changes, so Undo can bring the old one back
    ns.SetPlan(plan)
    ns.Options.Changed()
    return unknown
end

-- The boss name in a list a player exported from their own cards
ns.SHARED = "Shared list"

-- The cards as a string to share: the same format as the site's, so anyone's Import reads it.
function ns.Export()
    local _, class = C.Class()
    local bring = {}
    for n, id in ipairs(ns.db.picks or {}) do
        bring[n] = { { id = id, qty = 1 } }
    end
    return Parse.build({ boss = ns.SHARED, class = class, spec = C.Spec() or "Any", top = 10, bring = bring })
end

-- A boss's list for the player's class and one spec, from Bosses.lua, or nil if the site had none.
function ns.BossPlan(entry, spec)
    local list = entry[3][(C.Class())]
    list = list and list[spec]
    if not list then return nil end
    local _, class = C.Class()
    local body = table.concat({ (entry[2]:gsub("[!;,/*|]", "")), class, spec, tostring(list[1]), list[2] }, ";")
    return Parse.parse("!" .. Parse.VERSION .. ";" .. body .. ";" .. Parse.checksum(body) .. "!")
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
    "/wc - open WoW Consumes Options: pick a boss or your own consumes, and import or export a list",
    "/wc list - show or hide the imported Consumes list",
    "/wc import - paste a list from wowconsumes.com or a friend (or /wc import <string>)",
    "/wc export - copy your cards as a string to share",
    "/wc glow - highlight the consumables in your bags (again to stop)",
    "/wc button - show or hide a movable Highlight button, for bag addons WoW Consumes can't attach to",
    "/wc reset - put the windows, button and reminder back to their first size and place",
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
    elseif cmd == "export" then
        ns.Options.Export()
    elseif cmd == "glow" or cmd == "highlight" then
        ns.Highlight.Toggle()
    elseif cmd == "button" then
        ns.db.floating = not ns.db.floating
        ns.Highlight.Changed()
        Say(ns.db.floating and "the Highlight button stays on screen; drag it where you like."
            or "the Highlight button shows only beside your bags.")
    elseif cmd == "reset" then
        ns.db.pos, ns.db.buttonPos, ns.db.reminderPos, ns.db.sizes = nil, nil, nil, nil
        ns.Options.Reset()
        ns.Reminder.Place()
        if UI.frame then
            UI.frame:ClearAllPoints()
            UI.frame:SetPoint("CENTER")
            UI.frame:SetSize(UI.WIDTH, UI.HEIGHT)
            UI.Refresh()
        end
        ns.Highlight.Changed()
    elseif cmd == "clear" then
        ns.db.boss = nil
        ns.SetPlan(nil)
        ns.Options.Changed()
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
