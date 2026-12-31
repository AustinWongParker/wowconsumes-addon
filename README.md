# WoW Consumes

A World of Warcraft addon for **WoW Forever** that goes with [wowconsumes.com](https://wowconsumes.com).
The website finds the consumables the top players used on a boss. WoW Consumes brings those lists into the game:
pick a boss and it shows what to bring for your class and spec and what you already have, and makes those items glow in
your bags. Its windows look like
the site, and the wowconsumes.com at the top of each one gives you the address to open in your browser.

## Install

**With the CurseForge app:** search for **WoW Consumes**, pick WoW Forever, and click Install.

**By hand:** download the latest `WowConsumes-x.y.z.zip` from this repo's
[Releases](https://github.com/AustinWongParker/wowconsumes-addon/releases), then:

1. Close World of Warcraft.
2. Find your game folder. It's usually `C:\Program Files (x86)\World of Warcraft\`.
   (In the Battle.net app: pick WoW Forever, click the gear next to Play, then **Show in Explorer**.)
3. Open the `_forever_` folder (WoW Forever's own folder inside the game folder), then `Interface`, then `AddOns`. If `AddOns` isn't there, make a new folder with
   that name.
4. Unzip it and copy the whole `WowConsumes` folder into `AddOns`. When you're done, this file should be at
   `...\_forever_\Interface\AddOns\WowConsumes\WowConsumes.toc`. (If it ends up at
   `AddOns\WowConsumes\WowConsumes\...`, move the inner folder up one level.)
5. Start the game. On the character screen, click **AddOns** (bottom left) and make sure WoW Consumes is ticked.
   If it says **Out of date**, tick **Load out of date AddOns** at the top (see "If it says Out of date" below).

## Use

Type `/wc` to open **WoW Consumes Options**.

- **Search** at the top: type part of a consume's name (**mongoose**) or a stat (**agility**), and the lists narrow down
  to what matches as you type, from every category. The 5 closest names drop down under the box: click one to go straight
  to it. The tabs down the left that hold a match light up in gold; clicking a tab ends the search and shows all of it.
  Enter puts the names away, and Escape or the x clears the search and takes you back.
- **Bosses**: click one or more bosses (or **Select all bosses** in a raid), and the cards at the bottom fill with what the top logs on wowconsumes.com bring for your
  class and spec. The addon reads your spec from your talents; click another one to see its lists, or a class icon above them for any other class. A dimmed boss has no
  list for that spec in this version. The lists come with the addon and are refreshed with each release.
- **Raid length** and **Expected wipes** (above the cards): how long you'll be raiding and how many times you think you'll
  wipe. The amounts for your bosses follow them: a flask lasts 2 hours and stays on when you die, so 3 hours takes 2
  however many bosses there are, while a one-hour elixir takes 3, and one more for each wipe. Potions are counted for every
  pull, wipes too. It's never more than one set for every pull. **N/A** leaves either one out; with both on N/A it's one
  set for every boss.
- **Categories** (Flasks, Elixirs & Jujus, ...): click consumes to add them to the cards, and click again to take them
  out. Blue with a tick stacks; orange with a cross conflicts with another card, and the line under the cards says why.
  **Budget options** at the top right of a category shows, under each consume that has one, a cheaper, weaker
  choice that does the same job, with a green arrow to it (the same budget options as wowconsumes.com, strongest
  first). Its tooltip says what you give up; click it to add it to your cards. Click the button again to hide them.
- **My Consumes - Custom**: save your cards as a named list, and click a list to bring it back. They're kept with the character. Pick an icon for a list from every consume's
  icon in the box where you name it (or later, with the note button beside it); to begin with it's the list's first
  consume's.
- **–** beside the x shrinks the window to a small bar; click the bar to bring it back.
- Drag the tabs on the left into the order you like.
- Click a card to take it out; the next consume you pick goes in its place. Every click on the **+** adds another empty card.
- Drag a consume from the lists onto any card. On a full card it takes that consume's place, and one that's already on
  another card swaps with it.
- **Undo** brings back the list a boss, an import or Clear replaced.
- **Auctionator** (beside the cards) gives your cards as an Auctionator shopping list, with how many of each to buy:
  copy it (Ctrl+C), then in Auctionator's Shopping tab click **Import** and paste it (Ctrl+V). Importing it again
  replaces that list, so it stays the same as your cards. Blasted Lands buffs like R.O.I.D.S. aren't sold, so they're
  listed as the parts to hand in for them, times how many you need, less the parts already in your bags.
- **Export** gives your cards as one line to copy (Ctrl+C) and send to a friend. **Import** reads a friend's line, or one
  from wowconsumes.com's **Export for WoW Consumes** button (Ctrl+V, then Enter).
- **What Am I Missing?** (at the bottom of Options, a right-click on the potion button beside your bags, or `/wc list`)
  shows each thing on your list you're short of, with how many more to get and how many you have ("Get 3 more
  (2/5)"). Under a Blasted Lands buff like R.O.I.D.S., a line for each part to hand in for it, with how many you need
  and have. **Export to Auctionator** there copies just those as an Auctionator shopping list (Blasted Lands buffs as
  their parts). What's still to get has an orange outline and a faint glow; untick **Row glow** at its
  top right to turn those off. A list too long for your screen scrolls.
- **Highlight in bags** in What Am I Missing? or Options, or the potion button beside your bags, makes your list's
  items glow (gold for Bring, blue for Optional) and dims everything else until you close your bags. It also says in
  chat what you're short of, and how many of each to get.
- Drag the arrow at the bottom right of Options to resize it.
- **The minimap button** (the addon's picture on the edge of the minimap): click it for Options, right-click it for
  What Am I Missing?, and drag it round the edge to move it. `/wc minimap` hides it.
- **What's new**: the version at the bottom of Options opens a short list of what changed in each version, newest
  first.

Everything is saved for each character.

### Commands

| Type | To |
|---|---|
| `/wc` (or `/wowconsumes`) | Open WoW Consumes Options |
| `/wc list` | Show or hide What Am I Missing? (`/wc missing` too) |
| `/wc bosses` | Open Change bosses: click a boss to switch to its consumes |
| `/wc import` | Open the Import box (`/wc import <string>` imports straight away) |
| `/wc export` | Copy your cards as a string to share |
| `/wc glow` | Turn the bag highlight on or off |
| `/wc button` | Keep the Highlight button on screen where you drag it, for bag addons it can't attach to |
| `/wc bags` | Say which bag support is active |
| `/wc minimap` | Show or hide the minimap button |
| `/wc reset` | Put the windows, tabs, button and icons back to their first size and place |
| `/wc clear` | Empty your cards |
| `/wc icons` | Turn the icons for missing consumes on or off (`/wc icons test` shows what they look like, as if you were missing everything) |
| `/wc icons unlock` | Move the icons: drag them, then click the lock at their top right (or `/wc icons lock`) |

## Bags it works with

| Bags | Notes |
|---|---|
| Blizzard's bags | Separate bags and the combined backpack |
| Bagnon | Not when it's showing another character's bags |
| Baganator | Single and category views |
| ArkInventory | Your bags, not the bank or other characters |
| AdiBags | No longer updated by its author, so may not run on WoW Forever |
| BetterBags | |
| Combuctor | |
| Inventorian | |
| Sorted | Best guess: its code isn't public, so this one is untested |
| LiteBag | |
| ElvUI | ElvUI's own bags (if they're turned off, Blizzard's bags are used) |
| EllesmereUI Bags | Standalone, or as part of EllesmereUI |
| OneWoW Bags | |

If one doesn't glow, please [open an issue](https://github.com/AustinWongParker/wowconsumes-addon/issues) saying
which bag addon and version.

With any other bag addon, WoW Consumes still looks for item buttons that say which bag slot they show, so the
highlight often works anyway. If the potion button doesn't appear beside your bags, type `/wc button` for a
movable one, or use `/wc glow`.

## Icons

With **Consume icons** ticked at the bottom of Options, in raids, dungeons or the open world, whichever you tick there (raids and the open world to begin with), a row of icons
shows above the middle of the screen for each card whose buff is missing or has 5 minutes or less left (right-click an icon to change that). Click an icon
to use the item. It only shows while you're alive and out of combat, and it all hides as soon as combat starts.

- Picks that conflict count as one icon, and having any of them is enough: pick several foods, or Elixir of Minor
  Force and Bogling Root, and a click uses the first one you have.
- A buff from something you didn't pick counts too, when it takes the same spot: with Juju Might on, the Winterfall
  Firewater icon goes away (only one Attack Power bonus counts).
- One weapon stone or oil covers both hands; pick two for main hand then off hand. The off-hand icon only shows with
  a weapon in the off hand.
- Potions, runes and explosives give no buff to track: their icon shows only when you have none in your bags.
- Blasted Lands buffs (R.O.I.D.S. and the rest) only show while you have one in your bags.
- A swipe goes over an icon during the global cooldown, like on an action bar, while it can't be used yet.
- The number in an icon's corner is how many you have in your bags. If the icon stands for a few consumes, it's all of them
  together; the tooltip says how many of each. With none, the icon is faded.
- While you sit and eat, the food icon counts down the 10 seconds until Well Fed comes.
- If using it would replace a buff you have (Elixir of the Mongoose over Elixir of the Grizzly: only one crit bonus
  counts), a click asks first. **Continue** uses it, **Cancel** doesn't.
- Under the mouse, the other items in your bags that do the same job show in a row above the icon. Click one to use
  it instead.
- Right-click an icon for a menu: **Open Options**, **Move Consumes** (or **Lock Consumes** while you're moving them),
  **Change bosses** and **Clear**, which empties your cards (Undo in Options brings them back).
  Under those, **Show type** says what each consume is above its icon (Flask, Elixir, Potion...), **Show at** is how many
  minutes a buff has left when its icon comes up (type 0 to 60; 0 is only once it's gone), and **Spacing** sets how far apart the icons are, from 0 to 100 pixels.
- **Change bosses** switches the icons and your cards to a boss's consumes in one click. In a raid it opens on that raid's
  bosses; anywhere else you pick the raid first. **All bosses** takes the whole raid, **Other raids** goes back to the
  raids, and **Spec** picks another spec of your class. Undo in Options brings back what you had.
- An icon you have nothing to use for says **None in your bags** in its tooltip.
- A Warrior starts with a Fury Warrior starter list (flask, Mongoose, Firewater, Jujus, Rumsey, Force or Root,
  Chili, Strength or Attack Power food, and sharpening stones). Other classes start with an empty list.

To move them, right-click one and pick **Move Consumes**, click **Move icons** in Options, or the lock at the top right of the row (or type `/wc icons unlock`). Every icon then shows
under a green layer: drag it where you like and click the lock again. It remembers the place per character, and
`/wc reset` puts it back. The cog on the lock's left opens Options.

## If it says Out of date

Every addon says which game version it was made for (its "Interface number"). WoW Consumes says
16001 (WoW Forever at launch, December 2026), 16002, 11508 and 11509 (Classic Era). If Blizzard changes the number in a patch, the
game calls the addon out of date. It will usually still work:

- On the AddOns screen, tick **Load out of date AddOns**, or
- Find your game's number: in game, type `/dump select(4, GetBuildInfo())` and press Enter. It prints a number
  such as `16001`. Open `WowConsumes.toc` and `WowConsumes_Forever.toc` in Notepad and add that number to the
  `## Interface:` line, after a comma (e.g. `## Interface: 16001, 16002, 11508, 11509, 16003`).

## For developers

- `Parse.lua` reads the import string (no game calls). `Compat.lua` wraps the game calls that differ between
  clients. `Skin.lua` gives every window wowconsumes.com's look. `UI.lua` is What Am I Missing? and the Import box,
  `Options.lua` the picker, `Custom.lua` the player's named lists, `Stack.lua` its stacking rules, `Raid.lua` the amounts for the raid's length and wipes, `Reminder.lua` the icons for missing consumes, `Menu.lua` their right-click menu and Change bosses,
  `Highlight.lua` the bag glow, `Changelog.lua` the short What's new list, `Minimap.lua` the minimap button, `Budget.lua` the budget options (made by `tests/make_budget.py` from the site's own), and `Adapters/` has one file per bag addon. `Core.lua` holds events and `/wc`.
- `Data.lua` is made from wowconsumes.com's own data (the consumes, categories and stacking rules of its Which
  Consumes Stack? page). Don't edit it by hand: changes come from the website.
- `Media/` holds the white rounded shapes the windows are drawn with, and the boss portraits.
- `Bosses.lua` is made from the site's What consumes to bring lists, for every boss, class and spec. Don't edit it by
  hand either.
- Tests run outside the game with Lua 5.1, from this folder: `lua5.1 tests/test_parse.lua`, then `test_addon.lua`,
  `test_reminder.lua`, `test_options.lua` and `test_raid.lua`. `tests/wow_stub.lua` is a pretend game client and
  `tests/fake_bags.lua` makes pretend buttons shaped like each bag addon's, so they catch Lua errors but not how
  things look in game. GitHub runs them on every push.
- `python tests/preview.py` shows the Options window at http://localhost:8765, run by the addon's own code in the pretend
  client, to click through without the game. The fonts differ from the game's.
- `python gallery/make_gallery.py` makes the CurseForge gallery images the same way, so run it again after a change
  to how the windows look, then upload them by hand on CurseForge.
- A new bag addon needs one file in `Adapters/` (see the comment at the top of `Highlight.lua`), a line in both
  TOC files, its name in `## Notes` and in the list above, and a pretend version in `tests/fake_bags.lua`.
- Releases: tag a version (`git tag 1.0.1` and `git push --tags`). GitHub builds the zip with
  [BigWigsMods/packager](https://github.com/BigWigsMods/packager) and uploads it to CurseForge and to Releases.

### The import string

wowconsumes.com's **Export for WoW Consumes** button gives one line:

```
!WC1;<boss>;<class>;<spec>;<top>;<bring>;<optional>;<check>!
```

- Never a `|` anywhere, because WoW edit boxes read `|` as the start of an escape code.
- `<boss>`, `<class>`, `<spec>`: display names with every `!` `;` `,` `/` `*` and `|` taken out.
- `<top>`: `10`, `50` or `100`, how many top logs the advice comes from.
- `<bring>`: groups joined by `,`. A group is one recommended consume and the ones accepted in its place, joined
  by `/`, best first; any one of them is enough. Each is `itemID`, or `itemID*qty` when more than 1 is needed per
  pull. No consumes: an empty field.
- `<optional>`: the same, for the Optional list.
- `<check>`: 4 lowercase hex digits: the sum of the bytes (UTF-8) of everything between `!WC1;` and the `;` before
  the check, mod 65536.

Example: `!WC1;Chillhowl;Warrior;Fury;10;13452,9206*2/12820*2,20004;13461;0fbb!`

## License

MIT: see [LICENSE](LICENSE). The boss portraits are Blizzard Entertainment's and aren't covered by it. Not made by or
affiliated with Blizzard Entertainment.
