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

-- Makes a plan (or nil) the list: what What Am I Missing? checks, and what glows in the bags.
function ns.SetPlan(plan)
    ns.db.import = plan and plan.raw
    ns.plan = plan
    ns.wanted = plan and Parse.wanted(plan)
    if not plan then ns.Highlight.Stop() end
    UI.Refresh()
    ns.Highlight.Changed()
end

-- Puts a plan on the cards as well. boss: {boss, spec} if it's one of the addon's own lists.
-- base: if it's from bosses, what they take before the raid's length and wipes (Raid.lua).
-- Returns how many of its consumes have no card because the addon doesn't know them.
function ns.Use(plan, boss, base)
    local picks, unknown = ns.Stack.FromPlan(plan)
    ns.Options.Replace(picks, boss, base) -- before the plan changes, so Undo can bring the old one back
    ns.SetPlan(ns.Raid.Count(plan, base))
    ns.Options.Changed()
    return unknown
end

-- The boss name in a list made from a player's own cards: here, and once exported to someone else
ns.MINE, ns.SHARED = "Your list", "Shared list"

-- Makes the list again from the cards, after the player changed them. Amounts, and what else would do for
-- each one, carry over from the list before.
function ns.FromCards()
    local picks, known, picked = ns.db.picks or {}, {}, {}
    if #picks == 0 then
        ns.db.base = nil
        ns.SetPlan(nil)
        return
    end
    for _, id in ipairs(picks) do picked[id] = true end
    for _, alts in ipairs(ns.plan and ns.plan.bring or {}) do
        for _, a in ipairs(alts) do known[a.id] = known[a.id] or { qty = a.qty, alts = alts } end
    end
    local bring = {}
    for n, id in ipairs(picks) do
        local was = known[id]
        bring[n] = { { id = id, qty = was and was.qty or 1 } }
        for _, a in ipairs(was and was.alts or {}) do
            if not picked[a.id] then table.insert(bring[n], { id = a.id, qty = a.qty }) end
        end
    end
    local _, class = C.Class()
    ns.SetPlan(ns.Raid.Count(Parse.parse(Parse.build({ boss = ns.MINE, class = class, spec = C.Spec() or "Any",
        top = 10, bring = bring })), ns.db.base))
end

-- What a list is for, in words
function ns.Title(plan)
    local custom = ns.Custom.On()
    local mine = custom or plan.boss == ns.MINE or plan.boss == ns.SHARED
    return (custom or plan.boss) .. (plan.spec ~= "Any" and "  ·  " .. plan.spec or "  · ") .. " " .. plan.class
        .. (mine and "" or "  ·  Top " .. plan.top)
end

-- The cards as a string to share: the same format as the site's, so anyone's Import reads it.
function ns.Export()
    local _, class = C.Class()
    local bring = {}
    for n, id in ipairs(ns.db.picks or {}) do
        bring[n] = { { id = id, qty = 1 } }
    end
    local spec = C.Spec() or "Any"
    if ns.db.boss and ns.db.boss.class and ns.plan then class, spec = ns.plan.class, ns.plan.spec end -- another class's
    return Parse.build({ boss = ns.SHARED, class = class, spec = spec, top = 10, bring = bring })
end

-- A boss's list for one spec, of the player's class or another ("PRIEST"), from Bosses.lua, or nil if the site had none.
function ns.BossPlan(entry, spec, token)
    token = token or (C.Class())
    local list = entry[3][token]
    list = list and list[spec]
    if not list then return nil end
    local class = C.ClassName(token)
    local body = table.concat({ (entry[2]:gsub("[!;,/*|]", "")), class, spec, tostring(list[1]), list[2] }, ";")
    return Parse.parse("!" .. Parse.VERSION .. ";" .. body .. ";" .. Parse.checksum(body) .. "!")
end

-- One list for several bosses (entries from Bosses.lua). Where two bosses take the same consume, or one that would do
-- for the other, it's in there once, with the amounts added up. label: what to call it. The second value is for
-- Raid.lua, to work the amounts out for the raid's length and wipes.
function ns.BossesPlan(entries, spec, label, token)
    if #entries == 1 then
        local plan = ns.BossPlan(entries[1], spec, token)
        return plan, plan and ns.Raid.Base(plan, { plan })
    end
    local each = {}
    local out = { boss = label, spec = spec, top = 0, bring = {}, optional = {} }
    local function same(group, alts)
        for _, a in ipairs(group) do
            if a.id == alts[1].id then return true end
        end
        for _, a in ipairs(alts) do
            if a.id == group[1].id then return true end
        end
    end
    local function add(list, groups)
        local before = #list -- a boss's own groups stay apart
        for _, alts in ipairs(groups) do
            local into
            for n = 1, before do into = into or same(list[n], alts) and list[n] or nil end
            if not into then
                into = {}
                list[#list + 1] = into
            end
            -- An item only some of the bosses list counts as much as the best one does for the others.
            local sofar, here = into[1] and into[1].qty or 0, {}
            for _, a in ipairs(alts) do here[a.id] = a.qty end
            for _, b in ipairs(into) do
                b.qty = b.qty + (here[b.id] or alts[1].qty)
                here[b.id] = nil
            end
            for _, a in ipairs(alts) do
                if here[a.id] then into[#into + 1] = { id = a.id, qty = sofar + a.qty } end
            end
        end
    end
    for _, entry in ipairs(entries) do
        local plan = ns.BossPlan(entry, spec, token)
        if plan then
            each[#each + 1] = plan
            out.class, out.top = plan.class, math.max(out.top, plan.top)
            add(out.bring, plan.bring)
            add(out.optional, plan.optional)
        end
    end
    -- What one boss needs isn't optional for the raid.
    for n = #out.optional, 1, -1 do
        for _, group in ipairs(out.bring) do
            if same(group, out.optional[n]) then
                table.remove(out.optional, n)
                break
            end
        end
    end
    if not out.class then return nil end
    local plan = Parse.parse(Parse.build(out))
    return plan, ns.Raid.Base(plan, each)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("BAG_UPDATE_DELAYED")
pcall(events.RegisterEvent, events, "UNIT_AURA")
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
        C.Safe("minimap", ns.Minimap.Make)
        -- A list that isn't what's on the cards (they were changed in a version before 1.2.2)
        if table.concat(ns.plan and ns.Stack.FromPlan(ns.plan) or {}, ",") ~= table.concat(ns.db.picks, ",") then
            ns.db.boss = nil
            ns.FromCards()
        end
        C.Safe("raid", ns.Raid.Upgrade)
        C.Safe("options", ns.Options.Register)
    elseif event == "BAG_UPDATE_DELAYED" then
        UI.Refresh()
        ns.Highlight.Changed()
    elseif event == "UNIT_AURA" then
        -- Sitting down to eat, or getting up
        if arg1 == "player" and ns.db then
            local eating = ns.Reminder.Eating() ~= nil
            if eating ~= (ns.eating or false) then
                ns.eating = eating
                UI.Refresh()
            end
        end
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
    "/wc list - show or hide What Am I Missing?: what you're short of from your list, and how many more to get",
    "/wc bosses - pick a boss, and the icons and your list change to what it takes (or right-click an icon)",
    "/wc import - paste a list from wowconsumes.com or a friend (or /wc import <string>)",
    "/wc export - copy your cards as a string to share",
    "/wc glow - highlight the consumables in your bags (again to stop)",
    "/wc button - show or hide a movable Highlight button, for bag addons WoW Consumes can't attach to",
    "/wc minimap - show or hide the minimap button",
    "/wc reset - put the windows, tabs, buttons and icons back to their first size and place",
    "/wc clear - empty your cards",
    "/wc icons - turn the icons for missing consumes on or off (/wc icons test shows what they look like)",
    "/wc icons unlock - move the icons (or click the lock at their top right); /wc icons lock when done",
}

SLASH_WOWCONSUMES1 = "/wc"
SLASH_WOWCONSUMES2 = "/wowconsumes"
SlashCmdList.WOWCONSUMES = function(msg)
    msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local cmd, rest = msg:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    if cmd == "" or cmd == "show" or cmd == "options" or cmd == "config" or cmd == "settings" then
        ns.Options.Toggle()
    elseif cmd == "list" or cmd == "missing" then
        UI.ToggleMissing()
    elseif cmd == "bosses" or cmd == "boss" then
        ns.Menu.ToggleBosses()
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
        ns.db.pos, ns.db.buttonPos, ns.db.reminderPos, ns.db.sizes, ns.db.tabs = nil, nil, nil, nil, nil
        ns.db.miniPos, ns.db.minimapAngle, ns.db.iconGap, ns.db.showAt = nil, nil, nil, nil
        ns.Minimap.Place()
        ns.Options.Reset()
        ns.Reminder.Place()
        ns.Reminder.Update()
        UI.ResetMissing()
        ns.Menu.Reset()
        ns.Highlight.Changed()
    elseif cmd == "clear" then
        ns.Menu.Clear()
    elseif cmd == "minimap" then
        ns.Minimap.Command()
    elseif cmd == "icons" or cmd == "reminder" then -- its name before 1.3.1
        ns.Reminder.Command(rest)
    elseif cmd == "bags" then
        Say("bag support found: " .. ns.Highlight.Describe())
    else
        for _, line in ipairs(HELP) do
            Say(line)
        end
    end
end
