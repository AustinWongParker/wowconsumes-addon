-- WoW Consumes: how many of each consume a raid takes, from how long it lasts and how many wipes there'll be (the two
-- dropdowns above the cards in Options). With both on N/A, a boss list is one set for every boss, as the site gives
-- it. No frames here, so it's easy to test.

local _, ns = ...
local S = ns.Stack
local R = {}
ns.Raid = R

-- How many minutes a consume lasts, from the site's own item texts (content/consumables.json). Most of a kind last
-- the same; these don't. false: used up in one pull.
local LASTS = {
    [13506] = false, -- Flask of Petrification: 1 minute
    [19301] = false, -- Alterac Manna Biscuit: no buff
    [12451] = 30, [12820] = 30, [246948] = 30, -- Juju Power, Winterfall and Distilled Firewater
    [12460] = 10, [12455] = 10, [5206] = 10, [12217] = 10, -- Juju Might, Juju Ember, Bogling Root, Dragonbreath Chili
    [21151] = 15, [18284] = 15, -- Rumsey Rum, Kreeg's
    [13928] = 15, [13929] = 15, -- Grilled Squid, Hot Smoked Bass: food, though Bosses.lua has them as "carry"
}
local KINDS = { buff = 60, fed = 15, weapon = 30 }

-- Returns how many minutes it lasts (nil: it's used in one pull, like a potion) and whether it stays on when you die:
-- flasks do, and so does what's on a weapon.
function R.Lasts(id)
    local i = S.Item(id)
    if not i or LASTS[id] == false then return nil end
    if i.groups[1] == "flask" then return 120, true end
    return LASTS[id] or KINDS[i.kind], i.kind == "weapon"
end

-- What a boss list says before the raid's length and wipes: how many bosses, and for each item how many they take
-- between them and the most one of them takes. plan: the bosses' list. each: every boss's own list.
function R.Base(plan, each)
    local base, most = { bosses = #each }, {}
    for _, one in ipairs(each) do
        for _, part in ipairs({ "bring", "optional" }) do
            for _, alts in ipairs(one[part]) do
                for _, a in ipairs(alts) do most[a.id] = math.max(most[a.id] or 0, a.qty) end
            end
        end
    end
    for _, part in ipairs({ "bring", "optional" }) do
        base[part] = {}
        for _, alts in ipairs(plan[part]) do
            for _, a in ipairs(alts) do
                local was = base[part][a.id]
                base[part][a.id] = { math.max(was and was[1] or 0, a.qty), most[a.id] or 1 }
            end
        end
    end
    return base
end

-- How many of an item to bring. total: what the bosses take between them, each: what one pull takes, bosses: how many.
-- * A wipe is one more pull.
-- * Something that lasts is used again when it runs out, and after each wipe unless it stays on through death.
-- * It's never more than one set for every pull.
function R.Amount(id, total, each, bosses)
    local hours, wipes = ns.db.raidHours, ns.db.raidWipes or 0
    local minutes, stays = R.Lasts(id)
    local pulls = math.ceil(total * (bosses + wipes) / bosses)
    if not minutes then return pulls end
    if not hours then return stays and total or pulls end
    return math.min(pulls, (math.ceil(hours * 60 / minutes) + (stays and 0 or wipes)) * each)
end

function R.On()
    return ns.db.raidHours ~= nil or ns.db.raidWipes ~= nil
end

-- One item's amount on a list with this base. One the player added to the bosses' cards isn't in it: that's one, or
-- with the raid's length set, one for each time it runs out.
function R.For(id, base, part)
    local b = base[part or "bring"][id]
    if b then return R.Amount(id, b[1], b[2], base.bosses) end
    if ns.db.raidHours and R.Lasts(id) then return R.Amount(id, base.bosses, 1, base.bosses) end
    return R.Amount(id, 1, 1, 1)
end

-- The same list with its amounts worked out for the raid. No base: it isn't a boss list, so it stays as it is.
function R.Count(plan, base)
    if not (plan and base) then return plan end
    local out = { boss = plan.boss, class = plan.class, spec = plan.spec, top = plan.top }
    for _, part in ipairs({ "bring", "optional" }) do
        out[part] = {}
        for g, alts in ipairs(plan[part]) do
            out[part][g] = {}
            for k, a in ipairs(alts) do out[part][g][k] = { id = a.id, qty = R.For(a.id, base, part) } end
        end
    end
    return ns.Parse.parse(ns.Parse.build(out))
end

local function Many(n, one, more)
    return n .. " " .. (n == 1 and one or more or one .. "s")
end

-- "8 bosses, 3 hours, 3 wipes": what the amounts are for, or nil if the cards aren't a boss list
function R.Summary()
    local base = ns.db.base
    if not base then return nil end
    local out = { Many(base.bosses, "boss", "bosses") }
    if ns.db.raidHours then out[#out + 1] = Many(ns.db.raidHours, "hour") end
    if ns.db.raidWipes then out[#out + 1] = Many(ns.db.raidWipes, "wipe") end
    return table.concat(out, ", ")
end

-- For a card's tooltip, with either one set: how the amount comes about
function R.Why(id)
    if not (ns.db.base and R.On()) then return nil end
    local minutes, stays = R.Lasts(id)
    if not minutes then return "Used every pull, wipes too" end
    local long = minutes >= 60 and Many(minutes / 60, "hour") or minutes .. " minutes"
    return "Lasts " .. long .. (stays and ", and stays on after a wipe" or ", and is lost in a wipe")
end

-- The dropdowns: nil for N/A
function R.Set(hours, wipes)
    ns.db.raidHours, ns.db.raidWipes = hours, wipes
    R.Recount()
    ns.Options.Changed()
end

-- Bosses picked before 1.11.0, which didn't keep what they take: work that out from their lists.
function R.Upgrade()
    local db = ns.db
    local on = db.boss
    if db.base or not (on and on.set and ns.plan) then return end
    local entries, named = {}, {}
    for _, name in ipairs(on.set) do named[name] = true end
    for _, entry in ipairs(ns.Bosses) do
        if named[entry[2]] then entries[#entries + 1] = entry end
    end
    if #entries > 0 then
        db.base = select(2, ns.BossesPlan(entries, on[2], on[1], on.class or (ns.C.Class())))
    end
end

-- Works out the list on the cards again, for the raid as it's set now.
function R.Recount()
    if ns.db.base and ns.plan then ns.SetPlan(R.Count(ns.plan, ns.db.base)) end
end
