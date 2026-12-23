-- 1.9.0's What's new in tests/wow_stub.lua's pretend client: the version at the bottom of Options and the list of
-- releases it opens, and that Changelog.lua keeps up with CHANGELOG.md.
--     lua tests/test_changelog.lua        (from the addon folder, Lua 5.1)

local dir = WC_DIR or (arg and arg[0] and arg[0]:match("^(.-)[^/\\]*$") .. "../") or "./"
local stub = assert(loadfile(dir .. "tests/wow_stub.lua"))()

local passed = 0
local function check(name, cond, detail)
    if not cond then
        error("FAILED: " .. name .. (detail and (": " .. tostring(detail)) or ""), 2)
    end
    passed = passed + 1
end

local ns = stub.load(dir, WC_TOC or "WowConsumes.toc")
stub.fire("ADDON_LOADED", "WowConsumes")
stub.fire("PLAYER_LOGIN")
local L, O = ns.Changelog, ns.Options

-- ------------------------------------------------------------------ the list keeps up with CHANGELOG.md
local function read(path)
    local f = assert(io.open(dir .. path, "r"))
    local text = f:read("*a")
    f:close()
    return text
end
local long, sections = read("CHANGELOG.md"), {}
for line in (long .. "\n"):gmatch("(.-)\n") do
    local version = line:match("^## ([%d%.]+)%s*$")
    if version then
        sections[#sections + 1] = { version, "" }
    elseif sections[#sections] then
        sections[#sections][2] = sections[#sections][2] .. line .. "\n"
    end
end
check("CHANGELOG.md read", #sections > 20, #sections)
local toc = read("WowConsumes.toc"):match("## Version: ([%d%.]+)")
local function newer(a, b) -- is version a after b?
    local x, y = {}, {}
    for n in a:gmatch("%d+") do x[#x + 1] = tonumber(n) end
    for n in b:gmatch("%d+") do y[#y + 1] = tonumber(n) end
    for k = 1, math.max(#x, #y) do
        if (x[k] or 0) ~= (y[k] or 0) then return (x[k] or 0) > (y[k] or 0) end
    end
    return false
end
local short = {}
for k, r in ipairs(L.releases) do
    short[r[1]] = k
    check("a version, a date and a line or more: " .. r[1], r[1]:match("^%d+%.%d+%.%d+$") and r[2]:match("^%d+%-%d+%-%d+$")
        and #r[3] >= 1)
    for _, note in ipairs(r[3]) do
        check("short lines: " .. note, #note <= 110 and not note:find("**", 1, true), #note)
    end
    if k > 1 then check("newest first: " .. r[1], newer(L.releases[k - 1][1], r[1])) end
end
local newest = L.releases[1][1]
check("the newest is this version or older", toc == newest or newer(toc, newest), toc .. " " .. newest)
local at = 0
for _, s in ipairs(sections) do
    if short[s[1]] then
        check("in the same order as CHANGELOG.md: " .. s[1], short[s[1]] > at)
        at = short[s[1]]
    else
        -- only the boss-list bot releases without a line here, and only after the newest
        check("CHANGELOG.md's " .. s[1] .. " is in Changelog.lua", newer(s[1], newest)
            and s[2]:lower():find("boss lists", 1, true), s[1])
    end
end
check("every release in CHANGELOG.md", at == #L.releases)

-- ------------------------------------------------------------------ the bot's releases
local list = L.Releases(newest)
check("this version: just the list", #list == #L.releases and list[1][1] == newest)
list = L.Releases("9.8.7")
check("a newer one from the bot comes first, as the latest boss lists", list[1][1] == "9.8.7" and list[1][2] == nil
    and list[1][3][1] == "The latest boss lists" and #list == #L.releases + 1)

-- ------------------------------------------------------------------ at the bottom of Options
O.Show()
local f = O.frame
check("the version and What's new, at the bottom", f.version:GetText():find("^v9%.8%.7") and
    f.version:GetText():find("What's new", 1, true) and f.news._point[1] == "BOTTOM")
check("quiet: faded", f.news:GetAlpha() < 1)
check("a dot until it's been looked at", f.news.dot:IsShown())
f.news._scripts.OnEnter(f.news)
check("brighter under the mouse", f.news:GetAlpha() == 1)
f.news._scripts.OnLeave(f.news)
f.news:Click()
local n = WowConsumesNews
check("opens the list", n and n:IsShown() and n.title:GetText() == "What's new")
check("the dot goes, and stays gone", not f.news.dot:IsShown() and WowConsumesCharDB.seenVersion == "9.8.7")
local texts = {}
for _, fs in ipairs(n.lines) do texts[#texts + 1] = fs:GetText() end
check("newest first: this version's line", texts[1]:find("^v9%.8%.7") and texts[2]:find("The latest boss lists", 1, true),
    texts[1])
check("then each release with its date", texts[3]:find("^v" .. newest:gsub("%.", "%%.")) and texts[3]:find("23 Dec 2026", 1, true),
    texts[3])
local last = texts[#texts - 1]
check("down to the first", last:find("^v1%.0%.0") and last:find("20 Dec 2026", 1, true), last)
check("a line for each change", texts[#texts]:find("First release", 1, true))
f.news:Click()
check("a second click closes it", not n:IsShown())

for _, line in ipairs(stub.printed) do
    check("no error printed", not line:find("hit an error"), line)
end

print("test_changelog.lua: " .. passed .. " checks passed")
return passed
