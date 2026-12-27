-- Addon Overlap: where another addon's own switch for a feature is, in the words of its options. Shown on a row that
-- has no Turn off here: the setting isn't in the addon's saved settings (still at its default), or it has none.
--
-- ns.HINTS[addon][category] =
--   { path = { "/ofa", "Tooltips", "Items", "Skill needed on herbs and ore" } }
--        how to get there: a command or window, its pages, and last the switch's own label
--   also = "label"    a second switch on the same page: it takes both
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
-- Monra UI: Bags, MonraBagSystem until 0.2.1.75 (the same code and saved settings)
local MONRA_BAGS = {
    -- (its Equipped / In Mail / In Guild lines have been hard-wired since 0.2.1.10; its In Bank line can be left to
    -- EllesmereUI Bags, Syndicator, BagSync or Altoholic in its "Who does what")
    ownedTips = { none = "its Equipped, In Mail and In Guild lines are always on; only In Bank can be left to another "
        .. "addon, in /eb conflicts" },
    -- (hard-wired since its rev 9: its saved choice is dropped)
    bagSort = { none = "it sorts your bags the first time they open after each login" },
}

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
        upgrades = { page = true },
        rankTips = { path = { "/ofa", "Tooltips", "Items", "BiS lists" } },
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
    -- (its "On" / "Off" settings, like Leatrix Plus's, are written back at logout)
    Leatrix_Maps = {
        mapReveal = { path = { "/ltm", "Elements", "Show unexplored areas" } },
        zoneLevels = { path = { "/ltm", "Elements", "Show zone levels" } },
        mapCoords = { path = { "/ltm", "Elements", "Show coordinates" } },
    },
    idTip = {
        idTips = { none = "IDs on tooltips are all it does" },
    },
    Dominos_Progress = {
        xpBar = { none = "its XP and reputation bars are all it does" },
        repBar = { none = "its XP and reputation bars are all it does" },
    },
    GatherLite = {
        nodeTips = { none = "it writes \"Requires Mining (175)\" on every herb and ore tooltip that lacks it" },
    },
    Mastercraft = {
        nodeTips = { path = { "/mc", "Settings", "Tooltip", "Other", "Gathering nodes: skill and what they give" } },
        -- (the world map's switch is on its General page)
        mapNodes = { path = { "/mc", "Settings", "Nodes", "Gathering nodes on the minimap" } },
        ahScan = { path = { "/mc", "Settings", "Prices", "Scan by itself when I open the auction house and prices are old" } },
        -- (Always / Shift / Off)
        ahTips = { path = { "/mc", "Settings", "Tooltip", "Auction house price: Off" } },
        vendorTips = { path = { "/mc", "Settings", "Tooltip", "What a vendor pays for it: Off" } },
        paidTips = { path = { "/mc", "Settings", "Tooltip", "Your cost and break-even price: Off" } },
        ownedTips = { path = { "/mc", "Settings", "Tooltip", "How many you have on your account: Off" } },
        -- ("Crafted by" and your characters is one part; "Crafted" and the profession a row of the other, with the
        -- vendors and drops)
        craftTips = { path = { "/mc", "Settings", "Tooltip", "Which of your characters can craft it: Off" },
                      also = "Where to get it: vendors, drops, gathering: Off" },
    },
    GoldScout = {
        ahScan = { path = { "Settings", "AddOns", "GoldScout", "Auction house", "Scan automatically when the auction house opens" } },
        ahTips = { path = { "Settings", "AddOns", "GoldScout", "Auction house", "Show GoldScout prices on item tooltips" } },
    },
    AuctionMaster = {
        ahScan = { path = { "Settings", "AddOns", "AuctionMaster", "Full scan", "Scan when the auction house opens" } },
        ahTips = { path = { "Settings", "AddOns", "AuctionMaster", "Tooltip", "Market data in item tooltips: Off" } },
    },
    Auctionator = {
        ahScan = { path = { "Settings", "AddOns", "Auctionator", "Basic Options", "Run autoscan when Auction House is opened." } },
        ahTips = { path = { "Settings", "AddOns", "Auctionator", "Tooltips", "Show auction house value of items in tooltips" } },
    },
    TradeSkillMaster = {
        ahTips = { path = { "/tsm", "Settings", "Tooltip Settings", "AuctionDB", "Min buyout" } },
        vendorTips = { path = { "/tsm", "Settings", "Tooltip Settings", "Values", "Vendor sell price" } },
        paidTips = { path = { "/tsm", "Settings", "Tooltip Settings", "Accounting", "Purchase information" } },
        ownedTips = { path = { "/tsm", "Settings", "Tooltip Settings", "Inventory", "Full inventory" } },
    },
    EllesmereUIBags = {
        -- (off, the list is kept but nothing reads it: what you protected there can be sold)
        protect = { path = { "/eui", "Bags", "Bag Top Bar Icons", "Protect Icon" } },
    },
    MonraUIBags = MONRA_BAGS,
    MonraBagSystem = MONRA_BAGS,
    MonraUITrade = {
        -- (LootWindow.lua: on LOOT_READY with the game's auto loot, every slot in one go)
        loot = { none = "it takes all the loot at once while the game's auto loot is on; it steps back only for "
            .. "SpeedyAutoLoot" },
    },
    BISListTooltip = {
        -- (one switch for each character: off, no list is shown on that one)
        rankTips = { path = { "/blt options", "Enabled" } },
    },
    Altoholic = {
        ownedTips = { path = { "Settings", "AddOns", "Altoholic", "Tooltip", "Show item count per character" } },
    },
    ItemTree = {
        -- (it also turns off the recipes that use the item)
        craftTips = { path = { "/itemtree", "Options", "Tooltip display", "Show profession lines" } },
    },
    GearQuestForever = {
        rankTips = { path = { "/gq", "Tooltips", "Item tooltips" } },
    },
    CheapUpgrades = {
        upgrades = { path = { "Settings", "AddOns", "Cheap Upgrades", "Auction house", "Upgrades tab" } },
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
        -- (its objective dots: the spawn points of the mobs a quest needs)
        mapIcons = { path = { "/qtp", "Map and minimap", "Quest objectives on the map" } },
        mapQuests = { path = { "/qtp", "Map and minimap", "Quest objectives on the map" } },
    },
    TheSentenced = {
        -- (on unless turned off: until then it isn't in its saved settings; its window is in Polish)
        gatherTrack = { path = { "/ts ustawienia", "Mapa", "Automatyczne tropienie" } },
    },
    TrackByTarget = {
        -- (one choice of four; the other three go back to Find Herbs or Find Minerals after a fight)
        gatherTrack = { path = { "/autotrack", "After the fight", "Stay on the creature tracking" } },
    },
    WhatsTraining = {
        trainerInfo = { none = "its tab in the spellbook is the addon itself" },
    },
}

-- 'a > b > "the switch"', and 'and "the other"' for a second switch on that page (`also`)
function ns.HintPath(h)
    local p = h and h.path
    if type(p) ~= "table" or #p == 0 then return nil end
    local out = {}
    for i, s in ipairs(p) do out[i] = i == #p and ('"' .. s .. '"') or s end
    local text = table.concat(out, " > ")
    if type(h.also) == "string" then text = text .. ' and "' .. h.also .. '"' end
    return text
end
