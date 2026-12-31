-- WoW Consumes: the rules behind the options' picker, the same as the site's "Which Consumes Stack?" page.
-- Which picks conflict, and which reminder icons a list of picks makes. No frames here, so it's easy to test.

local _, ns = ...
local D = ns.Data
local S = {}
ns.Stack = S

-- The list a Warrior starts with: a Fury Warrior's raid consumes. Other classes start empty.
S.WARRIOR = { 274274, 13452, 12820, 8410, 12451, 12460, 21151, 247755, 5206, 12217,
    250070, 20452, 250071, 13934, 13932, 250072, 250069, 18262, 12404 }

-- Short labels under the reminder's icons; others are made from the item's name.
local SHORT = { [8410] = "ROIDS", [12820] = "Firewater", [246948] = "Firewater", [21151] = "Rumsey",
    [247755] = "Force", [5206] = "Root", [12217] = "Chili", [13452] = "Mongoose", [18284] = "Kreeg's",
    [19301] = "Manna", [9421] = "Healthstone", [20520] = "Dark Rune", [12662] = "Demonic Rune" }

function S.Item(id)
    local i = D.items[id] or (ns.Bosses.items and ns.Bosses.items[id])
    if not i then return nil end
    return { id = id, name = i[1], icon = i[2], groups = i[3], spell = i[4] or nil, kind = i[5] }
end

-- The picks a list from the site makes: the best choice of each group in its Bring part. The second value counts
-- items this addon has no details for, which are left out.
function S.FromPlan(plan)
    local picks, seen, unknown = {}, {}, 0
    for _, alts in ipairs(plan.bring) do
        local id
        for _, a in ipairs(alts) do
            if S.Item(a.id) then
                id = a.id
                break
            end
        end
        if not id then
            unknown = unknown + 1
        elseif not seen[id] then
            seen[id] = true
            picks[#picks + 1] = id
        end
    end
    return picks, unknown
end

function S.Label(id)
    if SHORT[id] then return SHORT[id] end
    local i = S.Item(id)
    if not i then return "?" end
    for _, g in ipairs(i.groups) do
        if g == "flask" then return "Flask" end
    end
    if i.kind == "fed" then return "Food" end
    local n = i.name
    for _, p in ipairs({ "Elixir of the ", "Elixir of ", "Potion of ", "Greater ", "Major ", "Lesser ", "Minor ",
        "Superior " }) do
        if n:sub(1, #p) == p then n = n:sub(#p + 1) end
    end
    n = n:gsub(" Elixir$", ""):gsub(" Potion$", "")
    if #n > 12 then n = n:match("^(%S+)") end
    return n
end

-- What kind of consume it is, in a word, for the name above its icon: Flask, Elixir, Potion...
local TYPES = { { "^Juju", "Juju" }, { "Elixir", "Elixir" }, { "Potion", "Potion" }, { "Rune$", "Rune" },
    { "Healthstone", "Healthstone" }, { "Tea", "Tea" }, { "^Mana %a+$", "Mana gem" }, { "^Oil", "Oil" }, { "^Scroll", "Scroll" },
    { "^Grilled", "Food" }, { "Smoked", "Food" } }
local SECTIONS = { ["Elixirs & Jujus"] = "Elixir", ["Other food"] = "Food", ["Potions"] = "Potion",
    ["Explosives"] = "Explosive" }
function S.Type(id)
    local i = S.Item(id)
    if not i then return "Other" end
    if i.kind == "weapon" then return i.name:find("Oil") and "Oil" or "Stone" end
    if i.kind == "fed" then return "Food" end
    for _, g in ipairs(i.groups or {}) do
        if g == "flask" then return "Flask" end
        if g == "alcohol" then return "Alcohol" end
        if g == "blasted" then return "Blasted" end
    end
    for _, t in ipairs(TYPES) do
        if i.name:find(t[1]) then return t[2] end
    end
    for _, section in ipairs(D.sections) do
        for _, row in ipairs(section.rows) do
            for _, other in ipairs(row[3]) do
                if other == id then return SECTIONS[section.title] or "Other" end
            end
        end
    end
    return "Other"
end

-- For each pick, why it conflicts (the site's wording), or false if it stacks.
function S.Clashes(picks)
    local why, held = {}, {}
    for n, id in ipairs(picks) do
        why[n] = false
        local i = S.Item(id)
        for _, g in ipairs(i and i.groups or {}) do
            held[g] = held[g] or {}
            table.insert(held[g], n)
        end
    end
    for g, at in pairs(held) do
        local rule = D.groups[g]
        if rule and #at > rule[1] then
            local names = {}
            for _, n in ipairs(at) do names[#names + 1] = S.Item(picks[n]).name end
            local last = table.remove(names)
            local reason = rule[2]
            if #names > 1 then reason = reason:gsub("^both", "all") end
            local text = table.concat(names, ", ") .. " and " .. last .. ": " .. reason .. "."
            for _, n in ipairs(at) do
                why[n] = why[n] or text
            end
        end
    end
    return why
end

-- The reminder's icons for a list of picks, in pick order. Picks that don't stack with each other (two foods,
-- Force and Root) become one icon: any of their buffs counts, and a click uses the first one in the bags.
-- Weapon coatings: one pick covers both hands, two picks are main hand then off hand.
function S.Reminders(picks)
    local out, joined, weapons = {}, {}, {}
    local function find(n)
        while joined[n] and joined[n] ~= n do n = joined[n] end
        return n
    end
    local held = {}
    for n, id in ipairs(picks) do
        joined[n] = n
        local i = S.Item(id)
        if i and i.kind ~= "weapon" then
            for _, g in ipairs(i.groups) do
                held[g] = held[g] or {}
                table.insert(held[g], n)
            end
        end
    end
    for g, at in pairs(held) do
        local rule = D.groups[g]
        if rule and #at > rule[1] then
            for k = 2, #at do
                local a, b = find(at[1]), find(at[k])
                if a ~= b then joined[math.max(a, b)] = math.min(a, b) end
            end
        end
    end
    local entryOf = {}
    for n, id in ipairs(picks) do
        local i = S.Item(id)
        if i and i.kind == "weapon" then
            weapons[#weapons + 1] = i
        elseif i then
            local root = find(n)
            local e = entryOf[root]
            if not e then
                e = { kind = i.kind, icon = i.icon, items = {}, spells = {}, names = {}, labels = {} }
                entryOf[root] = e
                out[#out + 1] = e
            end
            table.insert(e.items, id)
            if i.spell then table.insert(e.spells, i.spell) end
            table.insert(e.names, i.kind == "fed" and "Well Fed" or i.name)
            table.insert(e.labels, S.Label(id))
            for _, g in ipairs(i.groups) do
                -- Blasted Lands buffs: you can only carry one, so only remind while there's one in the bags
                if g == "blasted" then e.needItem = true end
            end
        end
    end
    for _, e in ipairs(out) do
        local a, b = e.labels[1], e.labels[2]
        if b and a ~= b and #e.labels == 2 and #a + #b < 12 then
            e.label = a .. "/" .. b
        else
            e.label = a
        end
        e.labels = nil
    end
    local function stone(i, slot)
        local what = i.name:find("Oil") and "Oil" or "Stone"
        out[#out + 1] = { kind = "weapon", slot = slot, icon = i.icon, items = { i.id }, spells = {}, names = {},
            label = (slot == 16 and "MH " or "OH ") .. what }
    end
    if weapons[1] then
        stone(weapons[1], 16)
        stone(weapons[2] or weapons[1], 17)
    end
    return out
end

-- Blasted Lands buffs aren't sold: you hand in monster parts for one at a time. item -> what one hand-in takes, from
-- the site's guides (content/consumables.json): { {id, name, qty}, ... }
S.TURNINS = {
    [8410] = { { 8391, "Snickerfang Jowl", 3 }, { 8392, "Blasted Boar Lung", 2 }, { 8393, "Scorpok Pincer", 1 } },
    [8411] = { { 8392, "Blasted Boar Lung", 3 }, { 8393, "Scorpok Pincer", 2 }, { 8394, "Basilisk Brain", 1 } },
    [8412] = { { 8393, "Scorpok Pincer", 3 }, { 8396, "Vulture Gizzard", 2 }, { 8392, "Blasted Boar Lung", 1 } },
    [8423] = { { 8394, "Basilisk Brain", 10 }, { 8396, "Vulture Gizzard", 2 } },
    [8424] = { { 8396, "Vulture Gizzard", 10 }, { 8391, "Snickerfang Jowl", 2 } },
}

-- What to buy for a list of { {id =, qty =}, ... }: the same, except a Blasted Lands buff becomes its parts, times
-- how many, less the parts already in the bags. Parts two buffs share are added up into one line.
-- count(id): how many the bags hold. Returns { {id =, qty =, name =}, ... }, in the list's order.
function S.Shopping(entries, count)
    local out, parts = {}, {}
    for _, e in ipairs(entries) do
        local turnin = S.TURNINS[e.id]
        if turnin then
            for _, p in ipairs(turnin) do
                local line = parts[p[1]]
                if not line then
                    line = { id = p[1], qty = 0, name = p[2] }
                    parts[p[1]] = line
                    out[#out + 1] = line
                end
                line.qty = line.qty + p[3] * (e.qty or 1)
            end
        else
            out[#out + 1] = { id = e.id, qty = e.qty or 1 }
        end
    end
    local kept = {}
    for _, line in ipairs(out) do
        if parts[line.id] == line then
            line.qty = line.qty - ((count and count(line.id)) or 0)
        end
        if line.qty > 0 then kept[#kept + 1] = line end
    end
    return kept
end

-- The picks to start with when this character has none saved
function S.Default()
    local _, class = UnitClass("player")
    local picks = {}
    if class == "WARRIOR" then
        for _, id in ipairs(S.WARRIOR) do
            if D.items[id] then picks[#picks + 1] = id end
        end
    end
    return picks
end
