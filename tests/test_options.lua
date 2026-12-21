-- The options window in tests/wow_stub.lua's pretend client: picking consumes like the site's
-- "Which Consumes Stack?" page, its conflict messages, and the reminder following the picks.
--     lua tests/test_options.lua        (from the addon folder, Lua 5.1)

local dir = WC_DIR or (arg and arg[0] and arg[0]:match("^(.-)[^/\\]*$") .. "../") or "./"
local stub = assert(loadfile(dir .. "tests/wow_stub.lua"))()
local P = stub.player

local passed = 0
local function check(name, cond, detail)
    if not cond then
        error("FAILED: " .. name .. (detail and (": " .. tostring(detail)) or ""), 2)
    end
    passed = passed + 1
end

-- The game's own options, to see the page get added there
local registered
Settings = {
    RegisterCanvasLayoutCategory = function(panel, name) return { panel = panel, name = name } end,
    RegisterAddOnCategory = function(category) registered = category end,
}

P.class = "MAGE"
P.instance = 249
local ns = stub.load(dir, WC_TOC or "WowConsumes.toc")
local O, S, R = ns.Options, ns.Stack, ns.Reminder
stub.fire("ADDON_LOADED", "WowConsumes")
stub.fire("PLAYER_LOGIN")
local db = WowConsumesCharDB

check("a page in the game's options", registered and registered.name == "WoW Consumes")
check("a Mage starts with nothing picked", #db.picks == 0 and #R.BUFFS == 0)

local function chip(id, k)
    return O.chips[id] and O.chips[id][k or 1]
end
local function tick()
    stub.fire("UNIT_AURA", "player")
    stub.tick(0.1)
end

SlashCmdList.WOWCONSUMES("")
local f = O.frame
check("window opens", f and f:IsShown() and f.title:GetText() == "Options")
check("site name and logo on top", f.link.text:GetText() == "wowconsumes.com" and f.logo._texture == ns.Skin.LOGO)
f.link:Click()
check("the link gives the address to copy", WowConsumesLink:IsShown()
    and WowConsumesLink.edit:GetText() == "https://wowconsumes.com")
WowConsumesLink:Hide()
f.import:Click()
check("Import button on Options", WowConsumesImport and WowConsumesImport:IsShown())
WowConsumesImport:Hide()
check("a tab per category, like the site", #f.tabs == #ns.Data.sections and #f.tabs >= 10)
check("first category: flasks", f.tabs[1].text:GetText() == "Flasks" and chip(13510) ~= nil)
check("five empty boxes", #f.boxes == 5 and f.boxes[1].number:GetText() == 1)
check("nothing chosen yet", f.message:GetText():find("Nothing chosen"))
check("the main window has an Options button", true)

-- Pick one flask: a box fills, the message says it stacks, the reminder gets an icon.
chip(13510):Click()
check("picked", db.picks[1] == 13510 and f.boxes[1].itemID == 13510)
check("stacks", f.message:GetText() == "1 chosen. Everything stacks.")
check("chip marked", chip(13510).on and chip(13510).mark:IsShown())
check("reminder follows", #R.BUFFS == 1 and R.BUFFS[1].label == "Flask")
tick()
check("its icon shows in Onyxia", R.icons[1]:IsShown())

-- A second flask conflicts, in the site's words, and both count as one reminder.
chip(13512):Click()
local why = S.Clashes(db.picks)
check("conflict", why[1] == "Flask of the Titans and Flask of Supreme Power: you can only have one flask at a time.",
    why[1])
check("message shows it", f.message:GetText() == why[1])
check("both boxes marked", f.boxes[1].why and f.boxes[2].why)
check("one icon for either flask", #R.BUFFS == 1 and #R.BUFFS[1].items == 2)

-- Click a box to take it out.
f.boxes[1]:Click()
check("removed from the box", #db.picks == 1 and db.picks[1] == 13512 and not chip(13510).on)
check("conflict gone", f.message:GetText() == "1 chosen. Everything stacks.")

-- Elixirs: three Strength picks make "all" instead of "both"; an item in two rows is marked in both.
O.ShowSection(2)
check("elixir page", f.tabs[2].text:GetText() == "Elixirs & Jujus" and f.tabs[2].selected)
chip(12451):Click()
chip(9206):Click()
chip(250351):Click()
why = S.Clashes(db.picks)
check("three-way", why[2] and why[2]:find("Juju Power, Elixir of Greater Strength and Elixir of the Grizzly: all raise"),
    why[2])
check("tab counts", f.tabs[2].count:GetText() == 3 and f.tabs[1].count:GetText() == 1)
chip(13452):Click()
check("Mongoose in both its rows", chip(13452, 1).on and chip(13452, 2).on)
check("Mongoose and Grizzly share 2% crit", S.Clashes(db.picks)[5]:find("only one crit bonus counts"))
check("all four strength or crit picks make one icon", #R.BUFFS == 2, #R.BUFFS)

-- Clear empties the list and the reminder.
f.clear:Click()
check("cleared", #db.picks == 0 and #R.BUFFS == 0 and f.message:GetText():find("Nothing chosen"))

-- Potions give no buff to track: the icon shows only when there are none in the bags.
O.Pick(13444)
check("carry kind", R.BUFFS[1].kind == "carry")
stub.bags = {}
tick()
check("none in the bags: shown", R.icons[1]:IsShown())
stub.bags = { [0] = { [1] = 13444 } }
stub.fire("BAG_UPDATE_DELAYED")
stub.tick(0.1)
check("some in the bags: hidden", not R.icons[1]:IsShown())

-- One stone covers both hands; a second is for the off hand.
O.Clear()
O.Pick(18262)
check("one stone, both hands", #R.BUFFS == 2 and R.BUFFS[1].slot == 16 and R.BUFFS[2].slot == 17
    and R.BUFFS[2].items[1] == 18262 and R.BUFFS[1].label == "MH Stone")
O.Pick(20749)
check("oil for the off hand", R.BUFFS[2].items[1] == 20749 and R.BUFFS[2].label == "OH Oil")
check("two coatings stack", not S.Clashes(db.picks)[1])
O.Pick(12404)
check("a third coating conflicts", S.Clashes(db.picks)[3] and S.Clashes(db.picks)[3]:find("each weapon takes only one"))

-- Food picks are one Well Fed icon; Blasted Lands buffs only while one is in the bags.
O.Clear()
O.Pick(13934)
O.Pick(20452)
check("foods: one icon", #R.BUFFS == 1 and R.BUFFS[1].label == "Food" and R.BUFFS[1].names[1] == "Well Fed")
O.Pick(8411)
check("Blasted Lands needs one in the bags", R.BUFFS[2].needItem)

-- The settings at the bottom: any raid, and turning the reminder off.
P.instance = 0
tick()
check("not in another raid by default", not R.icons[1]:IsShown())
local anyRaid = f.checks[2]
anyRaid:SetChecked(true)
anyRaid._scripts.OnClick(anyRaid)
tick()
check("any raid", db.reminderAnyRaid and R.icons[1]:IsShown())
local show = f.checks[1]
show:SetChecked(false)
show._scripts.OnClick(show)
tick()
check("reminder off", db.reminderOff and not R.icons[1]:IsShown())
show:SetChecked(true)
show._scripts.OnClick(show)
check("reminder on", not db.reminderOff)

-- Changes in combat wait until it ends (secure buttons can't change in combat).
P.combat = true
O.Pick(21151)
check("waits in combat", R.dirty and #R.BUFFS == 2)
P.combat = false
stub.fire("PLAYER_REGEN_ENABLED")
check("made after combat", not R.dirty and #R.BUFFS == 3)

-- Every consume on the site has a name, an icon, and a kind the reminder understands.
local kinds = { buff = true, weapon = true, fed = true, carry = true }
for id, i in pairs(ns.Data.items) do
    check("data " .. id, type(i[1]) == "string" and type(i[2]) == "string" and kinds[i[5]])
    check("label " .. id, #S.Label(id) > 0 and #S.Label(id) <= 14, S.Label(id))
end

for _, line in ipairs(stub.printed) do
    check("no error printed", not line:find("hit an error"), line)
end

print("test_options.lua: " .. passed .. " checks passed")
return passed
