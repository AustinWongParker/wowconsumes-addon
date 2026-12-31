-- 1.4.0 and later features in tests/wow_stub.lua's pretend client: the search box in Options, the global cooldown's swipe on
-- the icons, "Eating..." while you eat, the "What Am I Missing?" window and its Auctionator list, the question before
-- an icon replaces a buff, the row of alternatives above an icon, and the tooltip when there's none in the bags.
--     lua tests/test_features.lua        (from the addon folder, Lua 5.1)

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
local R, O, UI = ns.Reminder, ns.Options, ns.UI
stub.fire("ADDON_LOADED", "WowConsumes")
stub.fire("PLAYER_LOGIN")

local function icon(label)
    for _, f in ipairs(R.icons) do
        if f.buff and f.buff.label == label then return f end
    end
end
local function update()
    stub.fire("UNIT_AURA", "player")
    stub.tick(0.1)
end
local function bags(list)
    local slots = {}
    for n, id in ipairs(list) do slots[n] = id end
    stub.bags = { [0] = slots }
    stub.fire("BAG_UPDATE_DELAYED")
    stub.tick(0.1)
end

-- The tooltip's lines, to read them back
local lines
GameTooltip.SetOwner = function() lines = {} end
GameTooltip.AddLine = function(_, text) lines[#lines + 1] = text end
GameTooltip.SetItemByID = function(_, id) GameTooltip._item = id end
local function said(text)
    for _, l in ipairs(lines or {}) do
        if l:find(text, 1, true) then return true end
    end
    return false
end
local function hover(f)
    f._scripts.OnEnter(f)
end

P.instance = 249 -- Onyxia: the icons show
update()
check("icons show in the raid", icon("Flask"):IsShown() and icon("Mongoose"):IsShown())

-- ------------------------------------------------------------------ 1. search
SlashCmdList.WOWCONSUMES("")
local f = O.frame
local box = f.search
check("a search box where the title was", box and f.title:GetText() == "" and box.hint:IsShown())
local function search(text)
    box:SetText(text)
    box._scripts.OnTextChanged(box)
end
check("the bosses page first", O.section == 0)
local function results() -- the names of the rows showing on the search's page
    local out = {}
    for _, chips in pairs(O.chips) do
        for _, c in ipairs(chips) do
            if c:GetParent() == f.pages[O.FOUND] and c:IsShown() then out[#out + 1] = c.text:GetText() end
        end
    end
    table.sort(out)
    return out
end
local function hints() -- the names dropped down
    local out = {}
    if box.list:IsShown() then
        for _, r in ipairs(box.list.rows) do
            if r:IsShown() then out[#out + 1] = r.name end
        end
    end
    return out
end
check("no names dropped down yet", #hints() == 0)
search("m")
check("one letter isn't a search yet", next(O.found) == nil and O.section == 0 and #hints() == 0)
search("mongoo")
check("finds the item", O.found[13452] and O.foundTabs[2] == 1, O.foundTabs[2])
check("narrows down to it", O.section == O.FOUND and f.pages[O.FOUND]:IsShown() and not f.pages[0]:IsShown()
    and table.concat(results(), ",") == "Elixir of the Mongoose", table.concat(results(), ","))
check("lights up its tab", f.tabs[2].found and f.tabs[2].find:IsShown())
check("and not the others", not f.tabs[1].found and not f.tabs[3].found)
check("a clear button", box.clear:IsShown() and not box.hint:IsShown())
check("its name drops down", #hints() == 1 and hints()[1] == "Elixir of the Mongoose")
check("with what was typed in gold", box.list.rows[1].text:GetText() == "Elixir of the |cffffd100Mongoo|rse",
    box.list.rows[1].text:GetText())
local lone
for _, c in ipairs(O.chips[13452]) do
    if c:GetParent() == f.pages[O.FOUND] then lone = c end
end
check("the find is under the names, not behind them", -lone._point[3] >= box.list:GetHeight(), lone._point[3])
O.DoneTyping()
check("and moves up when they go", #hints() == 0 and -lone._point[3] == 36, lone._point[3])
search("agility")
check("a row's name finds its items", O.found[9187] and O.found[13452] and O.found[250328])
check("in every tab with that row", O.foundTabs[2] and O.foundTabs[3], O.foundTabs[3])
check("the name with it in comes first", hints()[1] == "Elixir of Greater Agility", hints()[1])
search("elixir agility")
check("words in any order", O.found[9187] and O.found[13452] and hints()[1] == "Elixir of Greater Agility")
search("flask")
check("flasks", O.foundTabs[1] == 9 and #results() >= 9, O.foundTabs[1])
check("no more than 5 names", #hints() == 5 and not O.closest[6].name:find("^Elixir"), #hints())
search("explosives")
check("a category's own name shows all of it", O.foundTabs[10] and #results() > 0 and #hints() > 0)

-- Letter by letter to a whole name: each letter leaves as many or fewer
local before
for n = 2, #"arcane elixir" do
    search(("arcane elixir"):sub(1, n))
    local now = #results()
    check("narrower with " .. n .. " letters", not before or now <= before, now)
    before = now
    if n == 9 then
        check("closest first", hints()[1] == "Arcane Elixir" and #hints() > 1, table.concat(hints(), ","))
    end
end
check("the exact name: only that", table.concat(results(), ",") == "Arcane Elixir", table.concat(results(), ","))
check("and the names go away", #hints() == 0)

-- Every consume can be reached by its name, and is the only one left then
for id, i in pairs(ns.Data.items) do
    if O.chips[id] then
        local _, _, _, close = O.Find("  " .. i[1]:upper() .. " ")
        check("exact: " .. i[1], close[1] and close[1].close == 0 and close[#close].name:lower() == i[1]:lower())
    end
end

search("arcane")
local pick = box.list.rows[2]
local name = pick.name
pick:Click()
check("a click fills in the name", box:GetText() == name and #hints() == 0 and table.concat(results(), ",") == name)
box._scripts.OnTextChanged(box) -- the game says so once more
check("nothing more happens", O.section == O.FOUND and #hints() == 0)
local id
for k in pairs(O.found) do id = k end
local chip
for _, c in ipairs(O.chips[id]) do
    if c:GetParent() == f.pages[O.FOUND] then chip = c end
end
local had = chip.on
chip:Click()
check("a click on a find picks it", chip.on == not had and O.section == O.FOUND)
chip:Click()
check("and again takes it out", chip.on == had)

search("zzzz")
check("nothing found: says so", next(O.found) == nil and #results() == 0 and #hints() == 0
    and f.pages[O.FOUND].none:IsShown() and f.pages[O.FOUND].none:GetText() == 'No consumes match "zzzz"')
search("%a[")
check("odd characters are only text", next(O.found) == nil)
search("dumpl")
check("food", O.found[20452] and O.foundTabs[3] and not f.pages[O.FOUND].none:IsShown())
box._scripts.OnEnterPressed(box)
check("Enter puts the names away, the finds stay", #hints() == 0 and O.section == O.FOUND and #results() == 1)
box._scripts.OnEditFocusGained(box)
check("back in the box: the names again", #hints() == 1)
box._scripts.OnEditFocusLost(box)
check("out of it: gone", #hints() == 0)
f.tabs[3]:Click()
check("a tab ends the search and shows all of it", O.section == 3 and box:GetText() == "" and not f.tabs[3].found
    and not f.pages[O.FOUND]:IsShown() and not box.clear:IsShown())
search("mongoose")
box.clear:Click()
check("clear: back to where you were", O.section == 3 and next(O.found) == nil and not f.tabs[2].found
    and box:GetText() == "" and not box.clear:IsShown())
search("titans")
box._scripts.OnEscapePressed(box)
check("Escape clears it", box:GetText() == "" and next(O.found) == nil and O.section == 3 and #hints() == 0)
search("titans")
O.empty = 1
O.AddCard()
check("the + keeps the search", O.section == O.FOUND)
O.empty = 1
O.ShowSection(0)
f:Hide()

-- ------------------------------------------------------------------ 7. none in the bags
bags({})
update()
hover(icon("Flask"))
check("none in the bags: says so", said("None in your bags") and not said("Click to use"))
hover(icon("Food"))
check("several to choose from: lists them", said("None of these in your bags:"))
check("the tooltip still shows the item", GameTooltip._item == icon("Food").buff.items[1])

-- ------------------------------------------------------------------ 2. the global cooldown
bags({ 13452, 274274 })
local now = stub.now
C_Container.GetItemCooldown = function() return now - 0.5, 1.5, 1 end
stub.fire("SPELL_UPDATE_COOLDOWN")
stub.tick(0.1)
check("swipe while on the global cooldown", icon("Mongoose").gcd:IsShown()
    and icon("Mongoose").gcd._cooldown[1] == now - 0.5 and icon("Mongoose").gcd._cooldown[2] == 1.5)
check("not on an icon with nothing to use", not icon("Juju Power").gcd:IsShown())
check("apart from the buff's own timer", not icon("Mongoose").cooldown:IsShown())
stub.tick(2)
check("gone once it's over", not icon("Mongoose").gcd:IsShown())
C_Container.GetItemCooldown = function() return 0, 0, 1 end
C_Spell = { GetSpellCooldown = function(id)
    if id == 61304 then return { startTime = stub.now, duration = 1.5, isEnabled = true } end
end }
stub.fire("SPELL_UPDATE_COOLDOWN")
stub.tick(0.1)
check("the game's global cooldown spell too", icon("Flask").gcd:IsShown() and icon("Mongoose").gcd:IsShown())
C_Spell = nil
stub.fire("SPELL_UPDATE_COOLDOWN")
stub.tick(0.1)
check("off again", not icon("Flask").gcd:IsShown())

-- ------------------------------------------------------------------ 3. eating
now = stub.now
bags({ 20452, 20452 })
P.buffs = { { name = "Food", spellId = 1131, duration = 30, expirationTime = now + 25 } }
update()
local food = icon("Food")
check("eating shows on the food icon", food:IsShown() and food.label:GetText() == "Fed in 5s", food.label:GetText())
check("with the time until Well Fed", food.cooldown:IsShown() and food.cooldown._cooldown[1] == now - 5
    and food.cooldown._cooldown[2] == 10)
stub.tick(0.5)
check("counts down by itself", food.label:GetText() == "Fed in 5s")
stub.tick(0.6)
check("second by second", food.label:GetText() == "Fed in 4s", food.label:GetText())
check("a click doesn't start eating again", food:GetAttribute("item") == nil)
hover(food)
check("its tooltip", said("Eating: Well Fed comes after 10 seconds"))
stub.tick(5)
update()
check("no Well Fed after 10 seconds: just eating, no swipe", food:IsShown() and food.label:GetText() == "Eating..."
    and not food.cooldown:IsShown())
P.buffs = {}
update()
P.buffs = { { name = "Food", spellId = 1131, duration = 0, expirationTime = 0 } }
update()
check("the game doesn't say when: 10 seconds from now", food.label:GetText() == "Fed in 10s"
    and food.cooldown._cooldown[2] == 10, food.label:GetText())
stub.tick(3)
update()
check("and not from each look", food.label:GetText() == "Fed in 7s", food.label:GetText())
now = stub.now
P.buffs = { { name = "Food", spellId = 1131, duration = 30, expirationTime = now + 15 },
    { name = "Well Fed", spellId = 456, duration = 900, expirationTime = now + 900 } }
update()
check("Well Fed: the icon goes", not food:IsShown())
P.buffs = {}
update()
stub.fire("UNIT_AURA", "player")
check("up again: no more Eating", food:IsShown() and food.label:GetText() == "Food")

-- ------------------------------------------------------------------ 4. what am I missing?
bags({ 274274, 13452 })
UI.Refresh()
ns.Options.Show()
ns.Options.frame.list:Click()
local m = UI.missing
check("Options' What Am I Missing? opens it", m and m:IsShown() and m.title:GetText() == "What Am I Missing?")
local missing = ns.Highlight.Missing()
local items, parts = {}, {}
for _, r in ipairs(m.rows) do
    if r:IsShown() then table.insert(r.part and parts or items, r) end
end
check("a row for each thing to get", #missing > 0 and #items == #missing, #items .. " " .. #missing)
check("with its icon and how many more, as the Consumes list said it", m.rows[1].icon._texture ~= nil
    and m.rows[1].count:GetText():find("Get " .. missing[1].short .. " more", 1, true)
    and m.rows[1].count:GetText():find("(" .. missing[1].have .. "/" .. missing[1].qty .. ")", 1, true),
    m.rows[1].count:GetText())
-- 1.6.0: under a Blasted Lands buff, a line for each part to hand in
local roidsRow
for n, r in ipairs(m.rows) do
    if r:IsShown() and r.itemID == 8410 then roidsRow = n end
end
check("R.O.I.D.S. has a row", roidsRow ~= nil)
check("then its 3 parts under it", #parts == 3 and m.rows[roidsRow + 1].part and m.rows[roidsRow + 3].part
    and not (m.rows[roidsRow + 4] and m.rows[roidsRow + 4]:IsShown() and m.rows[roidsRow + 4].part))
local jowl = m.rows[roidsRow + 1]
check("each part says how many and what", jowl.itemID == 8391
    and jowl.name:GetText():find("3 x |cffffffffItem Name 8391", 1, true), jowl.name:GetText())
check("and how many more to get", jowl.count:GetText():find("Get 3 more", 1, true), jowl.count:GetText())
check("set in under the item, smaller", jowl._point[4] == 30 and m.rows[roidsRow]._point[4] == 0
    and jowl:GetHeight() < m.rows[roidsRow]:GetHeight())
check("the flask in the bags isn't missing", (function()
    for _, e in ipairs(missing) do if e.id == 274274 then return false end end
    return true
end)())
m.export:Click()
local copied = WowConsumesLink.edit:GetText()
check("exports to Auctionator", WowConsumesLink:IsShown() and copied:sub(1, 23) == "WoW Consumes - Missing^", copied)
local terms = 0
for _ in copied:gmatch("%^") do terms = terms + 1 end
local roids
for _, e in ipairs(missing) do if e.id == 8410 then roids = e end end
check("R.O.I.D.S. is missing", roids and roids.short == 1)
check("one term per thing to buy: R.O.I.D.S. is its 3 parts", terms == #missing + 2, terms)
-- 1.5.0: a Blasted Lands buff is bought as the parts to hand in for it
check("not R.O.I.D.S. itself", not copied:find('"Item Name 8410"', 1, true), copied)
check("its parts, times how many", copied:find('"Item Name 8391"' .. string.rep(";", 13) .. "3", 1, true)
    and copied:find('"Item Name 8392"' .. string.rep(";", 13) .. "2", 1, true)
    and copied:find('"Item Name 8393"' .. string.rep(";", 13) .. "1", 1, true), copied)
check("with how many to buy", copied:find('"Item Name ' .. missing[1].id .. '"' .. string.rep(";", 13) .. missing[1].short, 1, true))
WowConsumesLink:Hide()
local S = ns.Stack
local function line(list, id)
    for _, e in ipairs(list) do if e.id == id then return e.qty end end
end
local shop = S.Shopping({ { id = 8410, qty = 2 }, { id = 8411, qty = 1 }, { id = 13452, qty = 5 } })
check("two of them: twice the parts", line(shop, 8391) == 6 and line(shop, 8393) == 2 + 2)
check("parts two buffs share are added up", line(shop, 8392) == 4 + 3 and line(shop, 8394) == 1)
check("other items as they were", line(shop, 13452) == 5 and not line(shop, 8410) and not line(shop, 8411))
check("in the list's order", shop[1].id == 8391 and shop[#shop].id == 13452)
check("named even before the game knows them", shop[1].name == "Snickerfang Jowl")
local held = { [8391] = 4, [8393] = 9 }
shop = S.Shopping({ { id = 8410, qty = 2 } }, function(id) return held[id] or 0 end)
check("less the parts in the bags", line(shop, 8391) == 2 and line(shop, 8392) == 4 and not line(shop, 8393))
check("every Blasted Lands buff has its parts", (function()
    for id, i in pairs(ns.Data.items) do
        if i[3][1] == "blasted" and not S.TURNINS[id] then return false end
    end
    return true
end)())
-- everything in the bags
local all = {}
for _, e in ipairs(missing) do for _ = 1, e.qty do all[#all + 1] = e.id end end
all[#all + 1] = 274274
all[#all + 1] = 13452
bags(all)
check("all set", #ns.Highlight.Missing() == 0 and m.summary:GetText():find("All set") and not m.export:IsEnabled())
-- 1.8.0: a faint glow behind what's missing, which Row glow at the top right turns off
bags({ 274274, 13452 })
check("Row glow, top right, on to begin with", m.glowCheck._point[1] == "TOPRIGHT" and m.glowCheck:GetChecked()
    and m.glowCheck.label:GetText() == "Row glow" and WowConsumesCharDB.missingGlowOff == nil)
check("the missing rows glow", m.rows[roidsRow].glow:IsShown() and m.rows[roidsRow].pulse:IsPlaying())
check("faintly", UI.GLOW <= 0.1 and m.rows[roidsRow].glow._vertex[4] == UI.GLOW)
check("and slowly", m.rows[roidsRow].fade:GetDuration() == UI.PULSE and UI.PULSE >= 2)
check("parts still to get glow too", m.rows[roidsRow + 1].glow:IsShown())
-- 1.18.0: the look of Options: its name as a heading, a rounded row each with an orange outline, Options' buttons
check("its name is a heading, clear of Row glow", m.title == m.head.text and m.head.line ~= nil
    and m.head:GetWidth() + m.glowCheck.label:GetStringWidth() + 90 < m:GetWidth())
local function outlined(r) return r.ring:IsShown() and math.abs(r.ring._vertex[1] - ns.Skin.BAD[1]) < 0.01 end
check("what's missing has an orange outline, its parts don't", outlined(m.rows[roidsRow])
    and not m.rows[roidsRow + 1].ring:IsShown())
check("Export has Auctionator's hammer, as in Options",
    m.export.picture._texture == ns.Options.frame.auction.picture._texture)
do -- a long list on a small screen: the window stops at the screen's height and its rows scroll
    local all, was = m:GetHeight(), UIParent.GetHeight
    check("as tall as its rows", all >= 128 + m.body:GetHeight() + 56)
    UIParent.GetHeight = function() return 420 end
    UI.Refresh()
    check("never taller than the screen", m:GetHeight() == math.min(all, 380) and m.rows[1]._parent == m.body)
    UIParent.GetHeight = was
    UI.Refresh()
    check("and back", m:GetHeight() == all)
end
m.glowCheck:SetChecked(false)
m.glowCheck:Click()
check("unticked: no glow, kept per character", WowConsumesCharDB.missingGlowOff == true
    and not m.rows[roidsRow].glow:IsShown() and not m.rows[roidsRow].pulse:IsPlaying())
m:Hide()
m:Show()
check("no outline then either", not m.rows[roidsRow].ring:IsShown())
check("still off when it opens again", not m.glowCheck:GetChecked() and not m.rows[roidsRow].glow:IsShown())
m.glowCheck:SetChecked(true)
m.glowCheck:Click()
check("ticked again: it glows", WowConsumesCharDB.missingGlowOff == nil and m.rows[roidsRow].glow:IsShown())
-- parts in the bags count for the parts' lines
bags({ 274274, 13452, 8391, 8391 })
jowl = m.rows[roidsRow + 1]
check("parts in the bags count", jowl.count:GetText():find("Get 1 more", 1, true)
    and jowl.count:GetText():find("(2/3)", 1, true), jowl.count:GetText())
bags({ 274274, 13452, 8391, 8391, 8391 })
check("enough of a part: Ready", m.rows[roidsRow + 1].count:GetText():find("Ready", 1, true))
check("a part you've enough of doesn't glow", not m.rows[roidsRow + 1].glow:IsShown()
    and m.rows[roidsRow + 2].glow:IsShown())
m:Hide()
ns.Options.frame:Hide()

-- ------------------------------------------------------------------ 5. asking before replacing a buff
bags({ 13452, 274274 })
now = stub.now
-- Grizzly takes Mongoose's crit spot, so while it has plenty of time Mongoose's icon stays away (1.4.2)
P.buffs = { { name = "Elixir of the Grizzly", spellId = 1250986, duration = 3600, expirationTime = now + 3000 } }
update()
local mongoose = icon("Mongoose")
check("Grizzly has plenty of time: it counts, so Mongoose hides", not mongoose:IsShown())
-- Grizzly running low: Mongoose shows, and asks before replacing it
P.buffs[1].expirationTime = now + 200
update()
check("Mongoose still missing", mongoose:IsShown() and mongoose.itemID == 13452)
check("it knows Grizzly would go", #mongoose.overrides == 1 and mongoose.overrides[1].name == "Elixir of the Grizzly")
check("so a click doesn't use it straight away", mongoose:GetAttribute("type") == nil)
hover(mongoose)
check("the tooltip says so", said("Replaces your Elixir of the Grizzly") and said("Click to use"))
mongoose:Click()
local ask = WowConsumesConfirm
check("asks first", ask and ask:IsShown() and ask.text:GetText():find("Elixir of the Grizzly", 1, true)
    and ask.text:GetText():find("crit", 1, true), ask and ask.text:GetText())
check("Continue uses it", WowConsumesConfirmUse._template == "SecureActionButtonTemplate"
    and WowConsumesConfirmUse:GetAttribute("type") == "item"
    and WowConsumesConfirmUse:GetAttribute("item") == "item:13452")
ask.cancel:Click()
check("Cancel closes it", not ask:IsShown())
mongoose:Click()
WowConsumesConfirmUse:Click("LeftButton", false)
check("Continue closes it too", not ask:IsShown())
check("nothing to ask about for the flask", #icon("Flask").overrides == 0 and icon("Flask"):GetAttribute("type") == "item")
mongoose:Click()
stub.fire("PLAYER_REGEN_DISABLED")
check("combat closes the question", not ask:IsShown())
P.combat = false
stub.fire("PLAYER_REGEN_ENABLED")
P.buffs = {}
update()
check("no Grizzly: uses it straight away", mongoose:GetAttribute("type") == "item" and #mongoose.overrides == 0)
mongoose:Click()
check("no question then", not ask:IsShown())
-- Well Fed with plenty of time: another food would replace it. Running low, eating again is the point.
check("Well Fed, plenty left", #R.Overrides(20452, {}) == 0)
P.buffs = { { name = "Well Fed", spellId = 456, duration = 900, expirationTime = stub.now + 800 } }
check("Well Fed, plenty left: ask", #R.Overrides(20452, {}) == 1)
P.buffs = { { name = "Well Fed", spellId = 456, duration = 900, expirationTime = stub.now + 100 } }
check("running low: don't", #R.Overrides(20452, {}) == 0)
P.buffs = {}
check("potions replace nothing", #R.Overrides(13446, {}) == 0)

-- ------------------------------------------------------------------ 6. alternatives above the icon
bags({ 274274, 13510, 13512, 13452, 9187 })
update()
local flask = icon("Flask")
hover(flask)
local fly = R.flyout
local function alts()
    local out = {}
    for _, a in ipairs(fly.buttons) do
        if a:IsShown() then out[#out + 1] = a.itemID end
    end
    return table.concat(out, ",")
end
check("other flasks show above the icon", fly:IsShown() and alts() == "13510,13512", alts())
check("not the one the icon uses, nor ones not in the bags", not alts():find("274274") and not alts():find("13511"))
check("above it", fly._point[1] == "BOTTOM" and fly._point[2] == flask and fly._point[3] == "TOP")
local a = fly.buttons[1]
check("they're clickable", a._template == "SecureActionButtonTemplate" and a:GetAttribute("type") == "item"
    and a:GetAttribute("item") == "item:13510")
a._scripts.OnEnter(a)
check("with a tooltip", GameTooltip._item == 13510 and said("Click to use"))
hover(icon("Mongoose"))
check("Mongoose: other Agility and crit elixirs", alts() == "9187", alts())
a = fly.buttons[1]
a:Click()
check("a click closes the row", not fly:IsShown())
hover(icon("Juju Power"))
check("nothing else in the bags: no row", not fly:IsShown())
hover(flask)
fly.IsMouseOver = function() return false end
flask.IsMouseOver = function() return false end
stub.tick(0.2)
check("stays a moment after the mouse leaves", fly:IsShown())
stub.tick(0.2)
check("then closes", not fly:IsShown())
-- one that would replace a buff asks first, as the icon does
P.buffs = { { name = "Flask of the Titans", spellId = 17626, duration = 7200, expirationTime = stub.now + 200 } }
update()
hover(flask)
check("the Titans' buff is running low, so the icon shows", flask:IsShown())
local supreme
for _, b in ipairs(fly.buttons) do if b:IsShown() and b.itemID == 13512 then supreme = b end end
check("Supreme Power would replace Titans", supreme and #supreme.overrides == 1 and supreme:GetAttribute("type") == nil)
supreme:Click()
check("so it asks", WowConsumesConfirm:IsShown() and WowConsumesConfirmUse:GetAttribute("item") == "item:13512")
WowConsumesConfirm.cancel:Click()
-- off hand: no oils
local oh = { kind = "weapon", slot = 17, items = { 12404 } }
bags({ 12404, 18262, 20749 })
local list = table.concat(R.Alternatives(oh, 12404), ",")
check("off hand: stones, not oils", list == "18262", list)
check("main hand: oils too", table.concat(R.Alternatives({ kind = "weapon", slot = 16, items = { 12404 } }, 12404), ",")
    == "18262,20749")
-- the test and combat
R.Test(true)
hover(flask)
check("not while testing", not fly:IsShown() and said("Test: clicking uses nothing"))
R.Test(false)
P.buffs = {}
update()
hover(flask)
stub.fire("PLAYER_REGEN_DISABLED")
check("combat hides the row", not fly:IsShown())

-- ------------------------------------------------------------------ 1.4.1: the open world to begin with
local saved = WowConsumesCharDB.remindIn
WowConsumesCharDB.remindIn = nil
check("a new character: raids and the open world", R.Places().raid and R.Places().world)
WowConsumesCharDB.remindIn = { raid = true }
check("a saved setting stays as it is", R.Places().raid and not R.Places().world)
WowConsumesCharDB.remindIn = saved

-- ------------------------------------------------------------------ 1.6.1: What Am I Missing?'s colour, and its x
local K = ns.Skin
ns.Options.Show()
local list, glow = ns.Options.frame.list, ns.Options.frame.glow
local function same(v, c) return v and math.abs(v[1] - c[1]) < 0.001 and math.abs(v[2] - c[2]) < 0.001
    and math.abs(v[3] - c[3]) < 0.001 and v[4] == 1 end
check("Options' What Am I Missing? is the tan's triad purple", same(list.bg._vertex, K.TRIAD_PURPLE), list.bg._vertex
    and table.concat(list.bg._vertex, ","))
check("with the tan buttons' dark text", same(list.label._color, K.BUTTON_TEXT))
check("Highlight in bags stays tan", same(glow.bg._vertex, K.BAR))
check("the triad: a third of the way round from the tan, each way", (function()
    local function hue(c)
        local r, g, b = c[1], c[2], c[3]
        local hi, lo = math.max(r, g, b), math.min(r, g, b)
        local h
        if hi == r then h = ((g - b) / (hi - lo)) % 6 elseif hi == g then h = (b - r) / (hi - lo) + 2
        else h = (r - g) / (hi - lo) + 4 end
        return h * 60
    end
    local t = hue(K.BAR)
    return math.abs((hue(K.TRIAD_GREEN) - t) - 120) < 2 and math.abs((hue(K.TRIAD_PURPLE) - t) - 240) < 2
end)())
list:Disable()
check("switched off it's dark like the others", same(list.label._color, K.DIM))
list:SetEnabled(true)
check("and purple again", same(list.bg._vertex, K.TRIAD_PURPLE))
list:Click()
local mw = UI.missing
check("the x sits above the window", mw.close:GetFrameLevel() > mw:GetFrameLevel())
check("wide enough for its title and Row glow", mw:GetWidth() >= 460)
mw:Hide()
ns.Options.frame:Hide()

-- ------------------------------------------------------------------ 1.4.2: a buff that takes the same spot counts
local picks = WowConsumesCharDB.picks
WowConsumesCharDB.picks = { 12820, 12451 } -- Winterfall Firewater, Juju Power: nothing else picked
R.Rebuild()
bags({ 12820, 12460, 12451, 9206 })
P.buffs = {}
update()
check("Firewater and Juju Power missing", icon("Firewater"):IsShown() and icon("Juju Power"):IsShown())
P.buffs = { { name = "Juju Might", spellId = 16329, duration = 600, expirationTime = stub.now + 500 } }
update()
check("Juju Might used instead: Firewater's icon goes", not icon("Firewater"):IsShown())
check("Juju Power is another spot: it stays", icon("Juju Power"):IsShown())
P.buffs = { { name = "Juju Might", spellId = 16329, duration = 600, expirationTime = stub.now + 100 } }
update()
check("the other one running low: Firewater shows again", icon("Firewater"):IsShown()
    and icon("Firewater").cooldown:IsShown())
P.buffs = {
    { name = "Juju Might", spellId = 16329, duration = 600, expirationTime = stub.now + 100 },
    { name = "Elixir of Greater Strength", spellId = 11405, duration = 3600, expirationTime = stub.now + 3000 },
}
update()
check("Greater Strength takes Juju Power's spot", not icon("Juju Power"):IsShown())
check("by name too", R.Covers(icon("Firewater").buff).names[1] == "Winterfall Firewater")
P.buffs = { { name = "Distilled Firewater", spellId = 1, duration = 3600, expirationTime = stub.now + 3000 } }
update()
check("an item the game gives no spell for counts by name", not icon("Firewater"):IsShown())
WowConsumesCharDB.picks = picks
P.buffs = {}
R.Rebuild()

-- ------------------------------------------------------------------ 1.10.0: the minimap button
local mini = WowConsumesMinimapButton
check("a button on the minimap", mini and mini:GetParent() == Minimap and mini:IsShown())
check("the addon's picture, cut round, in the game's gold ring", mini.icon._texture == ns.Skin.LOGO)
local _, _, _, x, y = unpack(mini._point)
check("bottom left of the minimap to begin with", x < 0 and y < 0 and math.abs(x - y) < 0.01
    and math.abs(math.sqrt(x * x + y * y) - 80) < 0.01, x .. "," .. y)
local title
GameTooltip.SetText = function(_, text) title = text end
hover(mini)
check("its tooltip says wowconsumes", title == "wowconsumes")
check("then Track what consumes you need!", lines[1] == "Track what consumes you need!")
check("and what a click does", said("Click: Options") and said("Right-click: What Am I Missing?"))
GameTooltip.SetText = nil
ns.Options.frame:Hide()
mini:Click("LeftButton")
check("a click opens Options", ns.Options.frame:IsShown())
mini:Click("LeftButton")
check("and again closes it", not ns.Options.frame:IsShown())
mini:Click("RightButton")
check("a right-click opens What Am I Missing?", UI.missing:IsShown())
UI.missing:Hide()
-- dragged round the edge: it follows the mouse, and the place is kept
mini._scripts.OnDragStart(mini)
GetCursorPosition = function() return 500 + 30, 400 + 30 end -- up and right of the minimap's middle
mini._scripts.OnUpdate(mini)
mini._scripts.OnDragStop(mini)
check("dragged to the top right", WowConsumesCharDB.minimapAngle == 45 and mini._scripts.OnUpdate == nil)
_, _, _, x, y = unpack(mini._point)
check("on the edge there", x > 0 and y > 0 and math.abs(math.sqrt(x * x + y * y) - 80) < 0.01)
SlashCmdList.WOWCONSUMES("reset")
check("/wc reset puts it back", WowConsumesCharDB.minimapAngle == nil and select(4, unpack(mini._point)) < 0)
SlashCmdList.WOWCONSUMES("minimap")
check("/wc minimap hides it, kept per character", not mini:IsShown() and WowConsumesCharDB.minimapHide == true)
SlashCmdList.WOWCONSUMES("minimap")
check("and brings it back", mini:IsShown() and WowConsumesCharDB.minimapHide == nil)

for _, line in ipairs(stub.printed) do
    check("no error printed", not line:find("hit an error"), line)
end

print("test_features.lua: " .. passed .. " checks passed")
return passed
