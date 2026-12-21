-- Tests for Parse.lua, outside the game. Run from the addon folder with a Lua 5.1 interpreter:
--     lua tests/test_parse.lua
-- (tests/test_addon.py in the website repo runs it too, through Python's lupa.)

local dir = WC_DIR or (arg and arg[0] and arg[0]:match("^(.-)[^/\\]*$") .. "../") or "./"
local ns = {}
assert(loadfile(dir .. "Parse.lua"))("WowConsumes", ns)
local P = ns.Parse

local passed = 0
local function check(name, cond, detail)
    if not cond then
        error("FAILED: " .. name .. (detail and (": " .. tostring(detail)) or ""), 2)
    end
    passed = passed + 1
end

local function body_of(s) return s:match("^!WC1;(.*);%x%x%x%x!$") end

-- The checksum: byte sum mod 65536, four lowercase hex digits.
check("checksum empty", P.checksum("") == "0000")
check("checksum A", P.checksum("A") == "0041")
check("checksum wraps", P.checksum(string.rep("\255", 300)) == string.format("%04x", (255 * 300) % 65536))

-- A full example.
local body = "Chillhowl;Warrior;Fury;10;13452,9206/12820*2,20004;13461"
local good = "!WC1;" .. body .. ";" .. P.checksum(body) .. "!"
local plan, err = P.parse(good)
check("parses", plan, err)
check("boss", plan.boss == "Chillhowl")
check("class/spec", plan.class == "Warrior" and plan.spec == "Fury")
check("top", plan.top == 10)
check("bring groups", #plan.bring == 3)
check("alternatives", #plan.bring[2] == 2 and plan.bring[2][1].id == 9206 and plan.bring[2][2].id == 12820)
check("qty", plan.bring[2][2].qty == 2 and plan.bring[1][1].qty == 1)
check("optional", #plan.optional == 1 and plan.optional[1][1].id == 13461)
check("round trip", P.build(plan) == good, P.build(plan))

-- Whitespace around the paste is fine; uppercase check digits too.
check("whitespace", P.parse("  \n\t" .. good .. " \r\n"))
check("uppercase check", P.parse(good:gsub("(%x%x%x%x)!$", function(h) return h:upper() .. "!" end)))

-- Empty lists.
local b2 = "Ragnaros;Mage;Fire;100;;"
local p2 = P.parse("!WC1;" .. b2 .. ";" .. P.checksum(b2) .. "!")
check("empty lists", p2 and #p2.bring == 0 and #p2.optional == 0 and p2.top == 100)

-- Names with spaces and apostrophes.
local b3 = "Onyxia's Lair Boss;Death Knight;Blood;50;13452*3;"
local p3 = P.parse("!WC1;" .. b3 .. ";" .. P.checksum(b3) .. "!")
check("spaces in names", p3 and p3.boss == "Onyxia's Lair Boss" and p3.class == "Death Knight" and p3.bring[1][1].qty == 3)

-- Things that must be refused, each with a message.
local function refused(name, text, needle)
    local p, e = P.parse(text)
    check(name .. " refused", p == nil)
    check(name .. " says why", type(e) == "string" and #e > 10, e)
    if needle then
        check(name .. " message", e:find(needle, 1, true), e)
    end
end
local function with(b) return "!WC1;" .. b .. ";" .. P.checksum(b) .. "!" end
refused("nothing", "   ", "Nothing was pasted")
refused("nil", nil, "Nothing was pasted")
refused("random text", "hello there", "isn't a WoW Consumes string")
refused("newer version", "!WC2;a;b;c;10;;;0000!", "Update the WoW Consumes addon")
refused("pipe", good:gsub("Fury", "Fu|ry"), "|")
refused("cut off end", good:sub(1, -2), "cut off")
refused("cut off middle", good:sub(1, 30) .. "!")
refused("bad checksum", good:gsub("%x%x%x%x!$", function(h) return (h == "0000" and "0001" or "0000") .. "!" end), "check code doesn't match")
refused("changed item", (good:gsub("13452", "13453")), "check code doesn't match")
refused("short check", "!WC1;" .. body .. ";abc!", "isn't 4")
refused("too few fields", with("Chillhowl;Warrior;Fury;10;13452"), "parts instead of 6")
refused("too many fields", with("Chillhowl;Warrior;Fury;10;13452;;x"), "parts instead of 6")
refused("bad top", with("Chillhowl;Warrior;Fury;25;13452;"), "10, 50 or 100")
refused("top not a number", with("Chillhowl;Warrior;Fury;ten;13452;"), "10, 50 or 100")
refused("empty boss", with(";Warrior;Fury;10;13452;"), "boss")
refused("bad item", with("Chillhowl;Warrior;Fury;10;13452,abc;"), '"abc"')
refused("zero qty", with("Chillhowl;Warrior;Fury;10;13452*0;"), '"13452*0"')
refused("empty group", with("Chillhowl;Warrior;Fury;10;13452,,9206;"), "empty entry")
refused("empty alternative", with("Chillhowl;Warrior;Fury;10;13452/;"), '""')
refused("bad optional", with("Chillhowl;Warrior;Fury;10;13452;x*2"), "optional")

-- wanted and status
local w = P.wanted(plan)
check("wanted bring", w[13452] == "bring" and w[12820] == "bring")
check("wanted optional", w[13461] == "optional")
local counts = { [9206] = 0, [12820] = 2 }
local ready, rows = P.status(plan.bring[2], function(id) return counts[id] end)
check("alternative counts", ready and rows[1].ready == false and rows[2].ready == true and rows[2].have == 2)
ready = P.status(plan.bring[1], function() return nil end)
check("missing", ready == false)

-- Examples from the website side (tests/test_addon.py fills WC_EXAMPLES): each must parse to what it expects.
for i, ex in ipairs(WC_EXAMPLES or {}) do
    local p, e = P.parse(ex.text)
    check("example " .. i, p, e)
    check("example " .. i .. " back", P.build(p) == ex.text:match("^%s*(.-)%s*$"), P.build(p))
    if ex.groups then
        check("example " .. i .. " groups", #p.bring == ex.groups)
    end
end

print("test_parse.lua: " .. passed .. " checks passed")
return passed
