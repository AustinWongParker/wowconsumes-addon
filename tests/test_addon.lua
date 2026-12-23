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
    and not (WowConsumesMissing and WowConsumesMissing:IsShown()))
-- 1.6.0: What Am I Missing? took the Consumes list's place
check("no Consumes list any more", WowConsumesFrame == nil and WowConsumesOptions.list:GetText() == "What Am I Missing?")
WowConsumesOptions.list:Click()
check("its What Am I Missing? button opens it", WowConsumesMissing and WowConsumesMissing:IsShown()
    and WowConsumesFrame == nil)
check("a Warrior's starting cards are the list", WowConsumesMissing.summary:GetText():find("Short of")
    and WowConsumesMissing.export:IsEnabled() and WowConsumesMissing.glow:IsEnabled())
SlashCmdList.WOWCONSUMES("list")
check("/wc list toggles it", not WowConsumesMissing:IsShown())
SlashCmdList.WOWCONSUMES("missing")
check("so does /wc missing", WowConsumesMissing:IsShown())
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
local m = WowConsumesMissing
check("window shows the source", m.source:GetText():find("Chillhowl"), m.source:GetText())
local text = {}
for _, r in ipairs(m.rows) do
    if r:IsShown() then text[#text + 1] = r.name:GetText() .. " | " .. r.count:GetText() end
end
local all = table.concat(text, "\n")
check("only what's missing: 13452 and 9206 are in the bags", #text == 1 and not all:find("13452")
    and not all:find("9206") and not all:find("12820"), all)
check("loading name", all:find("Item 99999 %(loading%)"), all)
check("the Consumes list's right column: how many more to get", all:find("Get 1 more|r  |cffa3abb5%(0/1%)"), all)
check("summary says how short", m.summary:GetText():find("Short of .*1.* of 3 items"), m.summary:GetText())
check("a faint glow on what's missing (1.8.0)", m.rows[1].glow:IsShown() and m.rows[1].pulse:IsPlaying()
    and m.glowCheck:GetChecked())
check("Highlight in bags there", m.glow:GetText() == "Highlight in bags" and m.glow:IsEnabled())

-- Hovering a row shows the item's tooltip.
m.rows[1]._scripts.OnEnter(m.rows[1])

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

-- The bag button toggles it too, and right-click opens What Am I Missing?.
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
WowConsumesMissing:Hide()
WowConsumesBagButton:Click("RightButton")
check("right-click shows What Am I Missing?", WowConsumesMissing:IsShown())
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
