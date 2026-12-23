-- Loads the whole addon into tests/wow_stub.lua's pretend client and clicks through it: import, the window,
-- highlighting in Blizzard's bags and in each bag addon's adapter. Catches Lua errors, not layout problems.
--     lua tests/test_addon.lua        (from the addon folder, Lua 5.1)

local dir = WC_DIR or (arg and arg[0] and arg[0]:match("^(.-)[^/\\]*$") .. "../") or "./"
local stub = assert(loadfile(dir .. "tests/wow_stub.lua"))()
stub.loaded = WC_LOADED or {}

local passed = 0
local function check(name, cond, detail)
    if not cond then
        error("FAILED: " .. name .. (detail and (": " .. tostring(detail)) or ""), 2)
    end
    passed = passed + 1
end

-- Each bag addon's pretend buttons are made by WC_FAKE_BAGS[addon](stub, bags) in test_addon.py's list,
-- or by the Blizzard maker below.
local bags = { [0] = { [1] = 13452, [2] = 9206, [3] = 4306 }, [1] = { [1] = 12820, [5] = 13461 } }
stub.bags = bags

local ns = stub.load(dir, WC_TOC or "WowConsumes.toc")
check("loaded", ns.Parse and ns.UI and ns.Highlight and ns.Import)

stub.fire("ADDON_LOADED", "WowConsumes")
check("saved variables made", type(WowConsumesCharDB) == "table")
stub.fire("PLAYER_LOGIN")

-- Pretend bag buttons: either an adapter's own maker, or Blizzard's combined bag.
local buttons
if WC_MAKE_BAGS then
    buttons = WC_MAKE_BAGS(stub, bags)
else
    local combined = CreateFrame("Frame", "ContainerFrameCombinedBags", UIParent)
    combined:Hide()
    buttons = {}
    for bag = 0, 1 do
        for slot = 1, 6 do
            local b = CreateFrame("ItemButton", nil, combined)
            b:SetID(slot)
            b.GetBagID = function() return bag end
            buttons[#buttons + 1] = { button = b, bag = bag, slot = slot }
        end
    end
    function combined:EnumerateValidItems()
        local i = 0
        return function()
            i = i + 1
            if buttons[i] then return i, buttons[i].button end
        end
    end
    WC_OPEN = function() combined:Show() end
    WC_CLOSE = function() combined:Hide() end
end

-- Slash commands with nothing imported.
SlashCmdList.WOWCONSUMES("")
check("/wc opens Options first", WowConsumesOptions and WowConsumesOptions:IsShown()
    and not (WowConsumesFrame and WowConsumesFrame:IsShown()))
WowConsumesOptions.list:Click()
check("its Consumes list button opens the list", WowConsumesFrame and WowConsumesFrame:IsShown())
SlashCmdList.WOWCONSUMES("list")
check("/wc list toggles it", not WowConsumesFrame:IsShown())
SlashCmdList.WOWCONSUMES("list")
SlashCmdList.WOWCONSUMES("clear")
SlashCmdList.WOWCONSUMES("glow")
check("glow without a list says so", stub.printed[#stub.printed]:find("pick a boss or import a list first"))

-- A bad import keeps the box open with the reason.
SlashCmdList.WOWCONSUMES("import")
check("import box", WowConsumesImport and WowConsumesImport:IsShown())
WowConsumesImport.edit:SetText("nonsense")
ns.UI.DoImport()
check("bad import refused", WowConsumesImport:IsShown() and WowConsumesImport.error:GetText():find("isn't a WoW Consumes"))

-- A good one.
local good = ns.Parse.build({ boss = "Chillhowl", class = "Warrior", spec = "Fury", top = 10,
    bring = { { { id = 13452, qty = 1 } }, { { id = 9206, qty = 1 }, { id = 12820, qty = 2 } }, { { id = 99999, qty = 1 } } },
    optional = { { { id = 13461, qty = 1 } } } })
WowConsumesImport.edit:SetText("  " .. good .. "\n")
ns.UI.DoImport()
check("good import closes the box", not WowConsumesImport:IsShown())
check("saved per character", WowConsumesCharDB.import == good)
check("window shows the source", WowConsumesFrame.source:GetText():find("Chillhowl"))
local text = {}
for _, line in ipairs(WowConsumesFrame.lines) do
    if line:IsShown() then text[#text + 1] = line.name:GetText() .. " | " .. line.count:GetText() .. " | " .. line.mark:GetText() end
end
local all = table.concat(text, "\n")
check("bring header", all:find("Bring"))
check("optional header", all:find("Optional"))
check("alternative shown as or", all:find("or|r |cffffffffItem Name 12820"), all)
check("loading name", all:find("Item 99999 %(loading%)"), all)
check("says how many more to get", all:find("Get 1 more|r  |cffa3abb5%(0/1%)"), all)
check("a covered choice isn't flagged", all:find("not needed  %(1/2%)|r | \n"), all)
check("ready says so", all:find("Ready|r"), all)
check("short row glows", (function()
    for _, line in ipairs(WowConsumesFrame.lines) do
        if line:IsShown() and line.short:IsShown() then return true end
    end
end)())
check("the glow pulses slowly: 1.6 s each way (1.5.0)", WowConsumesFrame.lines[1].fade:GetDuration() == 1.6)
check("summary says how short", WowConsumesFrame.source:GetText():find("Short of %d+ of %d+"), WowConsumesFrame.source:GetText())
check("ready mark", all:find("tick%.tga"))
check("missing mark", all:find("cross%.tga"))

-- Hovering a line shows the item's tooltip.
WowConsumesFrame.lines[2]._scripts.OnEnter(WowConsumesFrame.lines[2])

-- Highlight with the bags closed opens them.
local opened = stub.bagsOpened or 0
local said = #stub.printed
ns.Highlight.Toggle()
check("highlight on", ns.Highlight.active)
-- It says what's still to get: 13452 and 9206 (for 9206 or 12820) are in the bags, 99999 isn't.
local report = table.concat(stub.printed, "\n", said + 1)
check("says how short", report:find("short of 1 of 3"), report)
check("says what to get and how many", report:find("1 x Item 99999  %(have 0 of 1%)"), report)
check("leaves out what's there", not report:find("13452") and not report:find("9206"), report)
check("bags opened", (stub.bagsOpened or 0) == opened + 1)
WC_OPEN()
stub.tick(0.3)
stub.runTimers()

local function overlay(entry) return ns.Highlight.overlays[entry.button] end
local glowing, dimmed = 0, 0
for _, entry in ipairs(buttons) do
    local o = overlay(entry)
    check("overlay on every shown button", o and o:IsShown(), entry.bag .. "/" .. entry.slot)
    local item = bags[entry.bag] and bags[entry.bag][entry.slot]
    local wanted = item and ns.wanted[item]
    if wanted then
        glowing = glowing + 1
        check("glow " .. item, o.glow:IsShown() and not o.dim:IsShown())
    else
        dimmed = dimmed + 1
        check("dim " .. entry.bag .. "/" .. entry.slot, o.dim:IsShown() and not o.glow:IsShown())
    end
end
check("some glow", glowing == 4, glowing) -- 13452, 9206, 12820 (alternative), 13461 (optional)
check("rest dimmed", dimmed > 0)
if WC_NO_ANCHOR then
    check("no window to dock to", not (WowConsumesBagButton and WowConsumesBagButton:IsShown()))
else
    check("bag button docked", WowConsumesBagButton and WowConsumesBagButton:IsShown())
end

-- Bags change: a new item appears in a slot that was dimmed.
bags[0][4] = 13452
stub.fire("BAG_UPDATE_DELAYED")
for _, entry in ipairs(buttons) do
    if entry.bag == 0 and entry.slot == 4 then
        check("updates on bag change", overlay(entry).glow:IsShown())
    end
end

-- Closing the bags ends the highlight.
WC_CLOSE()
stub.tick(0.3)
stub.tick(2)
check("highlight stops when bags close", not ns.Highlight.active)
for _, entry in ipairs(buttons) do
    local o = overlay(entry)
    check("overlay cleared", not o or not o:IsShown())
end
check("bag button hidden with the bags", not WowConsumesBagButton:IsShown())

-- The bag button toggles it too, and right-click opens the list.
WC_OPEN()
stub.tick(0.3)
if WC_NO_ANCHOR then
    SlashCmdList.WOWCONSUMES("button") -- the movable one, for bag addons it can't dock to
end
check("bag button back", WowConsumesBagButton:IsShown())
WowConsumesBagButton:Click("LeftButton")
check("bag button turns it on", ns.Highlight.active)
WowConsumesBagButton:Click("LeftButton")
check("and off", not ns.Highlight.active)
WowConsumesFrame:Hide()
WowConsumesBagButton:Click("RightButton")
check("right-click shows the list", WowConsumesFrame:IsShown())
WowConsumesBagButton._scripts.OnEnter(WowConsumesBagButton)

-- Floating button, reset, clear, help.
if not WC_NO_ANCHOR then
    SlashCmdList.WOWCONSUMES("button")
end
check("floating saved", WowConsumesCharDB.floating == true)
SlashCmdList.WOWCONSUMES("reset")
SlashCmdList.WOWCONSUMES("bags")
check("bags lists adapters", stub.printed[#stub.printed]:find("bag support found"))
SlashCmdList.WOWCONSUMES("help")
SlashCmdList.WOWCONSUMES("import " .. good)
check("import from the command line", WowConsumesCharDB.import == good)
SlashCmdList.WOWCONSUMES("clear")
check("cleared", WowConsumesCharDB.import == nil and ns.plan == nil)

-- A reload keeps the list: run ADDON_LOADED again on saved data.
WowConsumesCharDB.import = good
stub.fire("ADDON_LOADED", "WowConsumes")
check("reload keeps the list", ns.plan and ns.plan.boss == "Chillhowl")

-- Item names arriving later.
stub.fire("GET_ITEM_INFO_RECEIVED", 99999, true)
stub.runTimers()

for _, line in ipairs(stub.printed) do
    check("no error printed", not line:find("hit an error"), line)
end

print("test_addon.lua" .. (WC_ADAPTER and (" [" .. WC_ADAPTER .. "]") or "") .. ": " .. passed .. " checks passed")
return passed
