-- Addon Overlap: where another addon's own switch for a feature is, in the words of its options. Shown on a row that
-- has no Turn off here: the setting isn't in the addon's saved settings (still at its default), or it has none.
--
-- ns.HINTS[addon][category] =
--   { path = { "/ofa", "Tooltips", "Items", "Skill needed on herbs and ore" } }
--        how to get there: a command or window, its pages, and last the switch's own label
--   { none = "why" }  it has no switch for this: only Disable stops it
--   { page = true }   a page of the addon's own window: it shows only when you open it
--
-- Taken from each addon's code (December 2026); Leatrix Plus from its option names on CurseForge (its "On" / "Off"
-- settings can't be turned off here: it writes them back at logout). An addon that renames its options needs its line
-- here changed.
local _, ns = ...

local EUI_GATHER = { path = { "/eui", "Forever Essentials", "General", "Gathering Skill in Tooltips" } }
local EUI_QUICKLOOT = { path = { "/eui", "Quality of Life", "QoL", "General", "Quick Loot" } }
local LTP_QUESTS = { path = { "/ltp", "Automation", "Automate quests" } }

ns.HINTS = {
    OneForAll = {
        nodeTips = { path = { "/ofa", "Tooltips", "Items", "Skill needed on herbs and ore" } },
        questPlates = { path = { "/ofa", "Quests", "In the world", "Quest marks on nameplates" } },
        loot = { path = { "/ofa", "Loot & Vendors", "Looting", "Quicker loot" } },
        gossip = { path = { "/ofa", "Miscellaneous", "NPCs", "Skip the talk at service NPCs" } },
        questAccept = { path = { "/ofa", "Quests", "Quest givers", "Accept quests automatically" } },
        questTurnIn = { path = { "/ofa", "Quests", "Quest givers", "Turn in quests automatically" } },
        repair = { path = { "/ofa", "Loot & Vendors", "Merchants", "Auto repair" } },
        sell = { path = { "/ofa", "Loot & Vendors", "Merchants", "Sell junk" } },
        trainerInfo = { path = { "/ofa", "Spells", "Spellbook", "Trainer button in the spellbook" } },
        dungeonJournal = { page = true },
        libraryBooks = { page = true },
        hunterPets = { page = true },
        instanceTracker = { path = { "/ofa", "Interface", "Dungeon tracker" } },
        mapQuests = { path = { "/ofa", "World Map", "Quests", "Quest icons" } },
        mapGuild = { path = { "/ofa", "Guild", "World Map", "Guild members on the map" } },
    },
    OpenMap = {
        mapGuild = { path = { "Settings", "AddOns", "OpenMap", "Guild members on the map" } },
    },
    Leatrix_Plus = {
        questAccept = LTP_QUESTS,
        questTurnIn = LTP_QUESTS,
        gossip = { path = { "/ltp", "Automation", "Automate gossip" } },
        sell = { path = { "/ltp", "Automation", "Sell junk automatically" } },
        repair = { path = { "/ltp", "Automation", "Repair automatically" } },
        loot = { path = { "/ltp", "System", "Faster auto loot" } },
        minimapButtons = { path = { "/ltp", "Interface", "Enhance minimap", "Combine addon buttons" } },
    },
    GatherLite = {
        nodeTips = { none = "it writes \"Requires Mining (175)\" on every herb and ore tooltip that lacks it" },
    },
    Mastercraft = {
        nodeTips = { path = { "/mc", "Settings", "Tooltip", "Other", "Gathering nodes: skill and what they give" } },
        -- (the world map's switch is on its General page)
        mapNodes = { path = { "/mc", "Settings", "Nodes", "Gathering nodes on the minimap" } },
    },
    SkillUpForever = {
        nodeTips = { path = { "Settings", "AddOns", "Skill Up Forever", "Tooltips and sorting",
            "Gathering skill on nodes" } },
    },
    EllesmereUIForeverEssentials = { nodeTips = EUI_GATHER },
    EllesmereUI = { nodeTips = EUI_GATHER, loot = EUI_QUICKLOOT },
    EllesmereUIQoL = { loot = EUI_QUICKLOOT },
    EllesmereUINameplates = {
        questPlates = { path = { "/eui", "Nameplates", "Enemy", "Quest Objective Text" } },
    },
    QuestTrackerPro = {
        questPlates = { path = { "/qtp", "Map and minimap", "Quest icons on nameplates" } },
    },
    WhatsTraining = {
        trainerInfo = { none = "its tab in the spellbook is the addon itself" },
    },
}

-- 'a > b > "the switch"'
function ns.HintPath(h)
    local p = h and h.path
    if type(p) ~= "table" or #p == 0 then return nil end
    local out = {}
    for i, s in ipairs(p) do out[i] = i == #p and ('"' .. s .. '"') or s end
    return table.concat(out, " > ")
end
