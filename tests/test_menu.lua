-- The consume icons' right-click menu and the Change bosses window, in tests/wow_stub.lua's pretend client.
--     lua tests/test_menu.lua        (from the addon folder, Lua 5.1)

local dir = WC_DIR or (arg and arg[0] and arg[0]:match("^(.-)[^/\\]*$") .. "../") or "./"
local stub = assert(loadfile(dir .. "tests/wow_stub.lua"))()
local P = stub.player

local passed = 0
local function check(name, cond, detail)
    if not cond then
        error("FAILED: " .. name .. (detail ~= nil and (": " .. tostring(detail)) or ""), 2)
    end
    passed = passed + 1
end

local ns = stub.load(dir, WC_TOC or "WowConsumes.toc")
local M, O, R = ns.Menu, ns.Options, ns.Reminder
stub.fire("ADDON_LOADED", "WowConsumes")
stub.fire("PLAYER_LOGIN")
local db = WowConsumesCharDB
GetCursorPosition = function() return 300, 200 end

local where = { "Azeroth", "none" }
GetInstanceInfo = function() return where[1], where[2], 0, "", 40, 0, false, 0 end
local function rows()
    local out = {}
    for _, r in ipairs(M.window.rows) do
        if r:IsShown() then out[#out + 1] = r end
    end
    return out
end
local function row(text)
    for _, r in ipairs(rows()) do
        if r.text:GetText() == text then return r end
    end
end

-- ------------------------------------------------------------------ the menu
stub.tick(1)
local icon = R.icons[1]
check("an icon is showing", icon:IsShown())
check("a right-click uses nothing, with any modifier", icon:GetAttribute("*type2") == "")
check("a left-click still does", icon:GetAttribute("type") == "item")
icon:Click("LeftButton")
check("a left-click opens no menu", M.menu == nil)
icon._scripts.OnClick(icon, "RightButton", true)
check("not on the press", M.menu == nil)
icon:Click("RightButton")
check("a right-click opens it", M.menu:IsShown())
check("four choices", #M.menu.rows == 4 and M.menu.rows[1].text:GetText() == "Open Options"
    and M.menu.rows[2].text:GetText() == "Move Consumes" and M.menu.rows[3].text:GetText() == "Change bosses"
    and M.menu.rows[4].text:GetText() == "Clear")
check("at the mouse", M.menu.list._point[4] == 300 and M.menu.list._point[5] == 200)
local x = M.menu.rows[4].picture
check("an X before Clear, as big as the text", x and x._texture == ns.Skin.CROSS and x:GetWidth() == 12
    and M.menu.rows[4].text._point[2] == 24 and not M.menu.rows[1].picture)
M.menu:Click()
check("a click outside closes it", not M.menu:IsShown())
-- an item that would replace a buff asks on a left-click, not a right-click
icon.itemID, icon.overrides = 13510, { { name = "Another flask", why = "one flask" } }
icon:Click("RightButton")
check("no question on a right-click", not (R.confirm and R.confirm:IsShown()))
icon.itemID, icon.overrides = nil, nil

M.menu.rows[1]:Click()
check("Open Options", O.frame:IsShown() and not M.menu:IsShown())
O.frame:Hide()
icon:Click("RightButton")
M.menu.rows[2]:Click()
check("Move Consumes", R.unlocked and R.mover:IsShown())
R.mover._scripts.OnMouseUp(R.mover, "LeftButton")
check("dragging them opens no menu", not M.menu:IsShown())
R.mover._scripts.OnMouseUp(R.mover, "RightButton")
check("while moving: Lock Consumes", M.menu:IsShown() and M.menu.rows[2].text:GetText() == "Lock Consumes")
M.menu.rows[2]:Click()
check("and it locks them", not R.unlocked and not R.mover:IsShown())
icon:Click("RightButton")
stub.fire("PLAYER_REGEN_DISABLED")
check("combat closes the menu", not M.menu:IsShown())

-- ------------------------------------------------------------------ how the icons look: Show type and Spacing
local S = ns.Stack
local function row1() -- the icons showing, left to right
    local out = {}
    for _, f in ipairs(R.icons) do
        if f:IsShown() then out[#out + 1] = f end
    end
    return out
end
P.combat = false
stub.fire("PLAYER_REGEN_ENABLED")
stub.tick(1)
local shown = row1()
check("icons to look at", #shown > 2)
icon:Click("RightButton")
check("no types to begin with", not M.menu.types.check:GetChecked() and not shown[1].type:IsShown())
M.menu.types:Click()
check("Show type: ticked, and the menu stays", M.menu.types.check:GetChecked() and M.menu:IsShown() and db.iconTypes)
check("Flask above the flask", shown[1].type:IsShown() and shown[1].type:GetText() == "Flask"
    and shown[1].type._point[1] == "BOTTOM" and shown[1].type._point[3] == "TOP")
check("the lock makes room", R.lock._point[5] == 18)
for _, f in ipairs(shown) do
    check("a type for " .. f.buff.label, f.type:IsShown() and f.type:GetText() == S.Type(f.buff.items[1]))
end
M.menu.types:Click()
check("unticked: gone", not M.menu.types.check:GetChecked() and not shown[1].type:IsShown() and db.iconTypes == nil
    and R.lock._point[5] == 2)
for id, want in pairs({ [13510] = "Flask", [13452] = "Elixir", [12451] = "Juju", [12820] = "Elixir", [5206] = "Elixir",
    [250070] = "Food", [12217] = "Food", [21151] = "Alcohol", [18262] = "Stone", [12643] = "Stone", [20749] = "Oil",
    [8410] = "Blasted", [13442] = "Potion", [3387] = "Potion", [20520] = "Rune", [9421] = "Healthstone",
    [7676] = "Tea", [10646] = "Explosive", [8008] = "Mana gem", [13928] = "Food", [11951] = "Other" }) do
    check(S.Item(id).name .. " is " .. want, S.Type(id) == want, S.Type(id))
end
for id in pairs(ns.Data.items) do check("every consume has a type", #S.Type(id) > 2) end

local function apart() return shown[2]._point[4] - shown[1]._point[4] - 44 end
check("4 px apart to begin with", apart() == 4 and M.menu.gapNow:GetText() == "4 px" and db.iconGap == nil)
M.menu.gap:SetValue(0)
check("0 px", apart() == 0 and db.iconGap == 0 and M.menu.gapNow:GetText() == "0 px")
M.menu.gap:SetValue(99.7)
check("100 px, in whole ones", apart() == 100 and db.iconGap == 100 and M.menu.gapNow:GetText() == "100 px")
check("still centred", shown[1]._point[4] == -shown[#shown]._point[4])
check("the menu stays", M.menu:IsShown())
M.menu.gap._scripts.OnMouseWheel(M.menu.gap, 1)
check("no more than 100", db.iconGap == 100)
M.menu.gap._scripts.OnMouseWheel(M.menu.gap, -1)
check("the wheel turns it", db.iconGap == 99)
UIParent._width = 900
M.menu.gap:SetValue(100)
local wide = shown[#shown]._point[4] - shown[1]._point[4] + 44
check("a long row stays on the screen", wide <= 900 and (apart() == 100 or wide > 800), wide)
UIParent._width = 37
M.Close()
icon:Click("RightButton")
check("kept", M.menu.gapNow:GetText() == "100 px" and M.menu.gap:GetValue() == 100)

-- Show at: how many minutes a buff has left when its icon comes up
local box, flask = M.menu.early, shown[1]
local function left(minutes)
    P.buffs = { { name = "x", spellId = flask.buff.spells[1], duration = 7200, expirationTime = stub.now + minutes * 60 } }
    R.Update()
    return flask:IsShown()
end
local function typed(text) -- as the game does: the text, then its script
    box:SetText(text)
    box._scripts.OnTextChanged(box, true)
end
check("5 minutes to begin with", box:GetText() == "5" and db.showAt == nil and left(5) and not left(5.1))
typed("15")
check("15: earlier", db.showAt == 15 and left(15) and not left(15.1) and M.menu:IsShown())
left(12)
typed("10")
check("used as it's typed", not flask:IsShown())
typed("")
check("empty: keeps what was set", db.showAt == 10)
box._scripts.OnEditFocusLost(box)
check("and says so when you leave it", box:GetText() == "10")
typed("99")
box._scripts.OnEditFocusLost(box)
check("no more than 60", db.showAt == 60 and box:GetText() == "60")
typed("0")
check("0: only once it's gone", db.showAt == 0 and not left(0.1))
P.buffs = {}
R.Update()
check("gone: it shows", flask:IsShown())
-- weapon stones go by it too
local stone
for i, b in ipairs(R.BUFFS) do if b.slot == 16 then stone = i end end
P.enchant[16] = 8 * 60
check("a stone with 8 minutes, at 0", stone and not R.Wanted()[stone].show)
typed("8")
check("and at 8", R.Wanted()[stone].show)
P.enchant[16] = nil
M.Close()
icon:Click("RightButton")
check("kept the next time", box:GetText() == "8")
M.Close()
SlashCmdList.WOWCONSUMES("reset")
check("/wc reset: back to 4", db.iconGap == nil and apart() == 4)
check("/wc reset: back to 5 minutes", db.showAt == nil and R.Early() == 5)

-- ------------------------------------------------------------------ which raid
check("not in a raid", M.Here() == nil)
where = { "Hyjal Summit", "none" }
check("a zone of that name outside a raid isn't one", M.Here() == nil)
for zone, raid in pairs({ ["Onyxia's Lair"] = "Onyxia", ["Hyjal Summit"] = "Hyjal Summit",
    ["The Barrow Deeps"] = "Barrow Deeps" }) do
    where = { zone, "raid" }
    check(zone, M.Here() and M.Here().name == raid)
end
where = { "Molten Core", "raid" }
check("a raid with no lists", M.Here() == nil)
GetRealZoneText = function() return "Barrow Deeps" end
check("the zone's name counts too", M.Here().name == "Barrow Deeps")
GetRealZoneText = nil

-- ------------------------------------------------------------------ outside a raid, no talents: spec, raid, boss
where = { "Azeroth", "none" }
icon:Click("RightButton")
M.menu.rows[3]:Click()
local w = M.window
check("Change bosses opens", w:IsShown() and w.page == "specs" and row("Fury") ~= nil, w.page)
row("Fury"):Click()
check("then asks which raid", w.page == "raids" and #rows() == #M.Raids() and row("Onyxia") ~= nil)
local before = table.concat(db.picks, ",")
row("Hyjal Summit"):Click()
check("then its bosses, and All bosses", w.page == "bosses" and #rows() == 14, #rows())
check("nothing has changed yet", table.concat(db.picks, ",") == before)
for _, entry in ipairs(ns.Bosses) do
    if entry[1] == "Hyjal Summit" then
        check(entry[2] .. "'s picture", row(entry[2]).icon._texture == ns.Skin.MEDIA .. "boss-" .. entry[4] .. ".tga")
        local f = io.open(dir .. "Media/boss-" .. entry[4] .. ".tga", "rb")
        check("the file is there", f ~= nil)
        f:close()
    end
end
row("The Wild King"):Click()
check("a click switches to that boss", db.boss[1] == "The Wild King" and db.boss[2] == "Fury" and #db.boss.set == 1)
check("and closes the window", not w:IsShown())
check("the list follows", ns.plan.boss == "The Wild King" and table.concat(db.picks, ",") ~= before)
check("so do the icons", #R.BUFFS == #ns.Stack.Reminders(db.picks))
check("chat says so", stub.printed[#stub.printed]:find("now for The Wild King", 1, true))

-- ------------------------------------------------------------------ in a raid: straight to its bosses
where = { "The Barrow Deeps", "raid" }
SlashCmdList.WOWCONSUMES("bosses")
check("in a raid: its bosses", w:IsShown() and w.page == "bosses" and w.head:GetText() == "Barrow Deeps")
row("Umbrinoth"):Click()
check("the new boss takes the old one's place", #db.boss.set == 1 and db.boss.set[1] == "Umbrinoth")
M.ShowBosses()
check("ticked", row("Umbrinoth").on and not row("Chillhowl").on and not row("All bosses").on)
row("All bosses"):Click()
check("All bosses", #db.boss.set == 9 and db.base.bosses == 9)
M.ShowBosses()
check("all ticked", row("All bosses").on and row("Chillhowl").on)
w.raids:Click()
check("Other raids", w.page == "raids" and not w.raids:IsShown())
row("Onyxia"):Click()
check("one boss: no All bosses", #rows() == 1)
O.Undo()
check("Undo in Options goes back", db.boss.set[1] == "Umbrinoth" and #db.boss.set == 1)
w.spec:Click()
row("Arms"):Click()
check("another spec, same raid", w.page == "bosses" and w.head:GetText() == "Onyxia" and M.spec == "Arms")
row("Onyxia"):Click()
check("its list", db.boss[2] == "Arms" and ns.plan.spec == "Arms" and O.Spec() == "Arms")

-- Looking at another class's lists in Options doesn't change whose they are here
O.Show()
O.SetClass("MAGE")
M.ShowBosses()
check("still the player's own spec", M.spec == "Arms", M.spec)
row("Chillhowl"):Click()
check("and class", ns.plan.class == "Warrior" and db.boss.class == nil and O.Class() == "WARRIOR")

-- A boss with no list for the spec changes nothing
M.ShowBosses()
before = table.concat(db.picks, ",")
local entry = row("Amethrax").entry
local lists = entry[3].WARRIOR
entry[3].WARRIOR = {}
M.ShowRaid(M.raid)
check("dimmed", row("Amethrax"):GetAlpha() < 1)
row("Amethrax"):Click()
check("nothing changes", w:IsShown() and table.concat(db.picks, ",") == before)
entry[3].WARRIOR = lists

-- In combat the list changes and the icons follow when it ends
P.combat = true
M.ShowBosses()
row("Umbrinoth"):Click()
check("in combat the icons wait", R.dirty and db.boss[1] == "Umbrinoth")
P.combat = false
stub.fire("PLAYER_REGEN_ENABLED")
check("and follow after", not R.dirty)

-- ------------------------------------------------------------------ Clear
local picks, boss = table.concat(db.picks, ","), db.boss[1]
icon:Click("RightButton")
check("Clear waits for its click", M.menu:IsShown() and table.concat(db.picks, ",") == picks and picks ~= "")
M.menu.rows[4]:Click()
stub.tick(1)
check("Clear empties the cards", #db.picks == 0 and db.boss == nil and ns.plan == nil and not M.menu:IsShown())
check("and the icons go", #R.BUFFS == 0 and not icon:IsShown())
check("chat says how to go on", stub.printed[#stub.printed]:find("Undo in Options", 1, true)
    and stub.printed[#stub.printed]:find("/wc bosses", 1, true))
O.Undo()
stub.tick(1)
check("Undo brings them back", table.concat(db.picks, ",") == picks and db.boss[1] == boss and #R.BUFFS > 0)

-- Every button that says Clear has the X before it
O.Show()
O.ShowSection(0)
local said = 0
for _, b in ipairs(stub.frames) do
    if b.label and b.SetFill and b:GetText():find("^Clear") then
        said = said + 1
        check("an X on " .. b:GetText(), b.picture and b.picture._texture == ns.Skin.CROSS and b.picture:GetWidth() == 12
            and b.picture._point[2] == b.label)
    end
end
check("both in Options", said == 2, said)

for _, line in ipairs(stub.printed) do
    check("no error printed", not line:find("hit an error"), line)
end

print("test_menu.lua: " .. passed .. " checks passed")
return passed
