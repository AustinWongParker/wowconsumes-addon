-- The raid's length and wipes, above the cards in Options, in tests/wow_stub.lua's pretend client: what they do to
-- the amounts, N/A, the two dropdowns, and that the amounts follow a list through edits, Undo and custom lists.
--     lua tests/test_raid.lua        (from the addon folder, Lua 5.1)

local dir = WC_DIR or (arg and arg[0] and arg[0]:match("^(.-)[^/\\]*$") .. "../") or "./"
local stub = assert(loadfile(dir .. "tests/wow_stub.lua"))()

local passed = 0
local function check(name, cond, detail)
    if not cond then
        error("FAILED: " .. name .. (detail ~= nil and (": " .. tostring(detail)) or ""), 2)
    end
    passed = passed + 1
end

local ns = stub.load(dir, WC_TOC or "WowConsumes.toc")
local O, R = ns.Options, ns.Raid
stub.fire("ADDON_LOADED", "WowConsumes")
stub.fire("PLAYER_LOGIN")
local db = WowConsumesCharDB

local TITANS, MONGOOSE, RAGE, STEAK, STONE, MIGHT = 13510, 13452, 13442, 250070, 18262, 12460
local function is(name, got, want) check(name, got == want, tostring(got) .. ", not " .. tostring(want)) end
local function raid(hours, wipes) db.raidHours, db.raidWipes = hours, wipes end

-- ------------------------------------------------------------------ the sums, for 8 bosses
is("N/A: a flask per boss", R.Amount(TITANS, 8, 1, 8), 8)
raid(3, nil)
is("3 hours: 2 flasks", R.Amount(TITANS, 8, 1, 8), 2)
is("3 hours: 3 elixirs", R.Amount(MONGOOSE, 8, 1, 8), 3)
is("potions are per pull, whatever the length", R.Amount(RAGE, 16, 2, 8), 16)
raid(3, 3)
is("3 wipes: still 2 flasks", R.Amount(TITANS, 8, 1, 8), 2)
is("3 wipes: 6 elixirs", R.Amount(MONGOOSE, 8, 1, 8), 6)
is("3 wipes: 3 more pulls of potions", R.Amount(RAGE, 16, 2, 8), 22)
is("15 minute food: never more than one a pull", R.Amount(STEAK, 8, 1, 8), 11)
is("10 minute Juju Might too", R.Amount(MIGHT, 8, 1, 8), 11)
is("stones: both weapons, every 30 minutes, kept through death", R.Amount(STONE, 16, 2, 8), 12)
is("an elixir half the bosses want", R.Amount(MONGOOSE, 4, 1, 8), 6)
is("one only one boss wants", R.Amount(MONGOOSE, 1, 1, 8), 2)
raid(nil, 3)
is("only wipes: flasks stay", R.Amount(TITANS, 8, 1, 8), 8)
is("only wipes: one more elixir each", R.Amount(MONGOOSE, 8, 1, 8), 11)
raid(2, nil)
is("exactly 2 hours: 1 flask", R.Amount(TITANS, 8, 1, 8), 1)
raid(8, 20)
is("one boss, a long night: never more than the pulls", R.Amount(MONGOOSE, 1, 1, 1), 21)
raid(1.5, nil)
is("an hour and a half: 2 elixirs", R.Amount(MONGOOSE, 8, 1, 8), 2)
raid(nil, nil)

-- how long things last, and what stays on
local function lasts(id, minutes, stays)
    local m, s = R.Lasts(id)
    check("lasts: " .. id, m == minutes and (s or false) == (stays or false), tostring(m) .. " " .. tostring(s))
end
lasts(TITANS, 120, true)
lasts(274274, 120, true)
lasts(13506, nil)
lasts(MONGOOSE, 60)
lasts(8410, 60)
lasts(12451, 30)
lasts(MIGHT, 10)
lasts(STEAK, 15)
lasts(13928, 15)
lasts(STONE, 30, true)
lasts(RAGE, nil)
lasts(1, nil)

-- ------------------------------------------------------------------ in the window
SlashCmdList.WOWCONSUMES("")
local f = O.frame
local function choose(b, label)
    b:Click()
    check("the list opens", b.cover:IsShown())
    for _, r in ipairs(b.rows) do
        if r.text:GetText() == label then
            r:Click()
            check("and closes", not b.cover:IsShown())
            return
        end
    end
    error("no choice " .. label)
end
local function amounts()
    local out = {}
    for _, b in ipairs(f.boxes) do
        if b:IsShown() and b.itemID then
            out[b.itemID] = tonumber((b.need:GetText():gsub("x", ""))) or 1
        end
    end
    return out
end
local function same(a, b)
    for id, n in pairs(a) do if b[id] ~= n then return false end end
    for id in pairs(b) do if not a[id] then return false end end
    return true
end
check("both start on N/A", f.raid.hours.text:GetText() == "N/A" and f.raid.wipes.text:GetText() == "N/A")
check("and N/A is the first choice in both", f.raid.hours.rows[1].text:GetText() == "N/A"
    and f.raid.wipes.rows[1].text:GetText() == "N/A")
is("a list that isn't from bosses", f.raid.note:GetText(), "Pick bosses to use these")
local mine = ns.plan.raw
choose(f.raid.hours, "3 hours")
is("stays as it is", ns.plan.raw, mine)
choose(f.raid.hours, "N/A")

O.spec = "Fury"
local page = f.pages[0]
local eight = {}
for _, entry in ipairs(ns.Bosses) do
    if entry[1] == "Hyjal Summit" and #eight < 8 then eight[#eight + 1] = entry end
end
O.Raid(eight)
local before, raw = amounts(), ns.plan.raw
check("8 bosses, as before this was added", raw == ns.BossesPlan(eight, "Fury", "8 bosses").raw and before[MONGOOSE] == 8,
    before[MONGOOSE])
is("what it's for", f.raid.note:GetText(), "Amounts for 8 bosses")
choose(f.raid.hours, "3 hours")
local flask
for id in pairs(before) do if select(2, R.Lasts(id)) and R.Lasts(id) == 120 then flask = id end end
local now = amounts()
is("3 hours: 3 Mongoose", now[MONGOOSE], 3)
if flask then is("3 hours: 2 flasks", now[flask], math.min(2, before[flask])) end
choose(f.raid.wipes, "3 wipes")
is("3 wipes: 6 Mongoose", amounts()[MONGOOSE], 6)
is("what it's for now", f.raid.note:GetText(), "Amounts for 8 bosses, 3 hours, 3 wipes")
check("the bosses are still picked", db.boss and #db.boss.set == 8)
check("kept for the character", db.raidHours == 3 and db.raidWipes == 3 and db.import == ns.plan.raw)
check("Auctionator buys as many", O.AuctionatorString():find('Item Name 13452"' .. string.rep(";", 13) .. "6", 1, true)
    or O.AuctionatorString():find('Elixir of the Mongoose"' .. string.rep(";", 13) .. "6", 1, true), O.AuctionatorString())
local short
for _, m in ipairs(ns.UI.Missing()) do if m.id == MONGOOSE then short = m.short end end
is("What Am I Missing? too", short, 6)

-- the reload, and a list picked before this version
stub.fire("PLAYER_LOGIN")
is("the reload check leaves it alone", amounts()[MONGOOSE], 6)
db.base = nil
stub.fire("PLAYER_LOGIN")
check("bosses picked in an older version work too", db.base and db.base.bosses == 8)

-- taking a card out, and putting it back
O.Pick(MONGOOSE)
check("the player's own list now", db.boss == nil)
choose(f.raid.wipes, "5 wipes")
O.Pick(MONGOOSE)
is("the amounts still follow", amounts()[MONGOOSE], 8)
O.Pick(9264) -- Elixir of Shadow Power: no Fury list has it
is("one the player adds counts as well", amounts()[9264], 8)
choose(f.raid.hours, "N/A")
choose(f.raid.wipes, "N/A")
is("and is one again on N/A", amounts()[9264], 1)
O.Pick(9264)
check("N/A gives back the amounts the bosses had", same(amounts(), before))

-- a saved list keeps following them; Undo does too
ns.Custom.Save("Raid night")
O.Clear()
is("no bosses", f.raid.note:GetText(), "Pick bosses to use these")
choose(f.raid.hours, "2 hours")
O.Undo()
is("Undo: for the raid as it's set now", amounts()[MONGOOSE], 2)
O.Clear()
ns.Custom.Load(select(2, ns.Custom.Find("Raid night")))
is("a saved boss list as well", amounts()[MONGOOSE], 2)
choose(f.raid.hours, "N/A")
is("and back", amounts()[MONGOOSE], 8)

-- every boss of every spec: longer raids and wipes never bring the amounts down, and never above one set a pull
for token, specs in pairs(ns.Bosses.specs) do
    for spec in pairs(specs) do
        raid(nil, nil)
        local plan, base = ns.BossesPlan(ns.Bosses, spec, "all", token)
        if plan then
            for _, alts in ipairs(plan.bring) do
                for _, a in ipairs(alts) do
                    local id, last = a.id, 0
                    for _, hours in ipairs({ 1, 2, 3, 5, 8 }) do
                        raid(hours, 4)
                        local n = R.For(id, base)
                        if n < last or n < 1 or n ~= math.floor(n) or n > math.ceil(a.qty * (base.bosses + 4) / base.bosses) then
                            check(spec .. " " .. id .. " at " .. hours .. " hours", false, n .. " after " .. last .. " of " .. a.qty)
                        end
                        last = n
                    end
                    raid(nil, nil)
                    if R.For(id, base) < a.qty then check(spec .. " " .. id .. " on N/A", false, R.For(id, base)) end
                end
            end
            check(token .. " " .. spec, true)
        end
    end
end

-- the list doesn't come back with the window
f.raid.hours:Click()
f.raid.hours.cover._scripts.OnClick(f.raid.hours.cover)
check("a click elsewhere closes the list", not f.raid.hours.cover:IsShown())

for _, line in ipairs(stub.printed) do
    check("no error printed", not line:find("hit an error"), line)
end

print("test_raid.lua: " .. passed .. " checks passed")
return passed
