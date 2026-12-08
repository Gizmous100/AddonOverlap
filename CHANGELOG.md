# Addon Overlap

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
