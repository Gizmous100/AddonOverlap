# Addon Overlap

## 1.5.16

- **New category: a unit's name written twice over its nameplate (99 categories now).** Addon Overlap finds each copy of the unit's name on its nameplate, and which addon wrote it. It flags two cases:
  - two addons each write the name;
  - one addon writes the name over the game's own, which still shows, and another addon restyled that plate.

  Examples are ControllerForever and Monra UI: Nameplates over friendly players' names-only plates. A copy you can't see doesn't count: a see-through one or a black shadow. Neither do an addon's own copies, a quest icon on the plate, or a quest line that names the unit ("Azak slain: 0/1").
- **`/overlap plates` lists the copies of the target's name.** It says whose each copy is (an addon, the game's, or "?") and whether they count. A player's name is written as `<name>`. With one copy on the plate, it says that a second name you see is drawn by the game over the unit itself, where no addon can see it.
- **The list starts again** after this update, as after every update.

## 1.5.15

- **TradeSkillMaster's auction prices count only with TradeSkillMaster_AppHelper.** TradeSkillMaster gets its auction prices only from that addon, the data of its desktop app. Without it, TradeSkillMaster writes no price on item tooltips, even with its "Min buyout" switch on. While TradeSkillMaster_AppHelper isn't loaded, that switch no longer counts under "Auction price on item tooltips", and the row says "needs TradeSkillMaster_AppHelper, which isn't loaded". If TradeSkillMaster still shows a price, that counts. Its other tooltip lines, such as "Purchased" and "Inventory", don't need it and count as before.
- **Help** explains the new "needs …" line.
- **The list starts again** after this update, as after every update.

## 1.5.14

- **Your characters' names are left out of Copy report.** Tooltip lines that list who can craft an item now read `Crafted by <characters> (Cooking)`. Lines that count an item on each character read `<character>  1 (Equipped: 1)`. A player's nameplate is "a player". Your character's name is `<you>` everywhere in the report, setting paths too.
- **Dungeon entrances on the map.** A quest mark on a dungeon's or raid's entrance no longer counts as "Same spot marked twice on the map". One entrance marked by two addons still does.
- **Quest Tracker Pro and Questie: quest marks.** When both icons come from these addons' own files, the pair now counts under "Quest marks on the map", not under "other icons".
- **A card with many addons says how often each pair was caught.** For example "QuestTrackerPro + RareScanner 19×, QuestTrackerPro + Questie 14×". **Copy report** lists them too.
- **A game window restyled twice needs two addons.** One addon's text over the game's own, where no other addon restyled that window, no longer counts. An example is LFG - How It Should Be's "Hyjal" in the group finder. `/overlap skins` marks it "one addon only: not counted".
- **Once is not enough after a switch was found off.** Some actions you can also start by hand in that addon, such as DialogueUI's Complete in a quest window. If the addon then does that on its own only once, it no longer counts: it may have answered a key of yours late. It counts from the second time, and its row says so.
- **More hints.**
  - Mastercraft: the hint names both of its tooltip switches, "Which of your characters can craft it" and "Where to get it".
  - Monra UI: Trade has no switch for fast loot. It takes all the loot at once while the game's auto loot is on, and steps back only for SpeedyAutoLoot.
  - BISListTooltip: `/blt options` and "Enabled".
- **The list starts again** after this update, as after every update.

## 1.5.13

- **New category: game windows restyled twice (98 categories now).** When a game window opens, such as the mailbox, Addon Overlap compares the texts on it. The same words drawn twice at almost the same spot are flagged: one skin hides the window's own text and draws its own, and another skin shows the game's text again. EllesmereUI Blizzard Skins+ and Monra UI do this to the mailbox's "Inbox" tab. The addon that drew a copy counts, and for the game's own copy, the addons that restyled that part of the window. Skin packages are also found by their descriptions (EllesmereUI Blizzard Skins+, Monra UI's windows, Controller Forever: Window Skins).
- **`/overlap skins`** lists the texts drawn twice on the open game windows, and whose each copy is.
- **The counts at the top go to their cards.** A click on **Conflicts**, **Possible** or **Similar** scrolls the list to those cards.
- **The list starts again** after this update, as after every update.

## 1.5.12

- **Monra UI: Bags is known by its new name.** Monra - EasyBags (MonraBagSystem) is now Monra UI: Bags (MonraUIBags). Quest Tracker Pro again leaves selling junk and repairing to it while its own auto-sell and auto-repair are on, so the two don't count twice. Its row says "leaves it to MonraUIBags". The old name still works.
- **Monra UI: Bags' rows say what it has no switch for.** Its Equipped, In Mail and In Guild lines on item tooltips are always on, and only the In Bank line can be left to another addon in `/eb conflicts`. The old "Show equipped, mail & guild counts" option is gone from it.
- **Who was seen with whom.** On nameplates, tooltips, the map and the screen, each addon's row now says which addons it was seen with, and how often ("with RareScanner 3×"). A card with many addons, such as "Same spot marked twice on the map", shows which of them were caught together. **Copy report** lists them all.
- **The list starts again** after this update, as after every update.

## 1.5.11

- **Quest Tracker Pro: two more switches are known.** Its own auction house scan (when it is the one picked to scan) and its "QB Upgrades" tab in the auction house. Their rows now show the setting and a **Turn off**.
- **Quest Tracker Pro's herbs and ore on the map go by its main switch.** Quest Tracker Pro turns the minimap and world map parts back on at every load, so they are no switches. With the main switch off, it counts as off.
- **"Turned off here" only where it is off.** Some addons keep each character's settings apart, such as TheSentenced and Quest Tracker Pro. Turned off on one character, they are no longer shown as turned off on the others, which get a **Turn off** of their own. **Undo** on one character leaves the others' alone. A change that the addon or you turned back on in its options no longer shows either. The **Turn off** dialog now says "this character only" for such settings.
- **An addon that needs an addon that is off is off too.** GatherMate2_Data without GatherMate2 no longer shows under Gathering nodes. With **Disabled addons** on, its row says what it needs.
- **"Together" names the addons that are off here.** What was seen is kept for all your characters, so an addon seen on another character is marked "(disabled)".
- **The list starts again** after this update, as after every update.

## 1.5.10

- **Quest Tracker Pro and Monra - EasyBags don't count as selling and repairing twice.** Quest Tracker Pro leaves both jobs to Monra - EasyBags while its own auto-sell and auto-repair are on. Then Quest Tracker Pro's switch doesn't count, and its row says "leaves it to MonraBagSystem". If it still sells or repairs after that, it counts again.
- **Mastercraft's "Sell grey items at vendors" is read.** Before, Mastercraft showed under auto-sell only after it was seen selling.
- **PrivateFriendsList is out of "Auto-share quests".** Its "Active quests" option sends your quest list to the people on its list. It doesn't share quests with your party.
- **Combat text over nameplates is not a nameplate addon.** ForeverCombatText no longer shows under Nameplates.
- **The list starts again** after this update, as after every update.

## 1.5.9

- **Screenshots of the window.** The README on GitHub shows the list of conflicts, the Turn off and Disable dialogs, Help, weak hints and disabled addons, Copy report, and a dismissed conflict.
- **Nothing changes in game.** It finds the same things in the same way as 1.5.8. The list starts again after this update, as after every update.

## 1.5.8

- **7 new categories, 97 in all:**
  - unexplored areas on the world map (Mapster, Leatrix Maps, MapUtils, EllesmereUI, Naowh Forever);
  - coordinates on the world map (TomTom, Questie, OpenMap, Mapster, Leatrix Maps, MapUtils, EllesmereUI);
  - zone levels and the fishing skill on the world map;
  - XP bar and reputation bar (Bartender4, Dominos Progress, EllesmereUI, Naowh Forever);
  - spell and item IDs on tooltips (idTip, EllesmereUI, Naowh Forever);
  - low durability warning (EllesmereUI, Naowh Forever).
- **Coordinates shown twice are seen.** It reads the text addons put on the world map. Two addons showing coordinates there ("45.2, 33.8") are flagged. `/overlap map` says who shows them.
- **IDs written twice are seen.** On item tooltips, as with prices. Spell and aura tooltips are watched too, for these lines only.
- **Buff reminders shown twice are seen.** Out of combat it looks at the icons on screen for a buff you lack (one of your own, or one others cast, such as Fortitude) or a tracking that is off (Find Herbs). The same icon from two addons for 8 seconds or more is flagged. Action bars, bag slots, windows, nameplates, party frames, the map and the minimap don't count, and neither does a buff you have. `/overlap reminders` lists what each addon shows now.
- **Naowh Forever: many more switches found.** 32 in its QoL module instead of 16, and the switch of each of its other modules. Among them: accepting and turning in quests, gossip, release in battlegrounds, bind confirmations, declining duels, auction prices and alt counts on tooltips, the threat meter, loot roll bars, the minimap button collector, the Top Bar, glow on herbs and ore, the auction house, the dungeon journal, upgrade marks, professions, the leveling guide, the group finder, moving windows, the flight timer, rare alerts, trainers, library books, bags, and its buff and tracking reminders.
- **Each Naowh Forever module counts for itself.** A setting belongs to the module that has it, for example NaowhForever_Bags for bags and NaowhForever_Combat for buff reminders. A module you disabled no longer counts. What Addon Overlap turned off in Naowh Forever before moves with it, so Undo still works.
- **Leatrix Maps' options are named** for unexplored areas, zone levels and coordinates. idTip and Dominos Progress say they have no switch: only Disable stops them.
- **The list starts again** after this update, as after every update.

## 1.5.7

- **A sort when the bags open is the addon's own.** The key or click that opened the bags used to count as yours, so Monra - EasyBags (the first time the bags open after login) and Baganator with "Sort on open" looked like your sort button. Now the bags opening is the moment to watch, and only a click after it (a sort button) is yours. Two addons that sort when the same bags open show as done at the same moment. Baganator and EllesmereUIBags put their own function in place of the game's, so they are watched too.
- **Bank sorts are seen.** The Forever client sorts the bank with C_Container.SortBank, which wasn't watched.
- **ControllerForever's Sort Bags pressed in a fight is yours.** It waits for the end of the fight. A sort right when a fight ends now counts as yours.
- **PetSkillScout's own bag window is found.** Its notes speak only of hunter pets. Its "own bags" setting, when on, counts under Bags and bank.
- **"Bag sorting" is now "Auto-sort bags"**, since a sort you start yourself is no conflict. Monra's row says it has no switch for its sort.
- **The list starts again** after this update, as after every update.

## 1.5.6

- **Dungeon maps: ForeverDungeonJournal is found.** Its MAP tab shows each dungeon's map with your position, but its notes say only "journal", so the card missed it. With DungeonNav it now shows as two addons with dungeon maps. A tab named "Map" is too common to read, so it is known by its name.
- **DungeonNav's button counts as seen.** Its title "Dungeon Maps Navigation", like a window headed "Dungeon & Raid Maps" or "Instance Maps", counts as the addon showing dungeon maps.
- **The list starts again** after this update, as after every update.

## 1.5.5

- **All4One's switches are found.** Its "scan when the auction house opens" switch, when on, counts and gets a **Turn off**. Its one tooltip switch covers both its lines, "Auction house:" and "Vendor pays:". Turned off in its options, its lines no longer count.
- **A wrong switch turned off by an older version says so.** When today's rules don't take the switch Addon Overlap turned off there for that feature, the row says "not its switch for this: Undo puts it back". For example, older versions turned off GatherLite's minimap button tooltip for the skill on herb and ore tooltips. GatherLite has no switch for that skill line.
- **Fewer false conflicts on item tooltips:** a line an addon writes on a tooltip it opened itself, over a row of its own window, is that window's text. PetSkillScout's "crafted: Leatherworking" in its gear list was counted as "who makes it". Such a line counts only once the addon is seen writing that kind of line on a tooltip it didn't open. A bag addon that writes its counts on every item still counts on its own bag buttons.
- **The list starts again** after this update, as after every update.

## 1.5.4

- **Checked against the 100 most popular WoW Forever addons on CurseForge.** Their descriptions and their saved settings, as each one saves them, were run through Addon Overlap. What it missed or got wrong is fixed below.
- **5 new categories, 90 in all:**
  - glow or sparkles on herbs, ore and quest objects (Forever Loot Sparkles, Lueur);
  - dungeon maps, inside the dungeon with your position (Atlas, MapUtils);
  - info bars with the clock, gold and bag space (Titan Panel, EllesmereUI's data bars);
  - loot council, GDKP and soft reserves (RCLootCouncil, Gargul, EllesmereUI's loot council);
  - talent planners (Talents Forever, OneForAll, Naowh Forever).
- **Found now:**
  - Scrap sells junk; its sell and repair switches are found;
  - SilverDragon finds rare mobs;
  - Platynator draws nameplates;
  - HealBot draws raid frames;
  - BetterBlizzFrames draws unit frames;
  - Glowing Bars highlights procs;
  - Naowh Forever's training and profession modules;
  - EnhanceQoL's switches for quests, gossip, quick loot and cinematics;
  - Leatrix Plus's "Disable loot warnings" and flight times.
- **Turn off counts from the next /reload.** Addon Overlap writes the switch straight into the addon's settings, and many addons go by it only after a reload: Questie keeps the minimap icons it already drew. What the addon does before the reload no longer counts as "still shows it". If it does it again after the reload, the switch didn't work, and the card says so.
- **Turn off again keeps the first switch.** When a later version finds one more switch for the same feature, **Undo** puts back both.
- **Fewer false conflicts:**
  - **Leatrix Plus** saves its sub-options as "On" while the feature is off, for example which quests to accept while quest automation is off. Its main switch now decides: quests, summons, repair, junk selling and release in PvP. The same goes for EnhanceQoL's repair and group invites, and Plumber's quest marks on nameplates.
  - **A setting for speed or a format** is no switch (Plumber's fast loot speed is a number).
  - **Modules of one package** with no Group field count as one addon, when each needs the package's core: EnhanceQoL's Skinner and Objective Tracker, Titan Panel's plugins.
  - **Wrong categories:**
    - TitanBag is a Titan Panel plugin, not a bag addon;
    - Forever Loot Sparkles' Coloring and Lueur light up nodes and don't gather;
    - Gargul's "auto looting" hands out a raid's loot and is not fast loot.
  - **Altoholic's "Total owned"** has a switch of its own (ShowTotalItemCount), next to the counts per character. Both are found, so **Turn off** hides it too.
  - **Item tooltips:** Mastercraft's advice "Pays 7s 46c more than vendoring" and QuestTrackerPro's "A vendor pays … for what you replace" are no vendor price.
- **The list starts again** after this update, as after every update.

## 1.5.3

- **New: Dismiss a conflict.** Each CONFLICT and POSSIBLE card has a **Dismiss** button, for a conflict you checked and keep on purpose, or one that is a mistake. The card moves to the bottom of the window, grayed, and leaves the counts and the chat. **Restore** puts it back. It also comes back by itself when another addon starts doing the same thing.
- **New: Copy report** at the top of the window, or `/overlap report`. It gives every conflict with all its evidence as text to paste into a bug report: the addons' versions, what each was seen doing and when, its settings and how each one counts, what was turned off, and the window's filters.
- **After an update the list starts again.** What the older version saw is cleared, because the new one may judge it differently. Conflicts from settings show at the first scan; the others come back when the addons do it again. Muted and dismissed cards, and the switches you turned off here, stay. This update from 1.5.2 clears it too.
- **A card you turned something off in says so.** It stays in the list so **Undo** stays at hand, also with "Only duplicates": **OK** when one addon still does it, **TURNED OFF** when none does, with a note why it is listed. Before, a card where no addon did it any more said WEAK HINT, even with "Weak hints" off.
- **Fewer false conflicts:**
  - **Fast loot:** an addon that loots the item you clicked a moment later, once the server answers (OneForAll's full-bags helper), counts as your click.
  - **Defaults are no switch.** NaowhForever writes its defaults at each login next to the setting it really uses, which put it in Fast loot and Auto-scan the auction house. Settings kept as defaults, presets or a record of which addon you picked for a feature no longer count.
  - **A setting that says how often** (minutes, seconds, an interval) is no switch.
  - **Auto-sell junk:** a module with no switch of its own goes by its package's. EllesmereUIQoL and EllesmereUIBags sell junk by EllesmereUI's switch: off there, it is off for them too.
  - **Quest marks on nameplates:** EllesmereUINameplates' objective type icon is only one more small icon, not the quest text. Hiding its Quest Objective Text element now counts as off.
  - **Herbs and ore on the map:** Mastercraft's "Show nodes: never" turns all its node pins off. QuestTrackerPro's gathering node switches are found.
  - **Launcher buttons:** a minimap or data bar button shown by another addon (EllesmereUI's data bars) counts as the addon it opens, such as ForeverDungeonJournal or What's Training?.
  - **Dungeon journal:** an option called "Dungeons and raids" (OpenMap's dungeon icons) is no journal.
  - **Item tooltips:** Mastercraft's "Pays 1 more than the auction house" is no auction price, its "Vendor  <name> - <place>" (who sells it) is no vendor price, and "With what you paid" (a profit) is no price paid.
  - **The map:** an icon it can't tell apart counts as a quest mark or a node only for an addon that draws those. RareScanner's and GatherMate2's pins are no quest marks.
  - **Gathering nodes:** TrackByTarget is no gathering addon. "Find Herbs or Find Minerals" in its notes is the minimap tracking.

## 1.5.2

- **New category: Find Herbs and Find Minerals turned on by themselves**, 85 in all. The game keeps one tracking on at a time. TheSentenced turns gathering back on every 15 seconds and after each fight. TrackByTarget turns it back on after a fight. Each undoes the other's switch and the tracking you picked. Addon Overlap flags them in two cases:
  - two addons are seen turning on Find Herbs or Find Minerals by themselves. Another tracking (Track Beasts, the town's) doesn't count, and neither does the game's own tracking menu or an addon's button you click, such as Mastercraft's "Turn on";
  - their own switch is on. TheSentenced's "Automatyczne tropienie" gets a **Turn off** once it is saved in its settings; until then, and for TrackByTarget's "After the fight", the row says where it is.
- **Fixed: a conflict stayed after you turned the switch off in the addon's own options.** Your click that the addon answered later (it looted the item you clicked) made its old automatic actions look new, so the row said "still does it on its own". Now only what the addon does by itself after the switch is off counts. The date on the row is the last time it did it by itself.

## 1.5.1

- **Fold the cards.** A click on a card's heading folds the card to that one line, with the number of addons, and another click unfolds it. **Collapse all** / **Expand all** at the top folds or unfolds every card. The window remembers which cards are folded. **Copy as text** still includes every row.
- **A switch you turn off in the addon's own options counts.** At the next scan (opening the window, or **Scan again**) Addon Overlap sees the switch off, and what the addon showed before no longer counts, as after **Turn off**. The row says "turned off in its own options". If the addon shows the feature again, it counts again. Before, only **Turn off** in this window did that.
- **QuestTrackerPro's quest objectives on the map have their switch.** Its objective dots can sit on RareScanner's rare mobs, on the map card "other icons". That card and the quest marks card now find its "Quest objectives on the map" switch. ("Rare quest mob alerts" is a different feature: an alert when such a mob is near.)
- **Reload UI is always at the top of the window.** It turns green when something you turned off here needs a reload.
- **New category: auction house scans when it opens**. GoldScout, Mastercraft, AuctionMaster and Auctionator can each scan the auction house by themselves when you open it. Two of them at one opening break each other's scan: the auction house runs one search at a time, and allows a full scan once every 15 minutes for all addons together. Addon Overlap flags them in two cases:
  - two addons are seen scanning by themselves, in the first 15 seconds after the auction house opens. A scan you start later, with a click, doesn't count;
  - their own "scan when it opens" switch is on. That switch gets a **Turn off**.
- **Two trainer tabs in the spellbook are found.** What's Training? and OneForAll each add a "what can I learn" tab to the spellbook. Addon Overlap now flags them as a conflict:
  - it also reads tooltips that an addon draws itself, such as What's Training?'s "What can I train?";
  - a page that an addon lays over a game window counts as being in that window. What's Training?'s page, headed "Class Spells" when the spellbook is open on two pages, counts in the spellbook.
- **New: what item tooltips repeat**, seven categories, 84 in all. Many addons write the same thing under an item. Addon Overlap now compares these lines:
  - an auction price: Mastercraft, GoldScout, TradeSkillMaster, Auctionator, AuctionMaster, Cheap Upgrades;
  - a vendor price, which the game already shows: TradeSkillMaster, Mastercraft, AuctionMaster. The game's own "Sell Price" line doesn't count, also when an addon such as MonraBagSystem draws it as text;
  - what you paid: TradeSkillMaster Accounting, Mastercraft;
  - how many you have, on which character: Syndicator, Altoholic, MonraBagSystem, Mastercraft, TradeSkillMaster;
  - who makes it: Mastercraft, ItemTree;
  - best in slot or the rank for your spec: OneForAll, GearQuest;
  - an item kept from selling: EllesmereUIBags' protected items, ItemTree's Keep tag. Each addon keeps its own list, so an item kept in one can still be sold by the other's junk selling. This card has no **Turn off**: switching a protection off would leave the items it guards to be sold.

  Addon Overlap flags them in two cases:
  - two addons are seen writing a line of the same kind on the tooltip of the same item. `/overlap tips` shows those lines on the last item, by kind;
  - their own switch for that line is on. That switch gets a **Turn off** where it is a plain on/off; for the others, the card says where it is.
- **Two gear-upgrade tabs in the auction house are found.** Cheap Upgrades' "Upgrades" tab and the "Cheap Upgrades" view of OneForAll's OFA tab count as the same feature. A tab that Auctionator's or TradeSkillMaster's tab library makes for another addon now counts as that addon's.

## 1.5.0

- **New: Mute chat on a conflict you keep.** Each CONFLICT card has a **Mute chat** button. After you click it, Addon Overlap stops writing about that conflict in chat and leaves it out of the summary at login. The window still lists it. If another addon starts doing the same thing, you get a message again. **Unmute chat** turns the messages back on.

## 1.4.1

- **Herb and ore pins with the game's icons are recognized.** TheSentenced's guild pins (the Mining and Herbalism icons) on GatherMate2's nodes now go to "Herbs and ore on the map", not to "other icons". Its map switches get a **Turn off**.
- **New category: guild members and friends on the map**, 76 in all. OneForAll shows guild members as dots, including those who share their place through OpenMap, and OpenMap shows them too. A dot that stands on a herb or a quest giver doesn't count.
- **Mastercraft's gathering nodes** on the map and minimap are recognized, with a **Turn off**.
- Where to switch it off: OneForAll's quest icons and guild dots on the map, OpenMap's guild members, Mastercraft's minimap nodes.
- **Faster on big maps:** up to 15,000 frames per look (a stitched map has thousands), and a map view that hasn't changed is looked at again only after 10 seconds.
- What 1.4.0 put under "Same spot marked twice on the map (other icons)" is cleared once, and sorted again as you play.

## 1.4.0

- **New: icons on the map.** While the world map is open, and on the minimap out of combat, Addon Overlap notes which addon put each icon where. It flags two addons whose icons sit on the same spot at two places or more. Three new categories, 75 in all:
  - quest marks on the map (givers, turn-ins, objectives);
  - herbs and ore on the map;
  - the same spot marked twice with other icons, such as rares.
- A waypoint on a quest giver (TomTom, a path) doesn't count, and neither does a quest mark on a herb: they sit there on purpose.
- Each addon's own map switch gets a **Turn off** where Addon Overlap finds it: Questie, OneForAll, GatherMate2, GatherLite. A switch that is on proves nothing alone: only icons seen on the map make a conflict.
- `/overlap map` lists which addon puts which icons on the open world map (or the minimap), and the spots two of them share.
- Releases now also go to CurseForge.

## 1.3.0

- **New: windows, tabs and buttons.** Addon Overlap reads the headings of addon windows when they open, and the titles of addon buttons' tooltips. It flags two addons that show the same kind of window, such as two dungeon journals or two trainer tabs in the spellbook. `/overlap windows` lists what it finds on screen.
- **New: where to switch it off.** When a row has no **Turn off**, it names the option in that addon's own settings, for example `/ofa > Tooltips > Items > "Skill needed on herbs and ore"`. If the addon has no such option, the row says that only **Disable** stops it. An **Options** button opens the addon.
- **Conflicts first:** the CONFLICTS section now heads the list.
- **6 new categories**, 72 in all: library books, dungeon run trackers, threat meters, leveling guides, frame movers and minimap button collectors.
- **Popular addons:**
  - Leatrix Plus's options are read now. Its settings can't be turned off from here, so each row shows the path to the switch in `/ltp`.
  - Bagnon, Baganator, Bartender4, Prat, Chattynator, Leatrix Maps, MinimapButtonButton, MoveAny, BlizzMove and others are recognized.
- **Fewer false hits:** these no longer land in the wrong category:
  - Details! as a gathering addon;
  - voice-over packs as a dialogue window;
  - Glowing Bars as action bars;
  - one-button fishing as a rotation helper;
  - leveling guides as profession helpers;
  - GatherLite's minimap button tooltip as a herb and ore tooltip switch. If you pressed **Turn off** on it, **Undo** on that row puts it back.
- **Nameplates:** quest icons are recognized when the game gives only file IDs. `/overlap plates` names the other icons, or gives their file ID.
- **Herb and ore tooltips:**
  - a tooltip is read twice, for addons that write late;
  - it is counted again when more addons write on it;
  - `/overlap tips` shows the file behind a line it can't attribute, and how often the game refilled the tooltip.

## 1.2.0

- **New: herb and ore tooltips.** Finds addons that write the same number on a gathering node's tooltip, such as the skill it needs ("Requires 245", "Mining 245", "Mining (245)"). Each of them gets a **Turn off** button for its own switch. `/overlap tips` shows which addon wrote each line of the last such tooltip.
- **Nameplates:** quest marks are found also when the game doesn't tell which addon made them. Addon Overlap now notes the addon when the mark is made.
- **Nameplates:** a quest icon counts even when the game doesn't call the mob a quest mob. WoW Forever misses mobs that drop a quest item. A progress text such as "3/9" without an icon still counts only on a quest mob.
- **Settings scan:** big saved settings are read level by level. A setting next to a large database is no longer missed, for example Mastercraft's `tipNodes`.

## 1.1.1

- Tooltips of the row buttons open beside the window, so they no longer cover the rows.
- Long setting paths keep their beginning, which names whose settings they are: `EllesmereUIDB.….addons.EllesmereUINameplates.showQuestObjectiveTypeIcon`.
- Code too long for one line breaks between keys, and the value stays next to its setting.
- **Choose…** on an addon whose setting is already off no longer warns about switching it off.

## 1.1.0

First public release.

- Lists addons that do the same job, in 65 categories:
  - **Automatic actions** (26): auto-sell junk, auto-repair, auto-accept and turn in quests, group invites, summons, loot rolls, mail, flight masters, bag sorting and more.
  - **Similar modules and windows** (39): bags, quest trackers, damage meters, maps, unit and raid frames, nameplates, boss mods, auction tools and more.
- Evidence for every hit:
  - what an addon was seen doing on its own while you play;
  - the exact saved setting that turns the feature on;
  - the addon's own description.
- Nameplates: finds quest marks (icon or "7/8" progress) drawn by two addons over the same unit, and the same icon drawn twice. `/overlap plates` shows which addon draws what over your target.
- Fix it from the window:
  - **Turn off** switches one feature off in that addon's settings. It shows the exact setting first and can be undone.
  - **Options** / **Choose…** opens the addon that manages the feature.
  - **Disable** turns off the whole addon, for this character or all of them.
- Window:
  - counts at the top;
  - one card per category;
  - setting paths in code fields;
  - legend behind **Help**;
  - **Copy as text** for bug reports.
- Minimap button and Addon Compartment entry.
