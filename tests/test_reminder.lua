-- The Raid Consumes reminder in tests/wow_stub.lua's pretend client: when the icons show, what a click uses,
-- the timer swipe, the centred row, and hiding in combat. Catches logic errors, not how it looks.
--     lua tests/test_reminder.lua        (from the addon folder, Lua 5.1)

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

local ns = stub.load(dir, WC_TOC or "WowConsumes.toc")
local R = ns.Reminder
check("loaded", R and R.Start and R.Update)
stub.fire("ADDON_LOADED", "WowConsumes")
stub.fire("PLAYER_LOGIN")

local function icon(label)
    for _, f in ipairs(R.icons) do
        if f.buff.label == label then return f end
    end
end
local function shown()
    local out = {}
    for _, f in ipairs(R.icons) do
        if f:IsShown() then out[#out + 1] = f.buff.label end
    end
    return table.concat(out, ",")
end
local function update()
    stub.fire("UNIT_AURA", "player")
    stub.tick(0.1)
end

-- A Warrior starts with the old aura's list. Juju Might and Winterfall Firewater don't stack (the site's rule),
-- so they share one icon, like Force and Root, and the foods.
check("a Warrior starts with the aura's list", #WowConsumesCharDB.picks == 19)
check("eleven icons, in the aura's order", #R.icons == 11 and R.icons[1].buff.label == "Flask"
    and R.icons[11].buff.label == "OH Stone", #R.icons)
check("Firewater or Juju Might", icon("Firewater").buff.items[2] == 12460)
check("secure buttons", R.icons[1]._template == "SecureActionButtonTemplate"
    and R.icons[1]:GetAttribute("type") == "item" and R.icons[1]:GetAttribute("unit") == "player")
check("44 by 44", R.icons[1]:GetWidth() == 44 and R.icons[1]:GetHeight() == 44)
check("220 above the middle", R.holder._point[2] == UIParent and R.holder._point[5] == 220)
check("stones target their slot", icon("MH Stone"):GetAttribute("target-slot") == 16
    and icon("OH Stone"):GetAttribute("target-slot") == 17)
check("label under the icon", icon("Juju Power").label:GetText() == "Juju Power"
    and icon("Juju Power").label._point[1] == "TOP" and icon("Juju Power").label._point[5] == -4)

-- Raids and the open world to begin with. The rest of this test is for a character that unticked the open world.
check("raids and the open world to begin with", R.Places().raid and R.Places().world)
R.Places().world = nil

-- Outside the raids nothing shows.
update()
check("nothing outside the raids", shown() == "", shown())

-- In Onyxia, with no buffs: everything missing shows, except ROIDS (none in the bags) and OH Stone (no off-hand).
P.instance = 249
update()
check("all missing in Onyxia", shown() == "Flask,Mongoose,Firewater,Juju Power,Rumsey,Force/Root,Chili,Food,MH Stone",
    shown())
P.kind = "party"
update()
check("not in dungeons until it's ticked", shown() == "")
R.Places().dungeon = true
update()
check("in dungeons once it is", shown() ~= "")
P.kind = "none"
update()
check("not in the open world once unticked", shown() == "")
R.Places().world = true
update()
check("the open world once ticked", shown() ~= "")
P.kind = "pvp"
update()
check("never in battlegrounds", shown() == "")
P.kind = nil
R.Places().dungeon, R.Places().world = nil, nil
update()

-- The row is centred and closes up: 9 icons, 44 wide, 4 apart.
local first, last = icon("Flask")._point[4], icon("MH Stone")._point[4]
check("row centred", first == -(9 * 44 + 8 * 4) / 2 + 22 and last == -first, first .. " " .. last)

-- Clicking uses the first item from the list that's in the bags.
stub.bags = { [0] = { [1] = 13452, [2] = 13928, [3] = 20452, [4] = 5206, [5] = 8410 } }
stub.fire("BAG_UPDATE_DELAYED")
stub.tick(0.1)
check("click uses the item", icon("Mongoose"):GetAttribute("item") == "item:13452")
check("food: the first one in the bags", icon("Food"):GetAttribute("item") == "item:20452")
check("Force/Root falls back to the root", icon("Force/Root"):GetAttribute("item") == "item:5206")
check("none in the bags: nothing to use", icon("Flask"):GetAttribute("item") == nil and icon("Flask"):IsShown())
check("ROIDS shows once it's in the bags", icon("ROIDS"):IsShown())

-- How many are in the bags, in the icon's corner: all the choices together
check("how many", icon("Mongoose").count:GetText() == 1 and icon("Mongoose").count._color[2] == 1)
check("none: 0, in orange", icon("Flask").count:GetText() == 0 and icon("Flask").count._color[1] == ns.Skin.BAD[1]
    and icon("Flask").count._color[2] == ns.Skin.BAD[2])
check("none: faded to 60%, the words aren't", icon("Flask").icon:GetAlpha() == 0.6 and icon("Flask"):GetAlpha() == 1)
check("some: not faded", icon("Mongoose").icon:GetAlpha() == 1)
stub.bags[0][8] = icon("Flask").buff.items[1]
stub.fire("BAG_UPDATE_DELAYED")
stub.tick(0.1)
check("full again once there's one", icon("Flask").icon:GetAlpha() == 1)
stub.bags[0][8] = nil
stub.bags[0][6], stub.bags[0][7] = 20452, 13934
stub.fire("BAG_UPDATE_DELAYED")
stub.tick(0.1)
check("follows the bags, every food counted", icon("Food").count:GetText() == R.InBags(icon("Food").buff)
    and icon("Food").count:GetText() >= 3, icon("Food").count:GetText())
do
    local lines, old = {}, GameTooltip.AddLine
    GameTooltip.AddLine = function(_, text) lines[#lines + 1] = text end
    icon("Food")._scripts.OnEnter(icon("Food"))
    local text = table.concat(lines, "\n")
    check("the tooltip says how many of each", text:find("In your bags:\n   2 Item Name 20452", 1, true)
        and text:find("   1 Item Name 13934", 1, true), text)
    lines = {}
    icon("Mongoose")._scripts.OnEnter(icon("Mongoose"))
    check("not for a single kind", not table.concat(lines, "\n"):find("In your bags:", 1, true))
    GameTooltip.AddLine = old
end
stub.bags[0][6], stub.bags[0][7] = nil, nil
stub.fire("BAG_UPDATE_DELAYED")
stub.tick(0.1)

-- Hover shows the item, "Click to use" and the right-click menu.
local added = {}
GameTooltip.AddLine = function(_, text) added[#added + 1] = text end
GameTooltip.SetItemByID = function(_, id) GameTooltip._item = id end
icon("Mongoose")._scripts.OnEnter(icon("Mongoose"))
check("tooltip", GameTooltip._item == 13452 and added[#added - 1] == "Click to use"
    and added[#added] == "Right-click for the menu")

-- Buffs: one with plenty of time hides its icon; one with 5 minutes or less shows with a swipe;
-- Force/Root takes either buff; Chili and Food go by name; a buff without an end never shows.
local now = stub.now
P.buffs = {
    { name = "Elixir of the Mongoose", spellId = 17538, duration = 3600, expirationTime = now + 3000 },
    { name = "Winterfall Firewater", spellId = 17038, duration = 1200, expirationTime = now + 200 },
    { name = "Bogling Root", spellId = 5665, duration = 600, expirationTime = now + 500 },
    { name = "Dragonbreath Chili", spellId = 123, duration = 600, expirationTime = now + 400 },
    { name = "Well Fed", spellId = 456, duration = 0, expirationTime = 0 },
    { name = "Rage of Ages", spellId = 10667, duration = 3600, expirationTime = now + 300 },
}
update()
check("buff with time left hides", not icon("Mongoose"):IsShown())
check("buff running low shows", icon("Firewater"):IsShown())
check("swipe shows the time left", icon("Firewater").cooldown._cooldown[1] == now + 200 - 1200
    and icon("Firewater").cooldown._cooldown[2] == 1200 and icon("Firewater").cooldown:IsShown())
check("missing buff has no swipe", not icon("Flask").cooldown:IsShown())
check("Bogling Root counts for Force/Root", not icon("Force/Root"):IsShown())
check("Chili by name", not icon("Chili"):IsShown())
check("Well Fed with no end", not icon("Food"):IsShown())
check("exactly 300 s left shows", icon("ROIDS"):IsShown())

-- The time runs down: one second later, a buff that crossed 5 minutes shows, without any event.
stub.tick(101)
check("shows when it gets low", icon("Chili"):IsShown())

-- Stones: main hand fine, off hand a shield (no icon); then a weapon off hand with 4 minutes left.
P.enchant[16] = 1500
P.offhand = { 12345, 4, 6 }
update()
check("main-hand stone on", not icon("MH Stone"):IsShown())
check("no off-hand icon for a shield", not icon("OH Stone"):IsShown())
P.offhand = { 12346, 2, 7 }
P.enchant[17] = 240
update()
check("off-hand weapon low", icon("OH Stone"):IsShown() and icon("OH Stone").cooldown._cooldown[2] == 1800)
P.enchant[17] = nil
update()
check("off-hand weapon missing", icon("OH Stone"):IsShown() and not icon("OH Stone").cooldown:IsShown())

-- Combat: everything hides at once, and nothing changes until it ends.
local before = shown()
stub.fire("PLAYER_REGEN_DISABLED")
P.combat = true
check("hidden in combat", shown() == "")
P.buffs = {}
update()
check("nothing shown or moved in combat", shown() == "")
P.combat = false
stub.fire("PLAYER_REGEN_ENABLED")
stub.tick(0.1)
check("back after combat", shown() ~= "" and icon("Mongoose"):IsShown(), shown() .. " / " .. before)

-- Dead, or not a Warrior: hidden.
P.dead = true
update()
check("hidden while dead", shown() == "")
P.dead = false
P.class = "MAGE"
update()
check("any class, once it has picks", shown() ~= "")
P.class = "WARRIOR"

-- /wc reminder off, on, and test mode outside the raids.
SlashCmdList.WOWCONSUMES("icons off")
check("off", shown() == "" and WowConsumesCharDB.reminderOff)
SlashCmdList.WOWCONSUMES("reminder")
check("on again", shown() ~= "" and not WowConsumesCharDB.reminderOff)
P.instance = 0
update()
check("hidden outside again", shown() == "")
SlashCmdList.WOWCONSUMES("icons test")
check("the test shows an icon for every buff, anywhere", R.shown == #R.BUFFS and R.done:IsShown(), shown())
local used = false
for _, i in ipairs(R.icons) do used = used or i:GetAttribute("item") end
check("clicking a test icon uses nothing", not used)
SlashCmdList.WOWCONSUMES("icons test")
check("test off", shown() == "" and not R.done:IsShown())
SlashCmdList.WOWCONSUMES("icons test")
stub.fire("PLAYER_REGEN_DISABLED")
check("combat ends the test", not R.testing and shown() == "" and not R.done:IsShown())

-- Moving it: the lock shows at the top right whenever icons show; unlocking shows every icon, anywhere.
P.instance = 249
P.buffs = {}
update()
check("lock shows with the icons", R.lock:IsShown() and R.lock.state == "Locked" and not R.mover:IsShown())
check("lock at the top right", R.lock._point[1] == "BOTTOMRIGHT" and R.lock._point[3] == "TOPRIGHT")
check("30 by 30", R.lock:GetWidth() == 30 and R.lock:GetHeight() == 30)
check("a cog on its left", R.cog:IsShown() and R.cog._point[1] == "RIGHT" and R.cog._point[2] == R.lock
    and R.cog._point[3] == "LEFT")
check("as big as the lock looks (19 of its picture's 32)", math.abs(R.cog:GetWidth() - R.lock:GetWidth() * 19 / 32) < 1
    and R.cog:GetHeight() == R.cog:GetWidth())
do
    local file = io.open(dir .. "Media/cog.tga", "rb")
    check("with its picture", file ~= nil and R.cog.icon._texture == ns.Skin.MEDIA .. "cog.tga")
    file:close()
    R.cog:Click()
    check("it opens Options", ns.Options.frame and ns.Options.frame:IsShown())
    ns.Options.frame:Hide()
end
stub.fire("PLAYER_REGEN_DISABLED")
check("both go in combat", not R.lock:IsShown() and not R.cog:IsShown())
stub.fire("PLAYER_REGEN_ENABLED")
update()
check("and come back", R.lock:IsShown() and R.cog:IsShown())
check("holder as wide as the row", R.holder:GetWidth() == R.shown * 44 + (R.shown - 1) * 4)
P.instance = 0
update()
check("no lock when nothing shows", not R.lock:IsShown() and not R.cog:IsShown())
R.lock:Click()
stub.tick(0.1)
check("unlocked: every icon shows to drag", shown():gsub("[^,]", ""):len() == 10 and R.mover:IsShown()
    and R.lock.state == "Unlocked" and R.lock:IsShown())
R.mover._scripts.OnDragStart(R.mover)
R.holder._center = { 600, 700 } -- dragged up and right of the middle (500, 400)
R.mover._scripts.OnDragStop(R.mover)
check("place saved", WowConsumesCharDB.reminderPos[1] == 100 and WowConsumesCharDB.reminderPos[2] == 300)
check("placed there", R.holder._point[4] == 100 and R.holder._point[5] == 300)
R.lock:Click()
stub.tick(0.1)
check("locked again", shown() == "" and not R.mover:IsShown() and not R.lock:IsShown())
SlashCmdList.WOWCONSUMES("icons unlock")
check("unlock command", R.unlocked and R.mover:IsShown())
P.combat = true
SlashCmdList.WOWCONSUMES("icons lock")
check("no locking or moving in combat", R.unlocked)
P.combat = false
SlashCmdList.WOWCONSUMES("icons lock")
check("lock command", not R.unlocked)
SlashCmdList.WOWCONSUMES("reset")
check("reset puts it back", WowConsumesCharDB.reminderPos == nil and R.holder._point[4] == 0 and R.holder._point[5] == 220)

-- A secret value (Midnight-style, in combat) is skipped rather than breaking anything.
issecretvalue = function(v) return v == "secret" end
P.instance = 249
P.buffs = { { name = "secret", spellId = 17538, duration = 1, expirationTime = 1 } }
update()
check("secret buff ignored", icon("Mongoose"):IsShown())
issecretvalue = nil

do -- the game hides buffs from addons, out of combat too: no error, and no buff said to be missing
    local read = C_UnitAuras.GetAuraDataByIndex
    P.buffs = {}
    update()
    check("missing while they can be read", icon("Flask"):IsShown() and icon("Mongoose"):IsShown())
    local function hidden(how)
        update()
        check(how .. ": no buff said to be missing", not icon("Flask"):IsShown() and not icon("Mongoose"):IsShown(), shown())
        check(how .. ": stones still checked", icon("OH Stone"):IsShown(), shown())
        check(how .. ": nobody eating", R.Eating() == nil)
        R.SetLocked(false)
        check(how .. ": a click uses no buff", icon("Flask"):IsShown() and not icon("Flask"):GetAttribute("item"))
        R.SetLocked(true)
    end
    C_UnitAuras.GetAuraDataByIndex = function() error("GetAuraDataByIndex(): Auras cannot be accessed when secret") end
    hidden("refused")
    C_Secrets = { ShouldAurasBeSecret = function() return true end }
    hidden("the game says so")
    C_Secrets.ShouldAurasBeSecret = function() return false end
    C_UnitAuras.GetAuraDataByIndex = read
    stub.tick(1.1)
    check("back by itself once they can be read", icon("Flask"):IsShown() and icon("Mongoose"):IsShown(), shown())
    C_Secrets = nil
end

for _, line in ipairs(stub.printed) do
    check("no error printed", not line:find("hit an error"), line)
end

print("test_reminder.lua: " .. passed .. " checks passed")
return passed
