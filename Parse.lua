-- WoW Consumes: reads the string copied from wowconsumes.com.
--
--   !WC1;<boss>;<class>;<spec>;<top>;<bring>;<optional>;<check>!
--
-- <bring> and <optional> are groups joined by ",", a group's alternatives joined by "/" (best first), each one
-- "itemID" or "itemID*qty". <check> is 4 hex digits: the sum of the bytes of everything between "!WC1;" and the
-- ";" before it, mod 65536.
--
-- Pure Lua 5.1 with no WoW calls, so tests/test_parse.lua can run it outside the game.

local _, ns = ...
ns = ns or {}

local Parse = {}
ns.Parse = Parse

Parse.VERSION = "WC1"
Parse.TOPS = { [10] = true, [50] = true, [100] = true }

local AGAIN = "Copy it again from wowconsumes.com and paste the whole thing."

local function trim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Splits s on a one-character separator, keeping empty pieces.
local function split(s, sep)
    local out, start = {}, 1
    while true do
        local at = s:find(sep, start, true)
        if not at then
            out[#out + 1] = s:sub(start)
            return out
        end
        out[#out + 1] = s:sub(start, at - 1)
        start = at + 1
    end
end
Parse.split = split

function Parse.checksum(body)
    local sum = 0
    for i = 1, #body do
        sum = (sum + body:byte(i)) % 65536
    end
    return string.format("%04x", sum)
end

-- "13452,9206/12820*2" -> { { {id=13452, qty=1} }, { {id=9206, qty=1}, {id=12820, qty=2} } }
local function groups(field, label)
    local out = {}
    if field == "" then
        return out
    end
    for g, group in ipairs(split(field, ",")) do
        if group == "" then
            return nil, "The " .. label .. " list has an empty entry (item " .. g .. "). " .. AGAIN
        end
        local alts = {}
        for _, alt in ipairs(split(group, "/")) do
            local id, qty = alt:match("^(%d+)%*(%d+)$")
            if not id then
                id = alt:match("^(%d+)$")
                qty = "1"
            end
            id, qty = tonumber(id), tonumber(qty)
            if not id or id < 1 or qty < 1 then
                return nil, 'The ' .. label .. ' list has "' .. alt .. '", which isn\'t an item. ' .. AGAIN
            end
            alts[#alts + 1] = { id = id, qty = qty }
        end
        out[#out + 1] = alts
    end
    return out
end

-- Returns the plan as a table, or nil and a message for the player saying what's wrong.
function Parse.parse(text)
    if type(text) ~= "string" or trim(text) == "" then
        return nil, "Nothing was pasted. On wowconsumes.com, pick a boss, class and spec, click Export for WoW Consumes, then paste here."
    end
    text = trim(text)
    if text:find("|", 1, true) then
        return nil, "That isn't a WoW Consumes string: it has a \"|\" in it (an item link or chat text?). " .. AGAIN
    end
    local version = text:match("^!(WC%d+);")
    if not version then
        return nil, "That isn't a WoW Consumes string. It should start with !WC1; and end with !. " .. AGAIN
    end
    if version ~= Parse.VERSION then
        return nil, "This string is format " .. version .. ", but this copy of WoW Consumes reads " .. Parse.VERSION
            .. ". Update the WoW Consumes addon, then import it again."
    end
    if text:sub(-1) ~= "!" or #text < #"!WC1;!" + 1 then
        return nil, "The string is cut off: it should end with !. " .. AGAIN
    end
    local inner = text:sub(#Parse.VERSION + 3, -2) -- between "!WC1;" and the final "!"
    local body, check = inner:match("^(.*);([^;]*)$")
    if not body then
        return nil, "The string is cut off or changed. " .. AGAIN
    end
    local fields = split(body, ";")
    if #fields ~= 6 then
        return nil, "The string has " .. #fields .. " parts instead of 6, so it was cut off or changed. " .. AGAIN
    end
    if not check:match("^%x%x%x%x$") then
        return nil, "The check code at the end (\"" .. check .. "\") isn't 4 letters/digits, so the string was cut off or changed. " .. AGAIN
    end
    if check:lower() ~= Parse.checksum(body) then
        return nil, "The check code doesn't match, so the string was cut off or changed after copying. " .. AGAIN
    end
    local boss, class, spec, top = fields[1], fields[2], fields[3], tonumber(fields[4])
    if boss == "" or class == "" or spec == "" then
        return nil, "The string is missing the boss, class or spec name. " .. AGAIN
    end
    if not (fields[4]:match("^%d+$") and Parse.TOPS[top]) then
        return nil, "The string says Top \"" .. fields[4] .. "\", but it should be 10, 50 or 100. " .. AGAIN
    end
    local bring, err = groups(fields[5], "bring")
    if not bring then
        return nil, err
    end
    local optional
    optional, err = groups(fields[6], "optional")
    if not optional then
        return nil, err
    end
    return {
        boss = boss, class = class, spec = spec, top = top,
        bring = bring, optional = optional,
        raw = text,
    }
end

-- Every item the plan accepts, as { [itemID] = "bring" or "optional" } (bring wins if it's in both).
function Parse.wanted(plan)
    local out = {}
    for _, part in ipairs({ "optional", "bring" }) do
        for _, alts in ipairs(plan[part] or {}) do
            for _, a in ipairs(alts) do
                out[a.id] = part
            end
        end
    end
    return out
end

-- How one group stands, given count(itemID) = how many are in the bags.
-- Returns ready (true if any alternative has enough), and for each alternative { id, qty, have, ready }.
function Parse.status(alts, count)
    local ready, rows = false, {}
    for i, a in ipairs(alts) do
        local have = count(a.id) or 0
        rows[i] = { id = a.id, qty = a.qty, have = have, ready = have >= a.qty }
        ready = ready or rows[i].ready
    end
    return ready, rows
end

-- The reverse of parse, for tests: builds a string from a plan table.
function Parse.build(plan)
    local function field(list)
        local gs = {}
        for _, alts in ipairs(list or {}) do
            local as = {}
            for _, a in ipairs(alts) do
                as[#as + 1] = (a.qty and a.qty > 1) and (a.id .. "*" .. a.qty) or tostring(a.id)
            end
            gs[#gs + 1] = table.concat(as, "/")
        end
        return table.concat(gs, ",")
    end
    local body = table.concat({ plan.boss, plan.class, plan.spec, tostring(plan.top),
        field(plan.bring), field(plan.optional) }, ";")
    return "!" .. Parse.VERSION .. ";" .. body .. ";" .. Parse.checksum(body) .. "!"
end

return Parse
