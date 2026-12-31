-- The options window in tests/wow_stub.lua's pretend client: picking consumes like the site's
-- "Which Consumes Stack?" page, its conflict messages, the reminder following the picks, the boss lists for the
-- player's class and spec, sharing a list, and resizing.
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
check("window opens, with a search box where the title was", f and f:IsShown() and f.title:GetText() == "" and f.search ~= nil)
check("site name and logo on top", f.link.text:GetText() == "wowconsumes.com" and f.logo._texture == ns.Skin.LOGO)
f.link:Click()
check("the link gives the address to copy", WowConsumesLink:IsShown()
    and WowConsumesLink.edit:GetText() == "https://wowconsumes.com")
WowConsumesLink:Hide()
f.import:Click()
check("Import button on Options", WowConsumesImport and WowConsumesImport:IsShown())
WowConsumesImport:Hide()
check("a tab per category, like the site", #f.tabs == #ns.Data.sections and #f.tabs >= 10)
check("the version", f.version:GetText():find("^v9%.8%.7") ~= nil, f.version:GetText())
check("bosses first", O.section == 0 and f.bossTab.text:GetText() == "Bosses - Preloaded Consumes" and f.bossTab.bg:IsShown())
O.ShowSection(1)
check("first category: flasks", f.tabs[1].text:GetText() == "Flasks" and chip(13510) ~= nil)
local function cards()
    local n = 0
    for _, b in ipairs(f.boxes) do n = n + (b:IsShown() and 1 or 0) end
    return n
end
check("one empty card", cards() == 1 and f.boxes[1].plus:IsShown() and f.boxes[1].plus:GetText() == "+")
check("cards at least twice the old 36", f.boxes[1]:GetWidth() >= 72 and f.boxes[1]:GetHeight() >= 72)
O.Pick(13452)
check("a card and the next +", cards() == 2 and f.boxes[1].itemID == 13452 and not f.boxes[2].itemID)
f.boxes[1]._scripts.OnEnter(f.boxes[1])
check("a minus under the mouse", f.boxes[1].plus:IsShown() and f.boxes[1].plus:GetText() == "–")
f.boxes[1]._scripts.OnLeave(f.boxes[1])
check("gone after it", not f.boxes[1].plus:IsShown())
f.boxes[1]:Click()
check("back to one", cards() == 1 and #db.picks == 0)
O.ShowSection(0)
f.boxes[1]:Click()
check("+ on the bosses' page opens the categories", O.section == 1 and cards() == 2)
check("the + moves to the new card", not f.boxes[1].plus:IsShown() and f.boxes[2].plus:IsShown() and f.boxes[2].plus:GetText() == "+")
for n = 2, 30 do f.boxes[n]:Click() end
check("+ keeps adding cards", cards() == 31 and f.boxes[31].plus:IsShown() and #db.picks == 0, cards())
O.Pick(13452)
check("a pick fills the first empty card", f.boxes[1].itemID == 13452 and cards() == 31, cards())
O.Pick(13452)
for n = 30, 3, -1 do f.boxes[n]:Click() end
f.boxes[1]._scripts.OnEnter(f.boxes[1])
check("a minus on an empty card", f.boxes[1].plus:GetText() == "–" and f.boxes[1].plus:IsShown())
f.boxes[1]._scripts.OnLeave(f.boxes[1])
while cards() > 1 do
    local had = cards()
    f.boxes[1]:Click()
    assert(cards() == had - 1, "an empty card goes when clicked")
end
check("down to the +", f.boxes[1].plus:IsShown() and f.boxes[1].plus:GetText() == "+")

local K = ns.Skin
-- With no cards there's nothing to save: the button is off, with light text on a dark button. (It was faded tan.)
O.ShowSection(-1)
local save = f.pages[-1].save
check("off: light on dark, not faded", not save:IsEnabled() and save.label._color[1] == K.DIM[1])
O.Pick(13452)
check("on: dark on tan", save:IsEnabled() and save.label._color[1] == K.BUTTON_TEXT[1])
O.Pick(13452)
O.ShowSection(1)

-- Dragging a consume from a list onto a card
GetCursorPosition = function() return 0, 0 end
local under
f.cards.IsMouseOver = function() return under ~= nil end
f.strip.IsMouseOver = function() return under ~= nil end
local function drag(id, n)
    local c = O.chips[id][1]
    under = n
    for k, b in ipairs(f.boxes) do b.IsMouseOver = function() return k == n end end
    c._scripts.OnDragStart(c)
    local lit = O.dropOn
    check("its icon follows the mouse", O.ghost:IsShown())
    c._scripts.OnDragStop(c)
    check("and goes when dropped", not O.ghost:IsShown() and O.dropOn == nil and not c._scripts.OnUpdate)
    return lit
end
O.ShowSection(2) -- a page is made when it is first opened
O.ShowSection(1)
for n = 1, 3 do f.boxes[n]:Click() end
check("the card lights up", drag(13510, 3) == f.boxes[3])
check("lands on the card it's dropped on", f.boxes[3].itemID == 13510 and not f.boxes[1].itemID and cards() == 4 and #db.picks == 1, cards())
drag(13452, 1)
drag(13510, 1)
check("two on cards swap", f.boxes[1].itemID == 13510 and f.boxes[3].itemID == 13452 and #db.picks == 2)
drag(13511, 1)
check("takes a full card's place", f.boxes[1].itemID == 13511 and #db.picks == 2 and db.picks[1] ~= 13510 and db.picks[2] ~= 13510)
drag(13512, nil)
check("let go elsewhere: nothing", #db.picks == 2)
drag(13512, 99)
check("beside the cards: the next empty one", f.boxes[2].itemID == 13512 and #db.picks == 3)
O.Clear()
O.undo = nil
check("Clear leaves one", cards() == 1)
-- Easy to read, for colourblind players too: contrast is as in the web's accessibility rules (4.5 is the least).
local function light(c)
    local sum = 0
    for i, part in ipairs({ 0.2126, 0.7152, 0.0722 }) do
        local v = c[i]
        sum = sum + part * (v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4)
    end
    return sum
end
local function contrast(a, b)
    local x, y = light(a) + 0.05, light(b) + 0.05
    return math.max(x, y) / math.min(x, y)
end
local function over(c, a)
    local out = {}
    for i = 1, 3 do out[i] = c[i] * a + K.BG[i] * (1 - a) end
    return out
end
for name, pair in pairs({ button = { K.BUTTON_TEXT, K.BAR }, off = { K.DIM, over(K.SOFT, 0.04) }, text = { K.TEXT, K.BG },
    faded = { over(K.TEXT, K.OFF), K.BG }, heading = { K.BAR, K.BG }, good = { K.TEXT, over(K.GOOD, 0.16) },
    bad = { K.TEXT, over(K.BAD, 0.3) } }) do
    check(name .. " is readable", contrast(pair[1], pair[2]) >= 4.5, contrast(pair[1], pair[2]))
end
check("no help text", f.message:GetText() == "")

-- Pick one flask: a box fills, the message says it stacks, the reminder gets an icon.
chip(13510):Click()
check("picked", db.picks[1] == 13510 and f.boxes[1].itemID == 13510)
check("stacks", f.message:GetText() == "" and not f.boxes[1].why)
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
check("conflict gone", f.message:GetText() == "" and not f.boxes[1].why)

-- Elixirs: three Strength picks make "all" instead of "both"; an item in two rows is marked in both.
O.ShowSection(2)
check("elixir page", f.tabs[2].text:GetText() == "Elixirs & Jujus" and f.tabs[2].selected)
chip(12451):Click()
chip(9206):Click()
chip(250351):Click()
why = S.Clashes(db.picks)
check("three-way", why[2] and why[2]:find("Juju Power, Elixir of Greater Strength and Elixir of the Grizzly: all raise"),
    why[2])
check("tab counts", f.tabs[2].count:GetText():match("^3/%d+$") and f.tabs[1].count:GetText():match("^1/%d+$"))
for n, tab in ipairs(f.tabs) do
    local seen, total = {}, 0
    for _, row in ipairs(ns.Data.sections[n].rows) do
        for _, id in ipairs(row[3]) do
            if not seen[id] then seen[id], total = true, total + 1 end
        end
    end
    check("out of all of them", tab.count:GetText():match("/(%d+)$") == tostring(total), tab.count:GetText())
end
chip(13452):Click()
check("Mongoose in both its rows", chip(13452, 1).on and chip(13452, 2).on)
check("Mongoose and Grizzly share 2% crit", S.Clashes(db.picks)[5]:find("only one crit bonus counts"))
check("all four strength or crit picks make one icon", #R.BUFFS == 2, #R.BUFFS)

-- Clear empties the list and the reminder.
f.clear:Click()
check("cleared", #db.picks == 0 and #R.BUFFS == 0 and #db.picks == 0)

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

-- The settings at the bottom: where the reminder shows, and turning it off.
P.instance = 0
tick()
check("in the open world by default", R.icons[1]:IsShown())
check("raids and the open world are ticked to begin with", f.checks[2]:GetChecked() and not f.checks[3]:GetChecked()
    and f.checks[4]:GetChecked())
local world = f.checks[4]
world:SetChecked(false)
world._scripts.OnClick(world)
tick()
check("unticked: not in the open world", not db.remindIn.world and not R.icons[1]:IsShown())
world:SetChecked(true)
world._scripts.OnClick(world)
tick()
check("in the open world", db.remindIn.world and R.icons[1]:IsShown())
local show = f.checks[1]
check("called Consume icons", show.label:GetText() == "Consume icons")
show:SetChecked(false)
show._scripts.OnClick(show)
tick()
check("reminder off", db.reminderOff and not R.icons[1]:IsShown())
show:SetChecked(true)
show._scripts.OnClick(show)
check("reminder on", not db.reminderOff)

-- Test (/wc icons test): the reminder shows everything on the cards until End test.
f:Show()
check("no Test button", f.test == nil)
SlashCmdList.WOWCONSUMES("icons test")
check("the test", R.testing and R.shown == #R.BUFFS and R.done:IsShown())
R.done:Click()
check("the test ends", not R.testing and not R.done:IsShown())

-- Changes in combat wait until it ends (secure buttons can't change in combat).
P.combat = true
O.Pick(21151)
check("waits in combat", R.dirty and #R.BUFFS == 2)
P.combat = false
stub.fire("PLAYER_REGEN_ENABLED")
check("made after combat", not R.dirty and #R.BUFFS == 3)

-- The boss lists: the spec comes from the talents, and a click fills the cards.
P.instance = 249
O.Clear()
local function talents(groups)
    C_ClassTalents = { GetActiveConfigID = function() return 1 end }
    C_Traits = {
        GetConfigInfo = function() return { treeIDs = { 9 } } end,
        GetGroupDisplayInfoByTreeID = function()
            local out = {}
            for id in pairs(groups) do out[#out + 1] = { groupID = id } end
            return out
        end,
        GetGroupCurrencyInfo = function(_, ids)
            local out = {}
            for _, id in ipairs(ids) do
                out[#out + 1] = { traitNodeGroupID = id, currencyInfos = { { spent = groups[id] } } }
            end
            return out
        end,
        GetNodeInfo = function() return { ranksPurchased = groups.cat or 0 } end,
    }
end
check("no talents, no spec", ns.C.Spec() == nil)
O.ShowSection(0)
local page = f.pages[0]
for _, b in ipairs(page.bosses) do
    local file = b.icon._texture:match("Media\\(boss%-%d+%.tga)$")
    local there = file and io.open(dir .. "Media/" .. file, "rb")
    check("portrait of " .. b.entry[2], there)
    there:close()
end
for _, entry in ipairs(ns.Bosses) do
    for class, specs in pairs(entry[3]) do
        for spec in pairs(specs) do
            if not ns.Bosses.specs[class][spec] then error("no icon for " .. class .. " " .. spec) end
        end
    end
end
check("a spec icon", page.specs[1].icon._texture:find("spell_holy_magicalsentry"))
check("a button per boss", #page.bosses == #ns.Bosses and #page.bosses >= 20)
page.bosses[1]:Click()
check("no spec picked: nothing happens", #db.picks == 0)
talents({ [11582] = 10, [11594] = 0, [11601] = 41 })
check("Frost from the talents", ns.C.Spec() == "Frost")
local lines, AddLine = {}, GameTooltip.AddLine
GameTooltip.AddLine = function(_, text) lines[#lines + 1] = text end
page.bosses[1]._scripts.OnEnter(page.bosses[1])
GameTooltip.AddLine = AddLine
check("the tooltip's date", lines[2] and lines[2]:find("^Last updated %u%l%l %d%d?, 20%d%d$"), lines[2])
talents({ [11347] = 40, [11328] = 5 })
check("a bear", ns.C.Spec() == "Guardian")
talents({ [11347] = 40, [11328] = 5, cat = 3 })
check("a cat", ns.C.Spec() == "Feral")
C_Traits.GetConfigInfo = function() error("not ready") end
check("an error reads as no spec", ns.C.Spec() == nil)
talents({ [11582] = 10, [11594] = 0, [11601] = 41 })
stub.fire("TRAIT_CONFIG_UPDATED")
check("three specs for a Mage", #page.specs == 3 and page.specs[1].spec == "Arcane")
check("Frost chosen", page.specs[3].on and not page.specs[1].on)
page.bosses[1]:Click()
local first = ns.Bosses[1]
local plan = ns.BossPlan(first, "Frost")
check("Onyxia's list on the cards", first[2] == "Onyxia" and #db.picks == #S.FromPlan(plan) and #db.picks >= 3)
check("its best choice of each group", db.picks[1] == plan.bring[1][1].id)
check("boss marked", page.bosses[1].on and not page.bosses[2].on and f.message:GetText():find("Onyxia") ~= nil)
check("it's the Consumes list too", ns.plan.boss == "Onyxia" and ns.plan.spec == "Frost" and db.import == plan.raw)
check("the reminder follows", #R.BUFFS > 0)
page.bosses[1]._scripts.OnEnter(page.bosses[1])
-- Several bosses: one list of what they need between them, that grows and shrinks.
local function ids(p)
    local out = {}
    for _, alts in ipairs(p.bring) do
        for _, a in ipairs(alts) do out[a.id] = math.max(out[a.id] or 0, a.qty) end
    end
    return out
end
local onlyOne = table.concat(db.picks, ",")
page.bosses[3]:Click()
check("both marked", page.bosses[1].on and page.bosses[3].on and f.message:GetText() == "2 bosses, Frost", f.message:GetText())
check("named", ns.Title(ns.plan):find("^2 bosses") and db.import == ns.plan.raw)
local both = ids(ns.plan)
for _, n in ipairs({ 1, 3 }) do
    for id, qty in pairs(ids(ns.BossPlan(ns.Bosses[n], "Frost"))) do
        check("has what each needs", (both[id] or 0) >= qty)
    end
end
local entries = { ns.Bosses[1], ns.Bosses[3], ns.Bosses[4] }
local three = ns.BossesPlan(entries, "Frost", "3 bosses")
local best = three.bring[1][1].id
local want = 0
for _, e in ipairs(entries) do
    for _, alts in ipairs(ns.BossPlan(e, "Frost").bring) do
        for _, a in ipairs(alts) do
            if a.id == best then want = want + a.qty end
        end
    end
end
check("amounts add up", three.bring[1][1].qty == want and want >= 3, three.bring[1][1].qty .. " for " .. want)
-- Bosses that don't list the same choices: A or B for one (2 each), only A for the next (3), B or C for the last (1).
local RealPlan = ns.BossPlan
local fake = {
    { bring = { { { id = 1, qty = 2 }, { id = 2, qty = 2 } } }, optional = {} },
    { bring = { { { id = 1, qty = 3 } } }, optional = {} },
    { bring = { { { id = 2, qty = 1 }, { id = 3, qty = 1 } } }, optional = {} },
}
for _, p in ipairs(fake) do p.class, p.top = "Mage", 50 end
ns.BossPlan = function(entry) return fake[entry] end
local g = ns.BossesPlan({ 1, 2, 3 }, "Frost", "3 bosses").bring
ns.BossPlan = RealPlan
check("whichever you bring, enough for all of them", #g == 1 and g[1][1].qty == 6 and g[1][2].qty == 6 and g[1][3].id == 3
    and g[1][3].qty == 6, g[1][1].qty .. "," .. g[1][2].qty)
local once = {}
for _, id in ipairs(db.picks) do
    check("nothing twice", not once[id])
    once[id] = true
end
local grown = #db.picks
check("the reload check leaves it alone", (function() stub.fire("PLAYER_LOGIN") return page.bosses[3].on and db.boss.set end)())
local hyjal = page.all[1]
check("select all, after the raid's last boss", hyjal.text:GetText() == "Select all bosses" and hyjal.entries[#hyjal.entries][2] == "The Wild King")
hyjal:Click()
local lit = 0
for _, b in ipairs(page.bosses) do lit = lit + (b.on and 1 or 0) end
check("all of the raid, and Onyxia", page.bosses[1].on and lit > 5 and #db.picks >= grown and hyjal.text:GetText() == "Deselect all bosses")
hyjal:Click()
check("back to Onyxia alone", page.bosses[1].on and not page.bosses[3].on and table.concat(db.picks, ",") == onlyOne
    and ns.plan.boss == "Onyxia")
page.bosses[1]:Click()
check("no boss, no cards", #db.picks == 0 and ns.plan == nil)
check("nothing to clear", not page.clear:IsEnabled())
page.bosses[1]:Click()
page.bosses[3]:Click()
page.bosses[5]:Click()
check("can clear", page.clear:IsEnabled())
page.clear:Click()
local still = 0
for _, b in ipairs(page.bosses) do still = still + (b.on and 1 or 0) end
check("Clear bosses takes them all off", still == 0 and #db.picks == 0 and ns.plan == nil and not page.clear:IsEnabled())
f.undo:Click()
check("Undo brings them back", page.bosses[1].on and page.bosses[3].on and page.bosses[5].on)
page.clear:Click()
page.bosses[1]:Click()
page.specs[1]:Click()
check("another spec can be picked", O.Spec() == "Arcane" and page.specs[1].on and not page.bosses[1].on)
page.bosses[2]:Click()
check("its list", ns.plan.spec == "Arcane" and db.boss[1] == ns.Bosses[2][2])
f.undo:Click()
check("Undo brings the last list back", ns.plan.boss == "Onyxia" and db.boss[2] == "Frost" and not f.undo:IsShown())
-- Any class: all nine, with their own specs
check("nine classes, the player's own first shown", #page.classes == 9 and O.Class() == "MAGE" and page.class:GetText() == "Mage")
local kinds = 0
for _, b in ipairs(page.classes) do
    b:Click()
    check("its specs", b.on and O.Class() == b.token and #page.specs == (b.token == "DRUID" and 4 or 3), b.token)
    check("the first is chosen", b.token == "MAGE" or page.specs[1].on, b.token)
    for _, s in ipairs(page.specs) do
        check("with its icon", s:IsShown() and s.icon._texture == "Interface\\Icons\\" .. ns.Bosses.specs[b.token][s.spec])
        kinds = kinds + 1
    end
end
check("all 28 specs", kinds == 28, kinds)
O.SetClass("PRIEST")
page.specs[2]:Click()
page.bosses[1]:Click()
check("a Holy Priest's list on a Mage", ns.plan.class == "Priest" and ns.plan.spec == "Holy" and page.bosses[1].on)
check("says whose it is", f.message:GetText() == "Onyxia, Holy Priest", f.message:GetText())
check("exports as theirs", ns.Export():find(";Priest;Holy;"), ns.Export())
page.bosses[2]:Click()
check("two bosses", ns.plan.class == "Priest" and db.boss.class == "PRIEST" and #db.boss.set == 2)
O.SetClass("PALADIN")
page.specs[1]:Click()
check("Holy Paladin isn't Holy Priest", O.Spec() == "Holy" and not page.bosses[1].on)
stub.fire("TRAIT_CONFIG_UPDATED")
check("new talents don't change the class shown", O.Class() == "PALADIN")
O.SetClass("MAGE")
check("back to the player's own", O.class == nil and O.Spec() == "Frost" and #page.specs == 3)
page.bosses[1]:Click()
O.Pick(db.picks[1])
check("changing a card makes it the player's own list", db.boss == nil and not page.bosses[1].on)

-- Every boss list reads back, for every class, and every item in it can go on a card.
local lists = 0
for _, entry in ipairs(ns.Bosses) do
    for class, specs in pairs(entry[3]) do
        P.class = class
        for spec in pairs(specs) do
            local p, err = ns.BossPlan(entry, spec)
            check(entry[2] .. " " .. spec .. " " .. class, p, err)
            local _, unknown = S.FromPlan(p)
            check("all known", unknown == 0, entry[2] .. " " .. spec .. " " .. class)
            lists = lists + 1
        end
    end
end
P.class = "MAGE"
check("plenty of lists", lists >= 250, lists)

-- Sharing: Export gives a string that Import turns back into the same cards.
local mine = {}
for n, id in ipairs(db.picks) do mine[n] = id end
f.export:Click()
local shared = WowConsumesLink.edit:GetText()
check("export", WowConsumesLink:IsShown() and shared:find("^!WC1;Shared list;Mage;Frost;") and not shared:find("|", 1, true), shared)
WowConsumesLink:Hide()
f.clear:Click()
check("cleared for the import", #db.picks == 0)
check("imports", ns.Import(shared))
check("the same cards", table.concat(db.picks, ",") == table.concat(mine, ","))
local ok = ns.Import(ns.Parse.build({ boss = "X", class = "Mage", spec = "Frost", top = 10,
    bring = { { { id = 999999, qty = 1 } }, { { id = 13512, qty = 1 } } } }))
check("an unknown item is left out and said", ok and #db.picks == 1 and stub.printed[#stub.printed]:find("1 on the list"))

-- Resizing: the cards and columns fit the width, and the size is kept.
O.Pick(13452)
f:SetSize(1200, 800)
f._scripts.OnSizeChanged(f)
local wide = f.scrollChild:GetWidth()
f.grip._scripts.OnMouseDown(f.grip, "LeftButton")
f:SetSize(720, 480)
f._scripts.OnSizeChanged(f)
f.grip._scripts.OnMouseUp(f.grip)
f.grip._scripts.OnMouseUp(f.grip)
check("narrower columns", f.scrollChild:GetWidth() < wide)
check("size saved", db.sizes.options[1] == 720 and db.sizes.options[2] == 480)
SlashCmdList.WOWCONSUMES("reset")
check("reset", db.sizes == nil and f:GetWidth() == 980)
f.grip._scripts.OnMouseDown(f.grip, "LeftButton")
f.grip._scripts.OnMouseUp(f.grip)
check("a click on the arrow isn't a resize", db.sizes == nil)

-- Nothing else moves when the cards change: a card keeps its place, and the parts below stay put.
local function spot(b) return b._point[2] .. "," .. b._point[3] end
O.Clear()
check("one row to begin with", f.strip:GetHeight() == 74 + 88)
local navTop, scrollTop = -52, -52
for name, frame in pairs({ nav = f.nav, scroll = f.scroll }) do
    local SetPoint = frame.SetPoint
    frame.SetPoint = function(self, ...)
        if select(1, ...) == "TOPLEFT" then
            if name == "nav" then navTop = select(3, ...) else scrollTop = select(3, ...) end
        end
        return SetPoint(self, ...)
    end
end
local items = { 13452, 9206, 12451, 20452, 13442, 18641, 10646, 21151, 12820, 13461, 13457, 13456, 13459, 13458, 13454, 13444 }
local spots = {}
for n, id in ipairs(items) do
    O.Pick(id)
    check("card " .. n .. " filled in order", f.boxes[n].itemID == id)
    spots[n] = spot(f.boxes[n])
end
check("the cards are in different places", spots[1] ~= spots[2] and spots[1] ~= spots[8])
check("the lists above don't move", f.nav:GetPoint() and navTop == -52 and scrollTop == -52)
check("two rows at most", f.strip:GetHeight() == 74 + 2 * 96 - 8 and f.per >= 8, f.strip:GetHeight())
check("scrolled to the newest card", f.cards:GetVerticalScroll() > 0)
f.boxes[3]:Click()
check("the gap is the empty card", cards() == #items)
check("removing leaves a gap", f.boxes[3].itemID == nil and f.boxes[3]:IsShown() and #db.picks == #items - 1)
for n, id in ipairs(items) do
    check("nothing shifted", spot(f.boxes[n]) == spots[n] and (n == 3 or f.boxes[n].itemID == id))
end
O.ShowSection(0)
page.bosses[1]:Click()
f.undo:Click()
check("undo brings the gap back too", f.boxes[3].itemID == nil and f.boxes[4].itemID == items[4])
O.Pick(13512)
check("the gap is filled first", f.boxes[3].itemID == 13512 and f.boxes[4].itemID == items[4])
page.bosses[1]:Click()
SlashCmdList.WOWCONSUMES("clear")
check("/wc clear empties the cards and the list", db.boss == nil and ns.plan == nil and #db.picks == 0)

-- The list follows the cards.
page.bosses[1]:Click()
local group = ns.plan.bring[1]
local gone = db.picks[2]
O.Pick(gone)
local ids = {}
for n, alts in ipairs(ns.plan.bring) do ids[n] = alts[1].id end
check("your own list once you change a card", ns.plan.boss == "Your list" and ns.Title(ns.plan) == "Your list  ·  Frost Mage",
    ns.Title(ns.plan))
check("with what's on the cards", table.concat(ids, ",") == table.concat(db.picks, ",") and not ns.wanted[gone])
check("amounts and choices kept", ns.plan.bring[1][1].qty == group[1].qty and #ns.plan.bring[1] == #group)
check("saved", db.import == ns.plan.raw)
for n = #db.picks, 1, -1 do O.Pick(db.picks[n]) end
check("no cards, no list", ns.plan == nil and db.import == nil)
-- One saved by an older version, with the last boss still on it, is put right when the game starts.
page.bosses[1]:Click()
db.picks = { 13452, 9206 }
stub.fire("PLAYER_LOGIN")
check("an old list is put right", ns.plan.boss == "Your list" and #ns.plan.bring == 2)
O.Clear()

-- Minimize: a small bar with the site's name, which brings the window back.
O.Show()
f.GetLeft, f.GetTop = function() return 300 end, function() return 700 end
f.minimize:Click()
local mini = WowConsumesMini
check("minimized", mini:IsShown() and not f:IsShown() and mini.text:GetText() == "wowconsumes.com")
check("where the window was", mini._point[4] == 300 and mini._point[5] == 700)
mini:Click()
check("back again", f:IsShown() and not mini:IsShown())
f.minimize:Click()
mini.GetLeft, mini.GetTop = function() return 20 end, function() return 90 end
mini._scripts.OnDragStop(mini)
mini.restore:Click()
check("its + does too", f:IsShown() and not mini:IsShown())
f.minimize:Click()
check("stays where it was dragged", mini._point[4] == 20 and mini._point[5] == 90)
SlashCmdList.WOWCONSUMES("")
check("/wc opens the window from there", f:IsShown() and not mini:IsShown())

-- The tabs can be dragged into another order, which is kept.
local function order()
    local tabs = {} -- top to bottom; the room under the custom tab means they aren't all 32 apart
    for _, tab in ipairs(f.allTabs) do tabs[#tabs + 1] = tab end
    table.sort(tabs, function(a, b) return a._point[3] > b._point[3] end)
    local out = {}
    for n, tab in ipairs(tabs) do out[n] = tab.title end
    return table.concat(out, ",")
end
local firstOrder = order()
check("bosses, custom, then the site's order", firstOrder:find("^Bosses %- Preloaded Consumes,My Consumes %- Custom,Flasks,Elixirs"), firstOrder)
local cursor = 0
GetCursorPosition = function() return 0, cursor end
f.navChild.GetTop = function() return 500 end
f.navChild.GetEffectiveScale = function() return 1 end
local flasks = f.tabs[1]
flasks._scripts.OnDragStart(flasks)
cursor = 500 - 40 -- over the second place
flasks._scripts.OnUpdate(flasks)
cursor = 500 - 10 -- the first
flasks._scripts.OnUpdate(flasks)
flasks._scripts.OnDragStop(flasks)
check("moved to the top", order():find("^Flasks,Bosses %- Preloaded Consumes,My Consumes %- Custom,Elixirs"), order())
check("not left lit", not flasks.bg:IsShown() and not flasks._scripts.OnUpdate)
flasks._scripts.OnDragStart(flasks)
cursor = -5000 -- far below the list
flasks._scripts.OnUpdate(flasks)
flasks._scripts.OnDragStop(flasks)
check("dropped at the end", order():find(",Flasks$") and #db.tabs == #f.allTabs, order())
local kept = order()
db.tabs[#db.tabs + 1] = "A tab from another version"
table.remove(db.tabs, 1)
O.PlaceTabs()
check("a changed set of tabs still shows them all", select(2, order():gsub(",", "")) == select(2, kept:gsub(",", "")) and #order() == #kept and order() ~= kept)
SlashCmdList.WOWCONSUMES("reset")
check("reset puts them back", db.tabs == nil and order() == firstOrder)

-- The player's own lists: saved under a name, brought back with a click, renamed, replaced and deleted.
local U = ns.Custom
O.Clear()
O.ShowSection(O.CUSTOM)
f.pages[O.CUSTOM].Draw()
check("nothing to save", not f.pages[O.CUSTOM].save:IsEnabled())
O.Pick(13452) O.Pick(9206)
f.pages[O.CUSTOM].Draw()
f.pages[O.CUSTOM].save:Click()
local box = WowConsumesName
check("asks for a name", box:IsShown() and box.edit:GetText() == "My list 1")
box.edit:SetText("  ")
box.ok:Click()
check("a name is needed", box:IsShown() and #U.All() == 0 and box.error:GetText() ~= "")
box.edit:SetText(" Raid; |night, 1 ")
box.ok:Click()
check("saved", not box:IsShown() and #db.custom == 1 and db.custom[1].name == "Raid; night, 1")
check("shown in its tab", O.section == O.CUSTOM and f.customTab.bg:IsShown() and f:IsShown()
    and f.customTab.text:GetText() == "My Consumes - Custom")
local mine = f.pages[O.CUSTOM]
check("marked", mine.rows[1].on and f.message:GetText() == "Raid; night, 1")
check("titled", ns.Title(ns.plan):find("^Raid; night, 1  ·  "), ns.Title(ns.plan))
O.Pick(12451)
check("changing a card makes it your own again", not mine.rows[1].on and U.On() == nil)
local saved = db.custom
stub.fire("ADDON_LOADED", "WowConsumes")
stub.fire("PLAYER_LOGIN")
check("kept after logging out", U.All() == saved and #saved == 1 and type(saved[1].list) == "string")
O.ShowSection(0)
page.bosses[1]:Click()
O.ShowSection(O.CUSTOM)
mine.rows[1]:Click()
check("brought back", table.concat(db.picks, ",") == "13452,9206" and mine.rows[1].on)
O.Pick(12451)
mine.save:Click()
check("offers the same name", box.edit:GetText() == "Raid; night, 1")
box.ok:Click()
check("asks before replacing", box:IsShown() and box.ok:GetText() == "Replace" and #S.FromPlan(U.Plan(saved[1])) == 2)
box.ok:Click()
check("replaced", #saved == 1 and #S.FromPlan(U.Plan(saved[1])) == 3)
mine.save:Click()
box.edit:SetText("Farming")
box.ok:Click()
check("a second one", #saved == 2 and mine.rows[2].on and not mine.rows[1].on)
mine.rows[2].rename:Click()
box.edit:SetText("raid; NIGHT, 1")
box.ok:Click()
check("no two with one name", box:IsShown() and saved[2].name == "Farming")
box.edit:SetText("Dungeons")
box.ok:Click()
check("renamed", saved[2].name == "Dungeons" and U.On() == "Dungeons" and mine.rows[2].text:GetText() == "Dungeons")
mine.rows[1].delete:Click()
check("asks before deleting", #saved == 2 and mine.rows[1].text:GetText():find("again"))
mine.rows[1].delete._scripts.OnLeave(mine.rows[1].delete)
mine.rows[1].delete:Click()
mine.rows[1].delete:Click()
check("deleted", #saved == 1 and saved[1].name == "Dungeons" and not mine.rows[2]:IsShown() and #db.picks == 3)

-- 1.5.0: an icon for each list, picked in the box that names it. To begin with, its first consume's.
local row = mine.rows[1]
check("its first consume's icon to begin with", saved[1].icon == nil
    and row.icon._texture == "Interface\\Icons\\" .. S.Item(13452).icon, row.icon._texture)
row.rename:Click()
check("every consume's icon to pick from", #box.cells == #U.Icons() + 1 and #U.Icons() > 50, #box.cells)
local once = {}
for _, icon in ipairs(U.Icons()) do
    check("each icon once", not once[icon], icon)
    once[icon] = true
end
check("its first consume's is picked", box.cells[1].ring:IsShown() and box.icon == nil
    and box.cells[1].icon._texture == "Interface\\Icons\\" .. S.Item(13452).icon)
local titans
for _, b in ipairs(box.cells) do
    if b.choice == "inv_potion_62" then titans = b end
end
titans:Click()
check("picking one rings it", titans.ring:IsShown() and not box.cells[1].ring:IsShown()
    and box.preview._texture == "Interface\\Icons\\inv_potion_62")
box.ok:Click()
check("kept with the list", saved[1].icon == "inv_potion_62" and saved[1].name == "Dungeons"
    and row.icon._texture == "Interface\\Icons\\inv_potion_62")
row.rename:Click()
check("shown picked next time", titans.ring:IsShown() and box.icon == "inv_potion_62")
box.cells[1]:Click()
box.ok:Click()
check("back to its first consume's", saved[1].icon == nil
    and row.icon._texture == "Interface\\Icons\\" .. S.Item(13452).icon)
row:Click()
mine.save:Click()
titans:Click()
box.ok:Click() -- same name: asks first
box.ok:Click()
check("picked when saving, over the same name", saved[1].icon == "inv_potion_62" and #saved == 1)
mine.save:Click()
check("saving again offers the icon it has", box.icon == "inv_potion_62")
box:Hide()
O.Clear()

-- 1.7.0: Budget options, top right of each category's page: under each consume, a cheaper, weaker one, with an arrow
local B = ns.Budget
for id, alts in pairs(B.items) do
    check("budget for a known consume " .. id, S.Item(id) ~= nil)
    check("one or two options " .. id, #alts >= 1 and #alts <= 2)
    for _, alt in ipairs(alts) do
        check("each named, with an icon and what it gives up " .. id, type(alt[1]) == "number" and alt[1] ~= id
            and #alt[2] > 0 and #alt[3] > 0 and #alt[4] > 0)
    end
end
db.budget = nil
O.ShowSection(2) -- Elixirs & Jujus
local elixirs = f.pages[2]
local function chipOn(pageFrame, id, budget)
    for _, c in ipairs(O.chips[id] or {}) do
        if c:GetParent() == pageFrame and (c.budget == true) == (budget == true) then return c end
    end
end
local mongoose = chipOn(elixirs, 13452)
do -- Strength, Agility...: each over a line as wide as it, its rows under it, in order
    local want, last, n = {}, -62, 0
    for _, row in ipairs(ns.Data.sections[2].rows) do want[row[1]] = true end
    for _, h in ipairs(stub.frames) do
        if h.Place and h._parent == elixirs then
            n = n + 1
            check("a heading for " .. h.text:GetText(), want[h.text:GetText()] and h.line:GetHeight() == 1
                and h:GetWidth() == h.text:GetStringWidth() and not h.bg, h:GetWidth())
            check("below the one before, with its rows between", -h._point[3] >= last + 36 + 30, h._point[3])
            last = -h._point[3]
        end
    end
    check("one for every section", n == #ns.Data.sections[2].rows, n)
end
do -- lined up: middles of what's side by side, and the search box in the middle of the top
    local first
    for _, h in ipairs(stub.frames) do
        if h.Place and h._parent == elixirs and h.text:GetText() == "Strength" then first = h end
    end
    check("the first name is level with Budget options", -first._point[3] == 4 and elixirs.budget._point[5] == 0)
    check("Raid length is level with Clear", f.clear._point[3] - 13 == -20)
    local size, x, wide = f:GetWidth()
    for _, w in ipairs({ 760, 850, 980, 1400 }) do
        f:SetWidth(w)
        O.Layout()
        x, wide = f.search._point[2], f.search:GetWidth()
        check("search clear of the link and the buttons at " .. w, wide >= 190 and wide <= 200 and x >= 48 + f.link:GetWidth()
            and x + wide <= w - 254, x .. " " .. wide)
        if w >= 850 then check("small, in the middle at " .. w, wide == 200 and math.abs(x + wide / 2 - w / 2) <= 1, x) end
    end
    f:SetWidth(size)
    O.Layout()
end
do -- the hammer: Auctionator's own when it's installed, the game's when it isn't
    local read = C_AddOns.GetAddOnMetadata
    check("a hammer on Auctionator", f.auction.picture._texture == "Interface\\Icons\\INV_Hammer_15"
        and f.auction.picture._point[2] == f.auction.label)
    C_AddOns.GetAddOnMetadata = function(name, field)
        return name == "Auctionator" and field == "IconTexture" and "Interface\\AddOns\\Auctionator\\Images\\Logo" or nil
    end
    check("its own", ns.C.AuctionatorIcon() == "Interface\\AddOns\\Auctionator\\Images\\Logo")
    C_AddOns.GetAddOnMetadata = function() error("no such addon") end
    check("no error without it", ns.C.AuctionatorIcon() == "Interface\\Icons\\INV_Hammer_15")
    C_AddOns.GetAddOnMetadata = read
end
check("with a copper coin before it, as big as the text", elixirs.budget.picture._texture == "Interface\\MoneyFrame\\UI-CopperIcon"
    and elixirs.budget.picture:GetWidth() == 12 and elixirs.budget.picture._point[2] == elixirs.budget.label)
check("a Budget options button, top right", elixirs.budget and elixirs.budget:GetText() == "Budget options"
    and elixirs.budget._point[1] == "TOPRIGHT")
check("off to begin with: none shown", #mongoose.budgets == 1 and not mongoose.budgets[1]:IsShown())
local shortPage = elixirs:GetHeight()
elixirs.budget:Click()
check("a click turns them on, kept per character", db.budget == true and elixirs.budget:GetText() == "Budget options: on")
local cheap = mongoose.budgets[1]
check("Mongoose's: Elixir of Greater Agility, under it", cheap:IsShown() and cheap.itemID == 9187
    and cheap.text:GetText():find("Budget", 1, true) and cheap.text:GetText():find("Elixir of Greater Agility", 1, true))
local _, mx, my = unpack(mongoose._point)
local _, bx, by = unpack(cheap._point)
check("set in, a row down", bx == mx + 30 and by == my - 36, mx .. "," .. my .. " " .. bx .. "," .. by)
check("an arrow down into it", cheap.down:IsShown() ~= false and cheap.head._texture:find("Arrow")
    and cheap.down._height and cheap.down._height > 0)
check("the page grows to fit them", elixirs:GetHeight() > shortPage)
cheap:Click()
check("clicking one picks it", db.picks[#db.picks] == 9187)
local greater = chipOn(elixirs, 9187)
local unknown = greater.budgets[1]
check("one the addon has no details for still shows", unknown.itemID == 8949 and unknown:IsShown())
local before = #db.picks
unknown:Click()
check("but can't go on a card", #db.picks == before)
unknown._scripts.OnEnter(unknown)
O.ShowSection(1) -- Flasks: the same setting
check("on in every category", f.pages[1].budget:GetText() == "Budget options: on")
O.ShowSection(2)
elixirs.budget:Click()
check("again: off", db.budget == nil and not cheap:IsShown() and elixirs:GetHeight() == shortPage)
O.Clear()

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
