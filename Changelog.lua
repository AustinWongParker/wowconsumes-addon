-- WoW Consumes: the short "What's new" list at the bottom of Options, newest first, one line per change. CHANGELOG.md
-- has the long version. Add a release here with each version (tests/test_changelog.lua checks they match).

local _, ns = ...
local L = {}
ns.Changelog = L

L.releases = {
    { "1.18.0", "2026-12-31", {
        "What Am I Missing? has a new look to match Options, with a rounded row for each thing to get",
        "What Am I Missing?: a long list scrolls instead of running off the screen",
    } },
    { "1.17.0", "2026-12-31", {
        "Right-click an icon to choose how many minutes before a buff runs out its icon comes up",
    } },
    { "1.16.11", "2026-12-31", {
        "Fixed the reminder's error when the game hides your buffs from addons",
    } },
    { "1.16.10", "2026-12-30", {
        "Auctionator's hammer on the Auctionator button",
    } },
    { "1.16.9", "2026-12-30", {
        "The search box in Options is a little bigger again",
        "No more Test button in Options",
    } },
    { "1.16.8", "2026-12-30", {
        "A smaller search box in the middle of the top of Options",
    } },
    { "1.16.7", "2026-12-30", {
        "Options lined up better, with a smaller search box in the middle of the top",
    } },
    { "1.16.6", "2026-12-30", {
        "A plain thin line under the section titles in Options",
    } },
    { "1.16.5", "2026-12-30", {
        "Section titles in Options have a fancy underline instead of a band, and more room under them",
    } },
    { "1.16.4", "2026-12-30", {
        "Section headings in Options no longer go all the way across",
    } },
    { "1.16.3", "2026-12-30", {
        "Section headings in Options are larger, on a tan band",
    } },
    { "1.16.2", "2026-12-30", {
        "An X on every Clear button, and a copper coin on Budget options",
    } },
    { "1.16.1", "2026-12-30", {
        "The cog above the consume icons is the same size as the lock",
    } },
    { "1.16.0", "2026-12-30", {
        "A bigger lock above the consume icons, and a cog beside it that opens Options",
        "Icons of consumes you have none of are faded",
    } },
    { "1.15.0", "2026-12-30", {
        "Spacing in the icons' right-click menu: 0 to 100 pixels between them",
        "Show type in the same menu: Flask, Elixir, Potion... above each icon",
        "Each icon says how many you have in your bags",
        "While you eat, the food icon counts down to Well Fed",
    } },
    { "1.14.0", "2026-12-30", {
        "Search narrows the lists down to what matches as you type, from every category",
        "The 5 closest names drop down under the search box; click one to go straight to it",
    } },
    { "1.13.0", "2026-12-30", {
        "Clear in the icons' right-click menu empties your cards; Undo in Options brings them back",
    } },
    { "1.12.0", "2026-12-30", {
        "Right-click a consume icon for a menu: Open Options, Move Consumes or Change bosses",
        "Change bosses: click a boss to switch to its consumes; in a raid it opens on that raid's bosses",
    } },
    { "1.11.0", "2026-12-29", {
        "Raid length and Expected wipes, above the cards: they work out how many of each to bring",
    } },
    { "1.10.2", "2026-12-29", {
        "The latest boss lists",
    } },
    { "1.10.1", "2026-12-26", {
        "The latest boss lists",
    } },
    { "1.10.0", "2026-12-23", {
        "A minimap button: click for Options, right-click for What Am I Missing?",
        "Drag the minimap button round the edge; /wc minimap hides it",
    } },
    { "1.9.0", "2026-12-23", {
        "What's new: the version at the bottom of Options opens this list",
    } },
    { "1.8.0", "2026-12-23", {
        "What Am I Missing?: a faint glow on what you still need to get",
        "What Am I Missing?: Row glow at the top right turns the glow off",
    } },
    { "1.7.0", "2026-12-23", {
        "Budget options at the top right of each category: a cheaper choice under each consume, with an arrow",
    } },
    { "1.6.1", "2026-12-23", {
        "What Am I Missing? in Options is purple, apart from the tan Highlight in bags",
        "The x on What Am I Missing? shows again",
    } },
    { "1.6.0", "2026-12-23", {
        "What Am I Missing? replaces the Consumes list",
        "What Am I Missing?: Get 3 more (2/5) on each row",
        "What Am I Missing?: the parts to hand in under each Blasted Lands buff",
        "What Am I Missing?: a Highlight in bags button",
    } },
    { "1.5.0", "2026-12-23", {
        "Pick an icon for each custom list",
        "Auctionator lists: Blasted Lands buffs as the parts to hand in",
        "The orange glow pulses half as fast",
    } },
    { "1.4.2", "2026-12-23", {
        "Consume icons: one goes away when something else takes its spot",
    } },
    { "1.4.1", "2026-12-23", {
        "Consume icons show in the open world to begin with",
    } },
    { "1.4.0", "2026-12-23", {
        "Search at the top of Options",
        "What Am I Missing?, with Export to Auctionator",
        "Consume icons: the global cooldown's swipe, and Eating... while you eat",
        "Consume icons: ask first before replacing a buff you have",
        "Consume icons: other items that do the same job, above the icon",
    } },
    { "1.3.10", "2026-12-23", {
        "The latest boss lists",
    } },
    { "1.3.9", "2026-12-22", {
        "Consumes list: what you're short of glows orange, with how many more to get",
        "Consumes list: Ready in blue, and All set at the top",
    } },
    { "1.3.8", "2026-12-22", {
        "Highlight in bags says in chat what you're short of",
        "Auctionator: copy your cards as a shopping list",
        "Undo has an arrow, and some buttons moved",
        "The latest boss lists",
    } },
    { "1.3.7", "2026-12-21", {
        "The version number at the bottom of Options",
        "The latest boss lists",
    } },
    { "1.3.6", "2026-12-21", {
        "Pick any class and spec in the boss list",
    } },
    { "1.3.5", "2026-12-21", {
        "Switched-off buttons are easy to read",
        "Colorblind-safe ticks, crosses and outlines",
    } },
    { "1.3.4", "2026-12-21", {
        "Every + adds an empty card",
        "Drag consumes onto the cards",
        "Tabs count what you picked, like 2/7",
    } },
    { "1.3.3", "2026-12-21", {
        "Clear bosses deselects every boss",
    } },
    { "1.3.2", "2026-12-21", {
        "Amounts add up across the bosses you pick",
        "Minimize Options to a small bar",
    } },
    { "1.3.1", "2026-12-21", {
        "Cards along the bottom of Options",
        "Drag the tabs into any order",
        "The reminder is called Icons: /wc icons",
    } },
    { "1.3.0", "2026-12-21", {
        "Pick several bosses at once",
        "My Consumes - Custom: your own named lists",
        "Test shows the icons as if everything were missing",
    } },
    { "1.2.1", "2026-12-21", {
        "Boss tooltips say when the list was last updated",
    } },
    { "1.2.0", "2026-12-21", {
        "A rounded look, boss portraits and spec icons",
        "The reminder in raids, dungeons and the open world",
        "Cards stay where they are",
    } },
    { "1.1.0", "2026-12-21", {
        "Bosses: the top logs' consumes for your class and spec",
        "Export and Import lists",
        "Bigger cards, and resizable windows",
    } },
    { "1.0.0", "2026-12-20", {
        "First release: import a list, highlight it in your bags, pick consumes, and the consume reminder",
    } },
}

-- The releases to show: the list above, and first, if this version is newer than any of it, a line for it. Only the
-- boss-list bot releases without adding itself here, so that line says what it brings.
function L.Releases(current)
    local out = {}
    local newest = L.releases[1] and L.releases[1][1]
    if current and current ~= "" and current ~= newest then
        out[1] = { current, nil, { "The latest boss lists" } }
    end
    for _, r in ipairs(L.releases) do out[#out + 1] = r end
    return out
end
