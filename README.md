<p align="center"><img src=".github/logo.png" width="128" alt="Addon Overlap logo"></p>

# Addon Overlap

A World of Warcraft addon (WoW Forever) that finds addons doing the same job. Examples:
- two addons selling your junk;
- quest marks drawn twice over a mob;
- three addons each opening their own bag window.

It shows the evidence for each hit and lets you switch the duplicate off from the same window. Use it as an addon conflict checker: it finds duplicate features, the same thing shown twice, and addons you no longer need.

Type `/overlap` in game, or click the minimap button.

![Two conflicts in the Addon Overlap window: best in slot lines on item tooltips, and coordinates on the world map, each with what every addon was seen doing, its setting and the buttons to fix it](.github/screenshots/02-coordinates-conflict.png)

More in [Screenshots](#screenshots).

## Install

**From CurseForge:** install it with the CurseForge app. Pick your *WoW Forever* installation first.

**From GitHub:**
1. Download the latest release zip (or *Code → Download ZIP*).
2. Put the folder into `World of Warcraft\_forever_\Interface\AddOns\`.
3. Make sure the folder is named exactly **`!AddonOverlap`**, with the exclamation mark. *Download ZIP* names it `AddonOverlap-main`, so rename it. The `!` makes it load before other addons, so it can see which addon calls the game's functions.
4. Restart the game or type `/reload`.

## What it finds

Addon Overlap checks 99 categories:

- **Automatic actions (28).** Things addons do on their own:
  - selling grey items, repairing gear;
  - accepting and turning in quests, gossip options;
  - group invites, summons, resurrection, role checks;
  - loot, loot rolls, bind confirmations;
  - duels and guild invites, cinematics;
  - scanning the auction house when it opens;
  - turning on Find Herbs or Find Minerals on the minimap;
  - mail, trainers, vendor restocking, flight masters, gear swaps, bag sorting and more.
- **Similar modules and windows (71).** Bags, quest trackers, dungeon journals, dungeon maps, dungeon run trackers, trainer spell lists, talent planners, library books, leveling guides, quest marks on nameplates, a unit's name written twice over it, quest marks, herbs and guild members marked twice on the map, the skill on herb and ore tooltips, glow or sparkles on herbs and ore, what item tooltips repeat (auction and vendor prices, what you paid, how many you have, who makes it, best in slot, items kept from selling, spell and item IDs), buff reminders shown twice on screen, game windows restyled by two skins, coordinates, unexplored areas and zone levels on the world map, XP and reputation bars, low durability warnings, gear upgrade tabs in the auction house, damage and threat meters, maps, minimap and minimap button collectors, frame movers, unit and raid frames, nameplates, action bars, boss mods, auction tools, loot councils, info bars, gathering, group finder, chat and more.

Modules of one package (for example `SomeAddon` and `SomeAddon_Bags`) count as one addon.

## How it knows

Each hit carries its evidence, strongest first:

1. **Seen doing it.** While you play, it hooks the game functions for selling, repairing, accepting and the like. It records which addon called them, and whether your click came first or the addon acted on its own.
2. **Saved setting.** It reads the addons' saved options and shows the exact setting, for example `MyBagsDB.autoSell = on`.
3. **Description.** The addon's own notes in its `.toc`.
4. **Weak hints** (off by default). Which game events an addon listens to.

**CONFLICT:** at least two different addons were seen doing it, or have it switched on. **POSSIBLE** / **SIMILAR:** several addons only mention it.

**After an update** of Addon Overlap the list starts again: what the older version saw is cleared, because the new one may judge it differently. Conflicts from settings show at the first scan; the others come back when the addons do it again. Muted and dismissed cards, and the switches it turned off, stay.

**Nameplates.** Out of combat, it checks the visible nameplates and finds which addon drew each quest icon, each progress text such as "7/8" and each copy of the unit's name. It flags:
- quest marks drawn by two addons over one mob;
- the very same icon drawn twice;
- the unit's name written twice: by two addons, or by one addon over the game's own name that it left showing on a plate another addon restyled. The name the game draws over the unit itself, not on the plate, can't be seen by addons.

**Herb and ore tooltips.** It notes which addon wrote each line of a gathering node's tooltip. When two addons write the same number there, such as the skill the node needs ("Requires 245", "Mining 245"), it flags them.

**Item tooltips.** On an item's tooltip it looks for a few kinds of lines: an auction price ("Min Buyout", "GoldScout AH"), a vendor price, what you paid ("Last paid", "Purchased"), how many you have ("Total owned", "Equipped: 1"), who makes it ("Crafted", "Made by"), best in slot ("BiS", "Rank #6"), items kept from selling ("Protected: never sold", ItemTree's "Keep") and IDs ("SpellID 1234", "Item ID: 6948"). When two addons each write a line of the same kind on the same item, it flags them. On the tooltip of a spell or an aura it compares only the ID lines.

**The map.** While the world map is open, and on the minimap out of combat, it notes which addon put each icon where. Two addons whose icons sit on the same spot, at two places or more, are flagged: quest marks, herbs and ore, guild members and friends, or other icons such as rares. A waypoint (TomTom, a path) on a quest giver doesn't count: it sits there on purpose. Neither does a quest mark on a dungeon's entrance, but one entrance marked by two addons does. It also reads the text addons put on the world map's frame: two addons showing coordinates there ("45.2, 33.8") are flagged.

**Buff reminders.** Out of combat, it looks at the icons on screen for a buff you lack (one of your own, or one others cast, such as Fortitude) or a tracking that is off (Find Herbs). The same icon shown by two addons for 8 seconds or more is flagged. Action bars, bag slots, windows, nameplates, party frames, the map and the minimap don't count, and neither does a buff you have.

**Game windows restyled twice.** While a game window is open, such as the mailbox, it compares the texts on it. The same words drawn twice at almost the same spot are flagged: a skin hides the window's own text and draws its own, and another skin shows the game's text again. The addon that drew a copy counts, and for the game's own copy, the addons that restyled that part of the window. One addon's own shadow or glow under its text doesn't count, and neither does one addon's text over the game's own that no other addon restyled.

**Windows, tabs and buttons.** It reads the headings of addon windows when they open, and the titles of addon buttons' tooltips, including tooltips an addon draws itself. A page that an addon lays over a game window, such as the spellbook, counts as being in that window. A heading that names a known feature ("Dungeon Journal", "Class trainer - Hunter", "Library Books") counts as that addon showing it. Two addons seen with the same kind of window, or two tabs for the same thing on the spellbook or in the auction house, are flagged.

On nameplates, tooltips, the map and the screen, each addon's row also says which addons it was seen with, and how often ("with RareScanner 3×"). A card can list many addons; this line shows which of them were caught together.

## Fixing it

Each addon row has buttons:

- **Turn off** switches off only that feature, in that addon's own settings. It shows the exact setting and which characters it affects before it writes anything. When the setting is this character's alone, your other characters keep theirs, and their rows show it as it is there. Some addons go by it only after a `/reload`, so what the addon does before then doesn't count. **Undo** turns it back on. The card stays in the list so Undo stays at hand: marked **OK** when one addon still does it, **TURNED OFF** when none does.
- When there is no Turn off (the setting is still at its default, so it isn't saved, or the addon has no switch for it), the row names the other addon's own option, for example `/ofa > Tooltips > Items > "Skill needed on herbs and ore"`, and an **Options** button opens that addon's options. A row says so when an addon has no switch at all and only Disable stops it.
- A feature you turn off in the addon's own options counts as off at the next scan (opening the window, or **Scan again**), when Addon Overlap knows that switch. What the addon showed before no longer counts, as after **Turn off**. If the addon shows it again, it counts again. An action that you also start by hand in that addon (a quest's Complete in a dialogue window) and that it then does once on its own counts from the second time: the first can be a key it answered late.
- Some addons leave a job to another addon. For example, Quest Tracker Pro doesn't sell junk or repair while Monra UI: Bags has its own auto-sell and auto-repair on. Then its switch doesn't count, and its row says "leaves it to MonraUIBags". If it still does the job, that counts.
- Some addons get what they show from another addon alone. TradeSkillMaster's auction prices come only from TradeSkillMaster_AppHelper, the data of its desktop app. While that isn't loaded, TradeSkillMaster's price switch doesn't count, and its row says "needs TradeSkillMaster_AppHelper, which isn't loaded". If it still shows a price, that counts.
- **Options** / **Choose…** appear when one addon manages a feature for the others. They open that addon's options instead of changing its settings behind its back.
- **Disable** turns the whole addon off, for this character or for all of them, and lists the addons that need it. **Enable again** undoes it.

A click on a count at the top, **Conflicts**, **Possible** or **Similar**, scrolls the list to those cards.

To shorten the list, click a card's heading: the card folds to that one line, and another click unfolds it. **Collapse all** folds every card at once, and **Expand all** unfolds them again. The window remembers which cards are folded. **Copy as text** always includes every row.

To keep a conflict on purpose, click **Mute chat** on its card. Addon Overlap then stops writing about it in chat, including the summary at login, but the window still lists it. If another addon starts doing the same thing, you get a message again. **Unmute chat** turns the messages back on. To turn off all chat messages, use `/overlap quiet`.

To take a conflict out of the list, click **Dismiss** on its card: for one you checked and keep on purpose, or one that is a mistake. The card moves to the bottom of the window, grayed, and leaves the counts and the chat. **Restore** puts it back. It also comes back by itself when another addon starts doing the same thing.

## Screenshots

<table>
<tr>
<td width="50%"><img src=".github/screenshots/01-conflicts-overview.png" alt="Every conflict folded to one line"><br>Every card folded to its heading: <b>Collapse all</b>.</td>
<td width="50%"><img src=".github/screenshots/03-turn-off-dialog.png" alt="The Turn off dialog"><br><b>Turn off</b> shows the exact setting and which characters it affects before it writes anything.</td>
</tr>
<tr>
<td><img src=".github/screenshots/04-disable-dialog.png" alt="The Disable dialog"><br><b>Disable</b> turns the whole addon off and lists the addons that need it.</td>
<td><img src=".github/screenshots/05-help.png" alt="The help in the window"><br><b>Help</b> explains the colors, the lines under an addon and the buttons.</td>
</tr>
<tr>
<td><img src=".github/screenshots/06-weak-hints-disabled-addons.png" alt="Weak hints and disabled addons shown"><br><b>Weak hints</b> and <b>Disabled addons</b>: what an addon did only on your click, and addons off in the addon list, with <b>Enable</b>.</td>
<td><img src=".github/screenshots/07-copy-report.png" alt="The Copy report window"><br><b>Copy report</b>: every conflict with its evidence, as text for a bug report.</td>
</tr>
<tr>
<td><img src=".github/screenshots/08-dismissed.png" alt="A dismissed conflict at the bottom of the list"><br>A dismissed conflict, grayed at the bottom of the list, with <b>Restore</b>.</td>
<td></td>
</tr>
</table>

## Commands

| Command | What it does |
|---|---|
| `/overlap` or `/ovl` | open or close the window |
| `/overlap scan` | scan the addons again |
| `/overlap plates` | which addon draws what over your target, and whose each copy of its name is |
| `/overlap tips` | which addon wrote each line of the last herb or ore tooltip, and the lines it compares on the last item tooltip |
| `/overlap windows` | which open windows show a feature it knows by its heading |
| `/overlap map` | which addon puts which icons on the open world map (or the minimap), the spots two of them share, and who shows coordinates |
| `/overlap reminders` | which addon shows which buff reminder on screen now |
| `/overlap skins` | texts drawn twice on the open game windows, and whose each copy is |
| `/overlap quiet` | chat messages on or off |
| `/overlap keys` | watching key presses on or off |
| `/overlap minimap` | minimap button on or off |
| `/overlap report` | every conflict with all its evidence, as text for a bug report |
| `/overlap reset` | clear the recorded actions |
| `/overlap help` | list the commands |

## Privacy

- **Nothing leaves the game.** The addon sends nothing anywhere.
- **Key presses: only the time.** To tell your clicks from automatic actions, it notes *when* you clicked, pressed a key or a gamepad button, never *which* key. Only the last 48 times stay in memory, and they are never saved. `/overlap keys` turns this off.
- **Other addons' settings change only on Turn off.** You confirm the change first.

## Reporting a problem

Open an issue. In the addon window, click **Copy report** (or type `/overlap report`), press Ctrl+C and paste the text into the issue, with a screenshot. The report lists every conflict with its evidence: the addons' versions, what each was seen doing and when, its settings, and what was turned off. Your characters' names are left out of it. For nameplate problems, also add the output of `/overlap plates` over the mob; for tooltips, `/overlap tips` after hovering the node or the item; for windows, `/overlap windows` with them open; for the map, `/overlap map` with the map open; for buff reminders, `/overlap reminders` while they show; for text drawn twice on a game window, `/overlap skins` with it open.

## Files

| File | What's in it |
|---|---|
| `Categories.lua` | the categories: names, setting-name patterns, description keywords, hooked functions |
| `Core.lua` | hooks, the settings scan, grouping of packages, analysis, Turn off / Disable, slash commands |
| `UI.lua` | the main window, confirm dialogs, Copy as text, Copy report |
| `Plates.lua` | the nameplate check and `/overlap plates` |
| `Tooltips.lua` | the herb and ore tooltip check, the repeated lines on item tooltips, and `/overlap tips` |
| `Windows.lua` | window headings and button tooltips, and `/overlap windows` |
| `Map.lua` | icons and coordinates on the world map, icons on the minimap, and `/overlap map` |
| `Reminders.lua` | buff reminder icons on screen, and `/overlap reminders` |
| `Skins.lua` | texts drawn twice on the game's windows, and `/overlap skins` |
| `Hints.lua` | where other addons keep their own switch for a feature, named as their options name it |
| `Minimap.lua` | the minimap button |

A new kind of duplicate usually means a new entry in `Categories.lua`.

## Releasing

Releases are built by the [BigWigs packager](https://github.com/BigWigsMods/packager) in `.github/workflows/release.yml`:

1. Set `## Version:` in `!AddonOverlap.toc` and add a `## <version>` section at the top of `CHANGELOG.md`.
2. Commit, then push a tag that matches the version: `git tag -a v1.2.0 -m "1.2.0" && git push origin main v1.2.0`. A tag containing `beta` or `alpha` (for example `v1.2.0-beta`) makes a beta or alpha file.
3. The workflow checks the version, builds the zip and publishes it as a GitHub release. It also uploads it to CurseForge as a WoW Forever file, when the `.toc` has `## X-Curse-Project-ID` and the repository has a `CF_API_TOKEN` secret.

*Actions → Release → Run workflow* only builds the zip, as a downloadable artifact, without publishing anything.

A release doesn't change the CurseForge project page. The page's description is kept in `.github/curseforge-description.html`, as HTML. When a release adds or renames a feature, update that file and paste it into **Description** in the CurseForge author console.

The window images in `.github/screenshots` (here and in the project's **Images** on CurseForge) are drawn from the real addon code run on a character's saved data, by `tools/screenshots/make.sh`. Its first lines say how to run it.

## License

[MIT](LICENSE).

The code font in `media/` is JetBrains Mono, under the SIL Open Font License 1.1 ([media/JetBrainsMono-OFL.txt](media/JetBrainsMono-OFL.txt)).
