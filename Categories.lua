-- Addon Overlap: what counts as "the same function".
--
-- kind     "auto"    = an automatic action (sell, repair, accept...), "feature" = a similar module / window.
-- apis     API calls that perform the action. Each entry lists alternatives: the first one that exists is hooked.
--          cond = "merchant": counts only while a merchant window is open.
--          cond = "opening": counts only in the first seconds after one of the `triggers` (a scan that starts by itself
--          when a window opens; what you start later is left alone).
--          cond = "gatherTrack": counts only when it turns on Find Herbs or Find Minerals (not another tracking).
-- triggers events that open the moment for the action (a window shows). A call counts as yours (manual) only
--          if a click / key / pad press happened after that event and right before the call.
-- opens    the game's functions that open the window (the bags: ToggleAllBags...): a call to one is a trigger too.
--          The key or click that opened it counts as yours only for a call at that same moment, not for one an
--          addon makes a moment later (a sort when the bags open).
-- afterFight true: a call right when a fight ends is yours (ControllerForever's Sort Bags waits for the end).
-- lag      seconds a call can come after your click and still be yours (default 0.35): an addon that waits for the
--          server first (OneForAll's full bags helper loots your item once the one you destroyed is gone).
-- hints    events whose listeners are shown as a weak hint.
-- sv       setting names (lowercase, letters and digits only) in an addon's saved settings.
--          { p = pattern, no = pattern the key must not match, ctx = {...} the parent path must contain one of,
--            nctx = {...} the parent path must contain none of }. The parent path starts with the settings'
--          own name ("questiedbprofile/...", "azerothtaxidb"), so a bare "autoAccept" can be told apart.
--          loud = true: counts even when its name sounds like it only tunes a feature ("tooltip"); nonum = true: a
--          number under that name is not the switch. off = {...}: for a setting that holds a choice, the values
--          (lowercase) that mean the feature is off ("keep"). master = true: the addon's main switch for it; off, the
--          feature is off whatever its other settings say (Mastercraft's nodesWhen = "never"). onOnly = true: counts
--          only when on, for one part of a feature whose other parts are on by default and not saved (Naowh's
--          raidBuffs next to personalBuffs).
-- kw       patterns for the addon's name / title / notes (lowercase).
-- nm       patterns for the addon's name or title alone (lowercase, "$" = its end): "EllesmereUIBags" -> "bags".
-- nkw      patterns that, found in the name / title / notes, rule a kw or nm match out ("threat meter" for meters).
-- weakSv   true: a setting found on only says where the switch is; a conflict needs the addons seen doing it.
-- win      patterns for a heading in an addon's window, or the title of its button's tooltip (lowercase, the whole
--          text, at most 60 letters): seen on screen, it counts as the addon showing it (Windows.lua).
--          { pattern, where = "the spellbook" }: only in (or hung over) that game window, for a heading that names
--          the feature only there ("Class Spells"). There a text in small print counts too (a tab, a list's button).
-- leaves   { [addon] = other addon, or a list of them }: the addon leaves the job to the other while the other's own
--          switch is on (it asks the other first and skips its own). Its switch on doesn't count then. A list is for
--          one addon under its names, old and new (the first one found with its switch on is taken).
-- needs    { [addon] = other addon }: the addon gets what it shows from the other alone. While the other isn't
--          loaded, its switch on doesn't count (seen doing it, it still does): TradeSkillMaster's auction prices
--          come only from TradeSkillMaster_AppHelper, the data of its desktop app.
local _, ns = ...

local NOT_QUEST = { "invit", "group", "party", "summon", "resurrect", "duel", "guild", "trade", "friend", "lfg", "queue" }
local NOT_TEXT = { "chat", "edit", "search", "whisp", "name", "input", "box", "macro", "text" }
-- the settings of auction and price addons (an "autoScan" elsewhere can be a rare mob scanner's)
local AUCTION_CTX = { "auction", "goldscout", "mastercraft", "tradeskillmaster", "tsm", "price", "all4one" }
-- All4One's one switch for both its tooltip lines, "Auction house:" and "Vendor pays:"
-- (a new table for each category: CompileRules writes its category into the rule)
local function All4OneTip() return { p = "^tooltip$", ctx = { "all4onedata/opt" }, loud = true } end

ns.CATEGORIES = {
    ---------------------------------------------------------------- automatic actions
    {
        key = "sell", kind = "auto", name = "Auto-sell junk (grey items)",
        apis = { { "C_Container.UseContainerItem", "UseContainerItem", cond = "merchant" }, { "C_MerchantFrame.SellAllJunkItems" } },
        triggers = { "MERCHANT_SHOW" }, hints = { "MERCHANT_SHOW" },
        -- (Leatrix Plus saves its sub-options "On" while the feature is off: its main switch decides.
        -- Mastercraft's "Sell grey items at vendors" is MastercraftDB.settings.autoJunk.)
        sv = { { p = "^autoselljunk$", ctx = { "leaplusdb" }, master = true },
               "^autosell", "^selljunk", "^sellgr[ae]y", "^sellpoor", "^selltrash", "^vendorjunk", "^vendorgr[ae]y",
               "^autovendor", { p = "^autojunk", ctx = { "sell", "vendor", "merchant" } }, "^junksell", "^sellalljunk",
               { p = "^sell$", ctx = { "scrap" } }, { p = "^autojunk$", ctx = { "mastercraft" } } },
        kw = { "auto[%s%-]?sell", "sells? %a* ?junk", "sells? all %a* ?junk", "sells? gr[ae]ys?", "vendors? %a* ?junk",
               "vendors? %a* ?gr[ae]y", "junk seller", "sells? trash" },
        -- (QuestTrackerPro asks Monra UI: Bags first: MonraBagSystemAPI.SellsJunk. Its folder was MonraBagSystem
        -- until 0.2.1.75, with the same API and saved settings.)
        leaves = { QuestTrackerPro = { "MonraUIBags", "MonraBagSystem" } },
    },
    {
        key = "repair", kind = "auto", name = "Auto-repair gear",
        apis = { { "RepairAllItems" } },
        triggers = { "MERCHANT_SHOW" }, hints = { "MERCHANT_SHOW" },
        sv = { { p = "^autorepairgear$", ctx = { "leaplusdb" }, master = true },
               { p = "^autorepair$", ctx = { "enhanceqoldb" }, master = true },
               "^autorepair", "^repairauto", { p = "^repair$", ctx = { "scrap" } } },
        kw = { "auto[%s%-]?repair", "repairs? %a* ?automatically", "automatic repairs?" },
        -- (QuestTrackerPro asks Monra UI: Bags first: MonraBagSystemAPI.Repairs)
        leaves = { QuestTrackerPro = { "MonraUIBags", "MonraBagSystem" } },
    },
    {
        key = "questAccept", kind = "auto", name = "Auto-accept quests",
        apis = { { "AcceptQuest" }, { "ConfirmAcceptQuest" }, { "C_GossipInfo.SelectAvailableQuest" }, { "SelectAvailableQuest" } },
        triggers = { "QUEST_DETAIL", "QUEST_GREETING", "GOSSIP_SHOW", "QUEST_ACCEPT_CONFIRM" },
        hints = { "QUEST_DETAIL", "QUEST_ACCEPT_CONFIRM" },
        sv = { { p = "^automatequests$", ctx = { "leaplusdb" }, master = true },
               { p = "^autoaccept$", ctx = { "quest" }, nctx = NOT_QUEST }, "^autoacceptquests?$", "^autoquestaccept", "^acceptquests?$",
               "^autoquests?$", "^questautoaccept", "^autopickup", "^automatequests?$", "^autochoosequests?$",
               { p = "^questaccept$", ctx = { "naowhforever" } } },
        kw = { "auto[%s%-]?accepts? %a* ?quests?", "accepts? quests? automatically", "automatically accepts? %a* ?quests?",
               "auto[%s%-]?quests?%f[%A]", "quest auto[%s%-]?accept" },
    },
    {
        key = "questTurnIn", kind = "auto", name = "Auto turn-in quests (and pick the reward)",
        apis = { { "CompleteQuest" }, { "GetQuestReward" }, { "C_GossipInfo.SelectActiveQuest" }, { "SelectActiveQuest" } },
        triggers = { "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_GREETING", "GOSSIP_SHOW" },
        hints = { "QUEST_PROGRESS", "QUEST_COMPLETE" },
        sv = { { p = "^automatequests$", ctx = { "leaplusdb" }, master = true }, "^autochoosequests?$",
               "^autoturnin", { p = "^autocomplete$", nctx = NOT_TEXT }, "^autocompletequests?", "^autoquestcomplete",
               "^autohandin", "^autodeliver", "^autoquestturnin", "^turninquests?$", "^autoselectreward", "^autoreward",
               "^autoturn", { p = "^questturnin$", ctx = { "naowhforever" } } },
        kw = { "auto[%s%-]?turn[%s%-]?ins?", "auto[%s%-]?complete", "turns? in quests? automatically",
               "hand[%s%-]?ins? automatically", "auto[%s%-]?hand[%s%-]?in", "automatically turns? in",
               "automatically completes? %a* ?quests?" },
    },
    {
        key = "gossip", kind = "auto", name = "Auto-pick NPC gossip options",
        apis = { { "C_GossipInfo.SelectOption" }, { "C_GossipInfo.SelectOptionByIndex" } },
        triggers = { "GOSSIP_SHOW" }, hints = { "GOSSIP_SHOW" },
        sv = { "^autogossip", "^skipgossip", "^gossipskip", "^autoselectgossip", "^autoselectoption", "^skipdialog",
               "^autodialog", "^automategossip$", "^autochoosegossip$",
               { p = "^gossipauto$", ctx = { "naowhforever" } } },
        kw = { "skips? %a* ?gossip", "auto[%s%-]?gossip", "gossip skip", "skips? npc chat", "auto[%s%-]?selects? %a* ?gossip" },
    },
    {
        key = "groupInvite", kind = "auto", name = "Auto-accept group invites",
        apis = { { "AcceptGroup" } },
        triggers = { "PARTY_INVITE_REQUEST" }, hints = { "PARTY_INVITE_REQUEST" },
        sv = { { p = "^autoacceptgroupinvite$", ctx = { "enhanceqoldb" }, master = true },
               { p = "^autoaccept$", ctx = { "invit", "group", "party" } }, { p = "accept%a*invites?$", no = "guild" },
               "^autoacceptgroups?", "^acceptgroup", "^autoacceptparty", "^autojoingroup", "^acceptpartyfriends$" },
        kw = { "auto[%s%-]?accepts? %a* ?invites?", "accepts? %a* ?invites? automatically",
               "automatically accepts? %a* ?invites?" },
    },
    {
        key = "autoInvite", kind = "auto", name = "Auto-invite players to your group",
        apis = { { "C_PartyInfo.InviteUnit", "InviteUnit" } },
        triggers = {}, hints = {},
        sv = { "^autoinvite", "^whisperinvite", "^invitekeyword", "^keywordinvite", "^autoinv$", "^inviteonwhisper", "^invitefromwhispers?$" },
        kw = { "auto[%s%-]?invites?", "automatically invites?", "invites? %a* ?players? who", "keyword invite",
               "whisper invite" },
    },
    {
        key = "summon", kind = "auto", name = "Auto-accept summons",
        apis = { { "C_SummonInfo.ConfirmSummon", "ConfirmSummon" } },
        triggers = { "CONFIRM_SUMMON" }, hints = { "CONFIRM_SUMMON" },
        sv = { { p = "^autoacceptsummon$", ctx = { "leaplusdb" }, master = true },
               "^autosummon", "^acceptsummons?", "^autoacceptsummons?", "^summonaccept" },
        kw = { "accepts? %a* ?summons?", "auto[%s%-]?summon", "summon accept" },
    },
    {
        key = "resurrect", kind = "auto", name = "Auto-accept resurrection",
        apis = { { "AcceptResurrect" } },
        triggers = { "RESURRECT_REQUEST" }, hints = { "RESURRECT_REQUEST" },
        sv = { "^autores$", "^autorez$", "^autoacceptres", "^autoacceptrez", "^acceptres$", "^acceptresurrect",
               "^autoresurrect", "^acceptrez" },
        kw = { "accepts? %a* ?res%f[%A]", "accepts? %a* ?rez", "accepts? %a* ?resurrect", "auto[%s%-]?res%f[%A]",
               "auto[%s%-]?rez", "auto[%s%-]?resurrect" },
    },
    {
        key = "release", kind = "auto", name = "Auto-release spirit on death",
        apis = { { "RepopMe" } },
        triggers = { "PLAYER_DEAD" }, hints = {},
        sv = { { p = "^autoreleasepvp$", ctx = { "leaplusdb" }, master = true }, "^autorelease", "^autorepop",
               "^releasespirit$", { p = "^battlegroundrelease$", ctx = { "naowhforever" } } },
        kw = { "auto[%s%-]?releases? %a* ?spirit", "releases? %a* ?spirit automatically", "auto[%s%-]?release in" },
    },
    {
        key = "roleCheck", kind = "auto", name = "Auto-confirm role check (LFG)",
        apis = { { "CompleteLFGRoleCheck" } },
        triggers = { "LFG_ROLE_CHECK_SHOW" }, hints = { "LFG_ROLE_CHECK_SHOW" },
        sv = { "^autorole", "^rolecheckauto", "^autoacceptrole", "^autoconfirmrole" },
        kw = { "role ?check", "auto[%s%-]?role" },
    },
    {
        key = "loot", kind = "auto", name = "Fast / auto loot",
        apis = { { "LootSlot" } }, lag = 1.5,
        triggers = { "LOOT_READY", "LOOT_OPENED" }, hints = { "LOOT_READY" },
        sv = { "^fastloot", "^fasterloot", "^speedyloot", "^quickloot", "^instantloot", "^speedloot", "^lootfast",
               "^autoquickloot$" },
        kw = { "auto[%s%-]?loot", "faste?r? ?loot", "ludicrous speed", "instant loot", "quick ?loot", "speedy ?loot" },
        -- (Gargul's "auto looting" hands out a raid's loot: lootCouncil)
        nkw = { "gdkp", "loot council" },
    },
    {
        key = "confirmBind", kind = "auto", name = "Auto-confirm bind on pickup (loot / roll)",
        apis = { { "ConfirmLootSlot" }, { "ConfirmLootRoll" }, { "ConfirmBindOnUse" }, { "EquipPendingItem" } },
        triggers = { "LOOT_BIND_CONFIRM", "CONFIRM_LOOT_ROLL", "USE_BIND_CONFIRM", "EQUIP_BIND_CONFIRM",
                     "EQUIP_BIND_TRADEABLE_CONFIRM" },
        hints = { "LOOT_BIND_CONFIRM", "CONFIRM_LOOT_ROLL" },
        sv = { "^autoconfirm$", "^confirmbop", "^autobop", "^autoconfirmbind", "^autoconfirmloot", "^confirmbind",
               "^skipbindconfirm", "^autoconfirmbop", "^confirmloot", "^noconfirmloot$",
               { p = "^lootbindconfirm$", ctx = { "naowhforever" } } },
        kw = { "auto[%s%-]?confirm", "confirms? %a* ?bind", "bind[%s%-]on[%s%-]pickup", "bop confirm", "confirms? bop" },
    },
    {
        key = "rolls", kind = "auto", name = "Auto-roll on loot (need / greed / pass)",
        apis = { { "RollOnLoot" } },
        triggers = { "START_LOOT_ROLL" }, hints = { "START_LOOT_ROLL" },
        sv = { "^autoroll", "^autogreed", "^autoneed", "^autopass" },
        kw = { "auto[%s%-]?roll", "auto[%s%-]?greed", "auto[%s%-]?pass", "auto[%s%-]?need" },
    },
    {
        key = "duel", kind = "auto", name = "Auto-decline duels",
        apis = { { "CancelDuel" } },
        triggers = { "DUEL_REQUESTED" }, hints = { "DUEL_REQUESTED" },
        sv = { "^declineduels?", "^autodeclineduels?", "^blockduels?", "^duelblock", "^noduels?$", "^rejectduels?",
               "^autocancelduel", "^noduelrequests?$", { p = "^declinerequests$", ctx = { "naowhforever" } } },
        kw = { "declines? %a* ?duels?", "blocks? %a* ?duels?", "duel decline", "auto[%s%-]?decline", "no duels?" },
    },
    {
        key = "guildDecline", kind = "auto", name = "Auto-decline guild invites / petitions",
        apis = { { "DeclineGuild" }, { "ClosePetition" } },
        triggers = { "GUILD_INVITE_REQUEST", "PETITION_SHOW" }, hints = { "GUILD_INVITE_REQUEST", "PETITION_SHOW" },
        sv = { "^declineguild", "^blockguild", "^autodeclineguild", "^guildinvitedecline", "^declinepetitions?",
               "^blockpetitions?", "^declinecharters?", "^blockcharters?" },
        kw = { "declines? %a* ?guild", "blocks? %a* ?guild", "guild invite block", "%f[%a]charters?%f[%A]",
               "%f[%a]petitions?%f[%A]" },
    },
    {
        key = "cinematic", kind = "auto", name = "Skip cinematics and cutscenes",
        apis = { { "StopCinematic" }, { "CinematicFrame_CancelCinematic" }, { "CancelScene" } },
        triggers = { "CINEMATIC_START", "PLAY_MOVIE" }, hints = { "CINEMATIC_START", "PLAY_MOVIE" },
        sv = { "^skipcinematics?", "^skipcutscenes?", "^skipmovies?", "^autoskipcinematics?", "^cinematicskip",
               "^skipscenes?", "^autoskipmovies?", "^cutsceneskip", "^autoskipcutscenes?", "^autocancelcinematics?$" },
        kw = { "skips? %a* ?cinematics?", "skips? %a* ?cutscenes?", "skips? %a* ?movies?", "cinematic skip" },
    },
    {
        key = "mail", kind = "auto", name = "Auto-collect mail",
        apis = { { "TakeInboxMoney" }, { "TakeInboxItem" }, { "AutoLootMailItem" } },
        triggers = { "MAIL_SHOW" }, hints = { "MAIL_SHOW" },
        sv = { "^automail", "^openallmail", "^autoopenmail", "^autocollect", "^collectmail", "^mailcollect",
               "^autotakemail", "^autolootmail", "^openall$" },
        kw = { "open all mail", "collects? %a* ?mail", "mail opener", "mail collector", "auto[%s%-]?open %a* ?mail" },
    },
    {
        key = "trainer", kind = "auto", name = "Auto-learn at the trainer",
        apis = { { "BuyTrainerService" } },
        triggers = { "TRAINER_SHOW" }, hints = { "TRAINER_SHOW" },
        sv = { "^autotrain", "^autolearn", "^trainall", "^learnall", "^autobuytraining", "^autobuyspells" },
        kw = { "auto[%s%-]?train", "learn all", "train all", "auto[%s%-]?learn" },
    },
    {
        key = "restock", kind = "auto", name = "Auto-buy from vendors (ammo, reagents)",
        apis = { { "BuyMerchantItem" } },
        triggers = { "MERCHANT_SHOW" }, hints = {},
        sv = { "^autobuy", "^restock$", "^autorestock", "^buyreagents?$", "^autoreagents?", "^buyammo", "^autoammo",
               "^restockreagents?", "^restockammo" },
        kw = { "restocks?", "auto[%s%-]?buy", "buys? %a* ?ammo", "buys? %a* ?reagents?", "reagent restock" },
    },
    {
        -- The browse list holds one search at a time and a full scan (ReplicateItems) is allowed once every 15 minutes
        -- for all addons together: two addons that scan when the auction house opens break each other's scan (and
        -- your own search). Only the first seconds after it opens count (cond "opening"): a scan or a search you
        -- start later is yours. The paging after the first query (RequestMoreBrowseResults) isn't hooked.
        key = "ahScan", kind = "auto", name = "Auto-scan the auction house (when it opens)",
        apis = { { "C_AuctionHouse.ReplicateItems", "QueryAuctionItems", cond = "opening" },
                 { "C_AuctionHouse.SendBrowseQuery", cond = "opening" } },
        triggers = { "AUCTION_HOUSE_SHOW" }, hints = {},
        -- (QuestTrackerPro's ahScanOwn: its own scan when you open the auction house, when it is the one picked)
        sv = { { p = "autoscan%d*$", ctx = AUCTION_CTX }, { p = "^scanonopen", ctx = AUCTION_CTX }, "^autoscanah",
               "^ahautoscan", "^autoahscan", "^scanahonopen", { p = "^ahscanown$", ctx = { "questtrackerpro" } } },
        kw = { "auto[%s%-]?scans? %a* ?auction", "scans? %a* ?auction house automatically",
               "automatically scans? %a* ?auction" },
    },
    {
        key = "dismount", kind = "auto", name = "Auto-dismount",
        apis = { { "Dismount" } },
        triggers = {}, hints = {},
        sv = { "^autodismount", "^dismount$", "^dismountonerror" },
        kw = { "auto[%s%-]?dismount", "dismounts? %a* ?automatically" },
    },
    {
        key = "taxi", kind = "auto", name = "Auto-fly at the flight master",
        apis = { { "TakeTaxiNode" } },
        triggers = { "TAXIMAP_OPENED" }, hints = {},
        sv = { "^autotaxi", "^autofly", "^autoflight" },
        kw = { "auto[%s%-]?fly", "auto[%s%-]?flight", "flies %a* ?automatically" },
    },
    {
        key = "gearSwap", kind = "auto", name = "Auto gear swap (e.g. mount trinket)",
        apis = { { "C_Item.EquipItemByName", "EquipItemByName" }, { "C_EquipmentSet.UseEquipmentSet" } },
        triggers = {}, hints = {},
        sv = { "^autoequip", "^autoswap", "^trinketswap", "^swaptrinkets?", "^autogear", "^swapgear", "^gearswap",
               "^mounttrinkets?", "^autotrinkets?", "^trinketswitch" },
        kw = { "trinket switcher", "trinket swap", "auto[%s%-]?equip", "gear swap", "swaps? %a* ?gear",
               "swaps? %a* ?trinkets?", "equipment manager", "gear switch" },
    },
    {
        -- A sort by itself: Monra UI: Bags the first time the bags open after login (no switch), Baganator with
        -- "Sort on open", NaowhForever_Bags with "Sort on Close". A sort button or key is yours. Two addons that sort
        -- when the same bags open show as done at the same moment. The Forever client sorts the bank with
        -- C_Container.SortBank.
        key = "bagSort", kind = "auto", name = "Auto-sort bags",
        apis = { { "C_Container.SortBags", "SortBags" }, { "C_Container.SortBank" },
                 { "C_Container.SortBankBags", "SortBankBags" } },
        opens = { "ToggleAllBags", "OpenAllBags", "ToggleBackpack", "OpenBackpack", "ToggleBag", "OpenBag" },
        triggers = { "BANKFRAME_OPENED" }, afterFight = true, hints = {},
        sv = { "^autosort", "^sortonopen", "^sortbagsonopen" },
        kw = { "sorts? %a* ?bags", "bag sort", "auto[%s%-]?sort", "sorting bags" },
    },
    {
        key = "autoDelete", kind = "auto", name = "Auto-delete items",
        apis = { { "DeleteCursorItem" } },
        triggers = {}, hints = {},
        sv = { "^autodelete", "^deletejunk", "^autodestroy", "^destroyjunk", "^deletegr[ae]y" },
        kw = { "auto[%s%-]?delete", "destroys? %a* ?junk", "deletes? %a* ?junk", "deletes? gr[ae]y", "auto[%s%-]?destroy" },
    },
    {
        key = "questShare", kind = "auto", name = "Auto-share quests with the party",
        apis = { { "QuestLogPushQuest" } },
        triggers = {}, hints = {},
        -- (PrivateFriendsList's shareQuests sends the quests in your log to the people on its list, not to the party)
        sv = { "^autoshare", { p = "^sharequests?$", nctx = { "privatefriendslist" } }, "^autopush",
               { p = "^questshare$", ctx = { "naowhforever" } } },
        kw = { "auto[%s%-]?share", "shares? quests? automatically", "auto[%s%-]?push" },
    },
    {
        -- The game keeps one tracking spell on at a time. Two addons that turn Find Herbs or Find Minerals on by
        -- themselves (TheSentenced every 15 s and after each fight, TrackByTarget after a fight) undo each other's
        -- choice, and the tracking you picked. Only a call that turns one of them on counts (cond "gatherTrack"). The
        -- game's own tracking menu is yours, and so is an addon's button you click (Mastercraft's "Turn on").
        key = "gatherTrack", kind = "auto", name = "Auto-enable Find Herbs / Find Minerals (minimap tracking)",
        apis = { { "C_Minimap.SetTracking", "SetTracking", cond = "gatherTrack" } },
        -- what an addon turns on after a new target, the end of a fight or a loading screen is its own doing
        triggers = { "PLAYER_TARGET_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }, hints = {},
        sv = { { p = "^gathertracking$", ctx = { "thesentenced" } },
               -- TrackByTarget after the fight: back to gathering ("before", "herbs", "minerals") or "keep"
               { p = "^after$", ctx = { "trackbytarget" }, off = { "keep" } },
               "^autogathertrack", "^autotrackgather", "^autofindherbs", "^autofindminerals" },
        kw = { "find herbs", "find minerals" },
    },

    ---------------------------------------------------------------- similar modules / windows
    { key = "bags", kind = "feature", name = "Bags and bank (own bag window)",
      kw = { "bags? and bank", "bag system", "bag window", "blizzard bags", "bag replacement", "bags & inventory",
             "bags and inventory", "bag addon", "combined bags?", "bags in categories", "inventory, bank" },
      nm = { "%f[%a]bags?$", "^bagnon", "^baganator", "^ark ?inventory", "^combuctor", "^one ?bag" },
      -- (Titan Panel's "Bag" shows the free slots on its bar)
      nkw = { "titan panel" },
      -- PetSkillScout's own inventory window, in place of the game's bags (its notes speak only of hunter pets);
      -- a bags module's switch (Naowh Forever's bags.enabled)
      sv = { { p = "^ownbags$", ctx = { "petskillscout" } }, { p = "^enabled$", ctx = { "/bags$" } } } },
    { key = "questTracker", kind = "feature", name = "Quest tracker",
      sv = { "^trackerenabled$", "^questtracker$", "^enabletracker$", "^questtrackerenabled$",
             { p = "^tracker$", ctx = { "quest" } } },
      kw = { "quest ?tracker", "objective tracker", "quests of your zone" } },
    -- watch = "plates": Plates.lua looks at the nameplates and records which addons put these marks on them
    { key = "questPlates", kind = "feature", name = "Quest marks on nameplates (icon, progress 7/8)", watch = "plates",
      sv = { { p = "^nameplatequest$", ctx = { "plumberdb" }, master = true },
             "^plateicons$", "^nameplatequest", "^platequest", "^questplates?", "^questmarks?$",
             { p = "^nameplates?$", ctx = { "quest" } }, { p = "^nameplateenabled$", ctx = { "quest" } },
             { p = "^questicons?$", ctx = { "plate" } },
             -- (not EllesmereUINameplates' showQuestObjectiveTypeIcon: one more small icon, the text shows without it;
             -- its questTextSlot = "none" is what hides the text)
             { p = "^showquest", ctx = { "plate" }, no = "objectivetype" },
             { p = "^questtextslot$", ctx = { "ellesmereuinameplates" }, off = { "none" } } },
      kw = { "quest icons? on %a* ?nameplates", "quest marks? on", "nameplate quest", "quest progress on %a* ?nameplates",
             "quest objectives? on %a* ?nameplates", "on enemy nameplates" } },
    { key = "plateIcons", kind = "feature", name = "Same icon twice over one unit (nameplates)", watch = "plates" },
    -- the unit's name written twice on its plate: two addons' copies, or one addon's over the game's own name still
    -- showing on a plate another addon restyled (Plates.lua, NameClash). A setting proves nothing here: no sv.
    { key = "plateNames", kind = "feature", name = "Name written twice over one unit (nameplates)", watch = "plates" },
    -- watch = "map": Map.lua looks at the open world map and the minimap and records two addons whose icons sit on the
    -- same spot at 2 or more places. A setting alone proves nothing here (weakSv): OneForAll's quest icons step back
    -- when Questie is loaded, and "icons on" says nothing about which ones.
    { key = "mapQuests", kind = "feature", name = "Quest marks on the map (givers, turn-ins, objectives)", watch = "map",
      weakSv = true,
      sv = { { p = "^enablemapicons$", ctx = { "questie" } }, { p = "^enableminimapicons$", ctx = { "questie" } },
             { p = "^mapquests$", ctx = { "oneforall" } }, { p = "^objectivemap$", ctx = { "questtrackerpro" } },
             { p = "^questgivers$", ctx = { "questtrackerpro" } } } },
    { key = "mapNodes", kind = "feature", name = "Herbs and ore on the map (world map, minimap)", watch = "map",
      weakSv = true,
      sv = { { p = "^showworldmap$", ctx = { "gathermate" } }, { p = "^showminimap$", ctx = { "gathermate" } },
             { p = "^worldmap$", ctx = { "gatherlite" } }, { p = "^minimap$", ctx = { "gatherlite" } },
             { p = "^mappinsworld$", ctx = { "thesentenced" } }, { p = "^mappinsmini$", ctx = { "thesentenced" } },
             { p = "^nodesminimap$", ctx = { "mastercraft" } }, { p = "^nodesworldmap$", ctx = { "mastercraft" } },
             { p = "^nodeswhen$", ctx = { "mastercraft" }, off = { "never" }, master = true },
             -- (QuestTrackerPro's gatherMinimap and gatherWorldMap are no switches: it sets them on at every load)
             { p = "^gathernodes$", ctx = { "questtrackerpro" }, master = true } } },
    -- OneForAll shows its own guild members and those who share through OpenMap; OpenMap shows them too
    { key = "mapGuild", kind = "feature", name = "Guild members and friends on the map (a dot where they stand)",
      watch = "map", weakSv = true,
      sv = { { p = "^guildmap$", ctx = { "oneforall" } }, { p = "^guild$", ctx = { "openmap" } },
             { p = "^friends$", ctx = { "openmap" } } } },
    -- QuestTrackerPro's objective dots are its own files, so they can't be told for quest marks: they land here when
    -- they sit on another addon's icon of its own (RareScanner's rare on a mob the quest needs), unless that addon
    -- is known for quest marks too (Questie): then both are quest marks (mapQuests). A dungeon's entrance marked by
    -- two addons (DungeonNav, ForeverDungeonJournal, LegacyForever) lands here; a quest mark on one doesn't count.
    { key = "mapIcons", kind = "feature", name = "Same spot marked twice on the map (other icons)", watch = "map",
      weakSv = true, sv = { { p = "^objectivemap$", ctx = { "questtrackerpro" } } } },
    -- watch = "tips": Tooltips.lua reads the tooltips of herbs and ore and records the addons that write the same
    -- number there (EllesmereUI gatherSkill, SkillUpForever gatherTooltip, Mastercraft tipNodes)
    { key = "nodeTips", kind = "feature", name = "Skill on herb and ore tooltips (Mining 245)", watch = "tips",
      -- loud: these names say "tooltip", which on other settings only tunes a feature
      sv = { "^gatherskill$", "^tipnodes$", "^nodeskilltips?$", { p = "^gathertooltips?$", loud = true },
             { p = "^nodetooltips?$", loud = true }, { p = "^tooltipnodes?$", loud = true },
             { p = "^tooltips?$", ctx = { "gather" }, nctx = { "minimap", "launcher", "broker", "ldb" }, loud = true } },
      kw = { "gathering skill in tooltips", "skill on %a* ?node tooltips", "skill a node needs", "node tooltips?" } },
    -- Tooltips.lua also reads item tooltips: two addons that each write a line of the same kind there (ITEM_LINES).
    -- seenOn: where its rows say it was seen.
    -- an auction price: Mastercraft "Auction house", GoldScout "GoldScout AH", TradeSkillMaster "Min Buyout",
    -- Auctionator "Auction", AuctionMaster "Market value", Cheap Upgrades "Lowest AH price"
    { key = "ahTips", kind = "feature", name = "Auction price on item tooltips", watch = "tips",
      seenOn = "on item tooltips",
      -- (TradeSkillMaster's AuctionDB is filled at login from TradeSkillMaster_AppHelper alone: without it, no
      -- price, and its tooltip writes nothing)
      needs = { TradeSkillMaster = "TradeSkillMaster_AppHelper" },
      sv = { { p = "^tipprice$", ctx = { "mastercraft" } }, { p = "^tooltip$", ctx = { "goldscout" }, loud = true },
             { p = "^auctiontooltips?$", loud = true }, { p = "^markettooltip$", ctx = { "auctionmaster" }, loud = true },
             { p = "^minbuyout$", ctx = { "moduletooltips" } }, { p = "^marketvalue$", ctx = { "moduletooltips" } },
             { p = "^tooltipprice$", ctx = { "cheapupgrades" }, loud = true }, All4OneTip(),
             { p = "^ahtooltip$", ctx = { "naowhforever" }, loud = true } },
      kw = { "auction %a* ?prices? %a* ?tooltips?", "auction house values? %a* ?tooltips?", "auction data in tooltips?" } },
    -- what a vendor pays (the game shows it too, as "Sell Price"): TradeSkillMaster "Vendor Sell Price", Mastercraft
    -- "Vendor", AuctionMaster "Vendor:", All4One "Vendor pays:"
    { key = "vendorTips", kind = "feature", name = "Vendor price on item tooltips", watch = "tips",
      seenOn = "on item tooltips",
      sv = { { p = "vendorselltooltip$", ctx = { "tradeskillmaster" }, loud = true, nonum = true },
             { p = "^tipvendor$", ctx = { "mastercraft" } }, All4OneTip() } },
    -- what you paid for it: TradeSkillMaster Accounting "Purchased", Mastercraft "Last paid"
    { key = "paidTips", kind = "feature", name = "What you paid, on item tooltips", watch = "tips",
      seenOn = "on item tooltips",
      sv = { { p = "^purchase$", ctx = { "moduletooltips" } }, { p = "^tipcost$", ctx = { "mastercraft" } } } },
    -- how many you have, on which character: Syndicator "Inventory  Total: 1", Altoholic "Total owned: 1" (its own
    -- switch, ShowTotalItemCount, next to ShowItemCount for the lines per character), MonraUIBags "Equipped: 1" (no
    -- switch: its tooltipExtraCounts has been gone since 0.2.1.10), Mastercraft, TradeSkillMaster's inventory lines
    { key = "ownedTips", kind = "feature", name = "How many you have, on item tooltips (bags, alts)", watch = "tips",
      seenOn = "on item tooltips",
      sv = { { p = "^showinventorytooltips$", ctx = { "syndicator" }, loud = true },
             { p = "^showitemcount$", ctx = { "altoholic" }, loud = true },
             { p = "^showtotalitemcount$", ctx = { "altoholic" }, loud = true },
             { p = "^ownedtooltip$", ctx = { "mastercraft" }, loud = true },
             { p = "inventorytooltipformat$", ctx = { "tradeskillmaster" }, loud = true, nonum = true },
             { p = "^altcounts$", ctx = { "naowhforever" } } },
      kw = { "item counts? %a* ?tooltips?", "inventory tooltips?" } },
    -- who makes it: Mastercraft "Crafted  Leatherworking", ItemTree "Made by Leatherworking" (the game's own
    -- "<Made by Name>" on a crafted item is not counted). Their switches also turn other lines off: hints only.
    { key = "craftTips", kind = "feature", name = "Who makes it, on item tooltips (profession)", watch = "tips",
      seenOn = "on item tooltips" },
    -- how good it is for your specs: OneForAll "BiS · Pre Raid", GearQuest "Rank #6 for your level"
    { key = "rankTips", kind = "feature", name = "Best in slot / spec rank on item tooltips", watch = "tips",
      seenOn = "on item tooltips",
      sv = { { p = "^bistip$", ctx = { "oneforall" } } } },
    -- items kept from selling, each addon with a list of its own: EllesmereUIBags "Protected: never sold or destroyed"
    -- (Ctrl-right-click), ItemTree's "Keep" tag (it sells what it tags "sell"; a tag can be set by hand). Seen when
    -- both mark one item. An item kept in one list can still be sold by the other addon's junk selling. No Turn off:
    -- switching a protection off would leave the items it guards to be sold; hints say where it is.
    { key = "protect", kind = "feature", name = "Items kept from selling (protect, keep tags)", watch = "tips",
      seenOn = "on item tooltips",
      kw = { "never sell", "item protection", "protected items" } },
    -- "SpellID 1234", "Item ID: 6948" under a spell, an aura or an item: EllesmereUI (on unless turned off), Naowh
    -- Forever's Tooltips card (tooltipDisplay, on by default, then one switch for each kind of ID), idTip (the whole
    -- addon)
    { key = "idTips", kind = "feature", name = "Spell and item IDs on tooltips", watch = "tips",
      seenOn = "on item and spell tooltips",
      sv = { "^showspellids?$", "^showitemids?$", { p = "^spellids?ontooltips?$", loud = true },
             { p = "^tooltipdisplay$", ctx = { "naowhforever" }, master = true, loud = true },
             { p = "^tooltipspellid$", ctx = { "naowhforever" }, loud = true },
             { p = "^tooltipitemid$", ctx = { "naowhforever" }, loud = true },
             { p = "^tooltipnpcid$", ctx = { "naowhforever" }, loud = true } },
      kw = { "ids? to %a* ?tooltips?", "ids? on %a* ?tooltips?", "ids? in %a* ?tooltips?", "tooltip ids?" },
      nm = { "^idtips?$", "^tooltip ?ids?$" } },
    { key = "dialog", kind = "feature", name = "NPC dialogue (dialogue window / keys)",
      kw = { "dialogue ui", "dialogue box", "dialog box", "talk window", "talk ?box", "talking head", "quest dialogue %a* ?window", "replaces? %a* ?quest dialogue",
             "npc dialogue", "immersion", "dialog ?key", "hit a key", "press a key" } },
    { key = "damageMeter", kind = "feature", name = "Damage meter",
      kw = { "damage ?meters?", "dps meters?", "recount", "details!", "skada" },
      nm = { "%f[%a]meters?$" },
      nkw = { "threat meters?" } },
    { key = "threat", kind = "feature", name = "Threat meter",
      sv = { { p = "^enabled$", ctx = { "/threatmeter$" } } },
      kw = { "threat meters?", "threat bars?", "threat display", "aggro meter", "threat tracking", "tiny ?threat" },
      nm = { "^threat ?classic", "^omen%f[%A]", "^omen$", "tiny ?threat" } },
    { key = "lootRolls", kind = "feature", name = "Loot roll window",
      sv = { { p = "^lootrolls$", ctx = { "naowhforever" } }, { p = "^lootrollbars$", ctx = { "naowhforever" } } },
      kw = { "loot rolls?", "roll window", "need ?/ ?greed", "group loot window" } },
    -- who in the raid gets an item, by a vote or a sale: RCLootCouncil, Gargul (GDKP, soft reserves), EllesmereUI
    -- Simple Loot Council. Two of them in one raid each ask and announce.
    { key = "lootCouncil", kind = "feature", name = "Loot council (votes, GDKP, soft reserves)",
      kw = { "loot council", "softres", "soft ?reserves?", "gdkp" } },
    { key = "worldMap", kind = "feature", name = "World map (replacement / extension)",
      kw = { "seamless world map", "world map,", "world ?map replacement", "map replacement", "magnify",
             "zone stitched", "enhancements for your maps", "map enhancements?", "better world map", "free[%s%-]zoom" },
      nm = { "^leatrix ?maps", "^mapster" } },
    -- what the fog hides on the world map: EllesmereUI Forever Essentials, Naowh Forever (on by default), MapUtils and
    -- Leatrix Maps (both on by default, saved), Mapster's FogClear (a module, on unless turned off)
    { key = "mapReveal", kind = "feature", name = "Unexplored areas on the world map",
      sv = { { p = "^worldmapreveal$", ctx = { "ellesmereuidb" } }, { p = "^mapunexplored$", ctx = { "naowhforever" } },
             "^revealmap$", "^showunexplored", "^revealunexplored", { p = "^fogclear$", ctx = { "mapster" } } },
      kw = { "unexplored areas?", "unexplored parts?", "reveals? the map", "reveals? the world ?map",
             "reveals? %a* ?unexplored", "map reveal", "fog of war", "removes? %a* ?fog" },
      nm = { "^mapster", "fog ?clear", "^reveal ?map", "^unexplored" } },
    -- watch = "map": an addon's text of x, y numbers on the world map's frame (Map.lua). TomTom (player and cursor),
    -- Questie (in the map's title) and OpenMap (its own bar), all three on by default; MapUtils, Leatrix Maps,
    -- EllesmereUI QoL, Mapster's Coords module. (The game's own coordinates, its worldMapShow...Coords settings, are
    -- not an addon's: OpenMap turns them off while its own show.)
    { key = "mapCoords", kind = "feature", name = "Coordinates on the world map", watch = "map",
      clashText = "On the world map at once %d×: %s",
      sv = { { p = "^mapcoords$", ctx = { "ellesmereuidb" } }, { p = "^playerenable$", ctx = { "/mapcoords" } },
             { p = "^cursorenable$", ctx = { "/mapcoords" } }, { p = "^mapcoordinatesenabled$", ctx = { "questie" } },
             { p = "^coordswidgetshown$", ctx = { "mauttab" } }, { p = "^showcoords$", ctx = { "leamapsdb" } },
             { p = "^coords$", ctx = { "mapster", "openmapdb" } }, "^worldmapcoord", "^showmapcoord" },
      kw = { "map coordinates", "coordinates on %a* ?%a* ?map", "cursor coordinates", "player coordinates",
             "coords on %a* ?%a* ?map" },
      nm = { "^mapster", "^map ?coords?$", "coordinates$" } },
    -- level ranges (and the fishing skill a zone needs) written on the world map: EllesmereUI, Naowh Forever, MapUtils,
    -- Leatrix Maps and OpenMap (on its hover label; the last three on by default)
    { key = "zoneLevels", kind = "feature", name = "Zone levels on the world map (and fishing skill)",
      sv = { "^zonelevels$", "^showzonelevels$", "^fishinglevels$", "^showfishinglevels$",
             { p = "^mapfishing$", ctx = { "naowhforever" } } },
      kw = { "zone levels?", "zone level ranges?", "level ranges? %a* ?%a* ?map", "fishing levels?",
             "fishing skill on %a* ?%a* ?map" } },
    -- the game's windows dressed by two addons: EllesmereUI Blizzard Skins+, Monra UI's "New look" modules, Controller
    -- Forever: Window Skins. watch = "screen": the same text drawn twice in one place on a game window (Skins.lua). A
    -- skin hides the game's text and draws its own; another skin that shows the game's text again leaves two (the
    -- mailbox's "Inbox" tab with EllesmereUI and Monra UI). (EllesmereUI's switches are per window, "reskinMail": no
    -- Turn off for all of them at once.)
    { key = "skins", kind = "feature", name = "Game windows restyled twice (skins)", watch = "screen",
      seenOn = "on game windows", clashText = "Text drawn twice %d×: %s",
      kw = { "blizzard skins?", "window skins?", "skins? %a* ?blizzard", "new look: ", "skins? for the game",
             "game's own windows", "windows? in [%w ]*'s look" },
      nkw = { "skinning" } },
    { key = "minimap", kind = "feature", name = "Minimap (look / replacement)",
      kw = { "new age minimap", "square minimap", "minimap replacement", "minimap skin", "minimap styling",
             "styled minimap", "sexymap" },
      nm = { "%f[%a]minimap$" } },
    { key = "minimapButtons", kind = "feature", name = "Minimap button collector",
      -- loud: "button" on other settings only tunes a feature
      sv = { { p = "^combineaddonbuttons$", loud = true }, { p = "^minimapbuttonbag$", loud = true },
             { p = "^collectminimapbuttons$", loud = true },
             { p = "^minimapbuttons$", ctx = { "naowhforever" }, loud = true } },
      kw = { "collects %a* ?minimap buttons", "combines? %a* ?minimap buttons", "minimap button bag",
             "minimap button collector", "button bag", "button collector", "button bin" },
      nm = { "^minimap ?button ?button", "^mbb$", "^minimap ?button ?bag", "^button ?bin" } },
    -- a bar of small readouts (clock, gold, bag space) fed by LibDataBroker: Titan Panel, EllesmereUI DataBars,
    -- Naowh Forever's Top Bar
    { key = "infoBar", kind = "feature", name = "Info bar (clock, gold, bag space…)",
      sv = { { p = "^enabled$", ctx = { "/topbar$" } } },
      kw = { "information bar", "info ?bar", "display bars to show", "data ?broker display", "titan panel" },
      nm = { "^chocolate ?bar", "^bazooka" } },
    -- an XP bar of an addon's own: Naowh Forever (on by default), EllesmereUI's action bars (shown unless "never"),
    -- Bartender4's status bar (XP and reputation, off by default), Dominos Progress (the whole addon)
    { key = "xpBar", kind = "feature", name = "XP bar",
      sv = { { p = "^xpbar$", ctx = { "naowhforever" } }, { p = "^barvisibility$", ctx = { "/xpbar" } },
             { p = "^enabled$", ctx = { "statustrackingbar" } }, "^showxpbar$", "^xpbarenabled$", "^enablexpbar$",
             "^experiencebar$" },
      kw = { "%f[%a]xp bar", "experience bar", "%f[%a]exp bar" },
      nm = { "^dominos ?progress", "xp ?bar$", "experience ?bar$" } },
    { key = "repBar", kind = "feature", name = "Reputation bar",
      sv = { { p = "^repbar$", ctx = { "naowhforever" } }, { p = "^barvisibility$", ctx = { "/repbar" } },
             { p = "^enabled$", ctx = { "statustrackingbar" } }, "^showrepbar$", "^repbarenabled$", "^enablerepbar$",
             "^reputationbar$" },
      kw = { "reputation bar", "%f[%a]rep bar" },
      nm = { "^dominos ?progress", "rep ?bar$", "reputation ?bar$" } },
    { key = "navigation", kind = "feature", name = "Navigation and waypoint arrow",
      kw = { "waypoints?", "navigation assistant", "line to your pin", "shortest path", "fastest way", "arrow to",
             "crazy ?arrow" },
      nm = { "^tom ?tom$" } },
    { key = "gathering", kind = "feature", name = "Gathering nodes (herbs, ore)",
      kw = { "%f[%a]herbs?%f[%A]", "%f[%a]ores?%f[%A]", "gathering %a* ?nodes?", "gathering history", "gathering helper", "gathering routes?",
             "gathering locations?", "gather ?mate", "gather ?lite", "mining nodes" },
      -- the minimap tracking by that name is gatherTrack's (TrackByTarget "goes back to Find Herbs or Find Minerals");
      -- a glow or sparkles on the herbs themselves is nodeGlow's
      nkw = { "find herbs", "find minerals", "sparkle", "glow as you approach" } },
    -- what makes herbs, ore and quest objects stand out in the world: Forever Loot Sparkles (and its Herbs & Ores),
    -- Lueur's glow
    { key = "nodeGlow", kind = "feature", name = "Glow or sparkles on herbs, ore and quest objects",
      sv = { { p = "^enabled$", ctx = { "/glimmer$" } } }, -- (Naowh Forever's Glimmer)
      -- (not Polestar's ground trail, "sparkles ahead of you along your route")
      kw = { "sparkle effect", "sparkles on", "loot sparkles?", "glow as you approach", "makes ore veins" } },
    { key = "rotation", kind = "feature", name = "Rotation helper (next spell hint)",
      kw = { "rotation", "priority helper", "sequencer", "one[%s%-]button dps", "one[%s%-]button macro", "next ability" } },
    { key = "auction", kind = "feature", name = "Auction house: selling and prices",
      sv = { { p = "^enabled$", ctx = { "/market$" } } }, -- (Naowh Forever's Market)
      kw = { "manage auctions", "auction house selling", "gold making", "price statistics", "auction house costs",
             "your auctions", "post auctions", "auction posting", "auctionator" } },
    { key = "dungeonJournal", kind = "feature", name = "Dungeon journal / boss loot",
      sv = { { p = "^enabled$", ctx = { "/journal$" } } }, -- (Naowh Forever's Dungeon Journal)
      kw = { "dungeon journal", "loot from the bosses", "bosses, loot", "boss, loot", "bosses and loot", "every dungeon",
             "dungeons, quests", "loot tables?", "atlas ?loot", "loot journal", "bosses drop" },
      nm = { "^dungeon ?journal$" },
      -- (not "Dungeons and raids": an option by that name is common, OpenMap's dungeon icons on the map)
      win = { "^dungeon[%s%-]?journal$", "^dungeons? ?& ?raids$", "^dungeon master$",
              "^atlas ?loot", "^boss loot$", "^loot tables?$" } },
    -- the map of a dungeon from the inside: DungeonNav, MapUtils' dungeon & raid maps, Atlas, and ForeverDungeonJournal's
    -- MAP tab (each dungeon's map with your position: its notes say only "journal", and a tab named "Map" is too
    -- common a heading to read)
    { key = "dungeonMaps", kind = "feature", name = "Dungeon maps (inside, with your position)",
      kw = { "maps of every dungeon", "dungeon ?&? ?raid maps", "dungeon maps", "instance maps", "atlas map" },
      nm = { "^forever ?dungeon ?journal$" },
      -- DungeonNav's button "Dungeon Maps Navigation"
      win = { "^dungeon maps", "^dungeon ?&? ?raid maps", "^instance maps" } },
    { key = "instanceTracker", kind = "feature", name = "Dungeon run tracker (time, bosses, lockouts)",
      sv = { "^runtracker$", "^instancetracker$", "^dungeontracker$" },
      kw = { "instance lockouts?", "instance tracker", "instances? per hour", "dungeon tracker", "run tracker",
             "dungeon runs?" },
      win = { "^dungeon tracker", "^instance tracker", "^nova instance tracker" } },
    -- win: a tab or page in the auction house that lists upgrades to buy (Cheap Upgrades' "Upgrades" tab, the
    -- "Cheap Upgrades" view of OneForAll's OFA tab)
    { key = "upgrades", kind = "feature", name = "Gear upgrades (compare, arrows)",
      -- (Naowh Forever's Stat Weights, off by default, and its upgrade marks; QuestTrackerPro's "QB Upgrades" tab in
      -- the auction house)
      sv = { { p = "^enabled$", ctx = { "/statweights$" }, master = true },
             { p = "^upgrademarks$", ctx = { "naowhforever" } }, { p = "^ahupgrades$", ctx = { "questtrackerpro" } } },
      kw = { "gear upgrades?", "find upgrades", "compare items", "upgrade tags", "marks upgrades", "upgrade arrows?",
             "item upgrades?", "best[%s%-]in[%s%-]slot", "best upgrades" },
      win = { { "^%a* ?upgrades$", where = "the auction house" } } },
    { key = "professions", kind = "feature", name = "Profession leveling / recipes",
      sv = { { p = "^enabled$", ctx = { "/professions$" } } }, -- (Naowh Forever's Professions)
      kw = { "to level %a* ?professions?", "levell?ing %a* ?professions?", "skill[%s%-]?ups?",
             "professions? window", "profession leveling", "recipes, reagents" } },
    { key = "levelingGuide", kind = "feature", name = "Leveling guide (steps, routes)",
      sv = { { p = "^enabled$", ctx = { "/journeys$" } } }, -- (Naowh Forever's Journeys)
      kw = { "levell?ing guides?", "levell?ing routes?", "guide addon", "questing guides?", "zygor", "guidelime",
             "tour ?guide" },
      nm = { "^rxp ?guides", "^rested ?xp", "^polestar", "^wow ?pro" },
      nkw = { "professions?" } },
    { key = "fishing", kind = "feature", name = "Fishing",
      kw = { "fishing helper", "fishing and", "double click fishing", "while fishing", "fishing hud", "fishing guide" },
      nm = { "%f[%a]fishing$" } },
    { key = "macros", kind = "feature", name = "Macro editor",
      kw = { "macro builder", "macro list", "macro editor", "macros? editor", "macro assist" } },
    { key = "layers", kind = "feature", name = "Layer switching",
      sv = { { p = "^layerswap$", ctx = { "naowhforever" } } }, -- (Naowh: accepts the layer swap prompt)
      kw = { "switch layers?", "layer swap", "layering", "%f[%a]layer you", "which layer", "layer hop", "change layers?" },
      nm = { "%f[%a]layer" } },
    { key = "friends", kind = "feature", name = "Friends list",
      kw = { "friends? list" } },
    { key = "whispers", kind = "feature", name = "Whispers (messenger window)",
      kw = { "instant messenger", "whisper alert", "whispers? window" } },
    { key = "chat", kind = "feature", name = "Chat (window improvements)",
      kw = { "chat enhancements", "chat frame", "chat window", "chat tabs", "chat focus", "chat addon" },
      nm = { "%f[%a]chat$", "^prat%f[%A]", "^prat$", "^chattynator" } },
    { key = "groupFinder", kind = "feature", name = "Group finder (LFG)",
      sv = { { p = "^enabled$", ctx = { "/groupfinder$" } } },
      kw = { "group finder", "premade group", "%f[%a]lfg%f[%A]", "looking for group" } },
    { key = "unitFrames", kind = "feature", name = "Unit frames",
      kw = { "unit ?frames" },
      nm = { "^better ?blizz ?frames" } },
    { key = "raidFrames", kind = "feature", name = "Party / raid frames",
      kw = { "raid frames", "party frames", "raid and party frames" },
      nm = { "^heal ?bot" } },
    -- (combat text over nameplates, ForeverCombatText, is no nameplate addon)
    { key = "nameplates", kind = "feature", name = "Nameplates",
      kw = { "name ?plates?" }, nkw = { "combat ?text" },
      nm = { "^platynator" } },
    { key = "actionBars", kind = "feature", name = "Action bars",
      kw = { "action ?bars? addon", "action ?bars? replacement", "replaces? %a* ?action ?bars", "action ?bars? mod" },
      nm = { "%f[%a]action ?bars?$", "^bartender", "^dominos" } },
    { key = "frameMover", kind = "feature", name = "Moving game windows (frame movers)",
      sv = { { p = "^movewindows$", ctx = { "naowhforever" } } },
      kw = { "move any", "frames? movea?ble", "windows? movea?ble", "move %a* ?blizzard", "frame mover",
             "move %a* ?frames?", "drag and drop %a* ?frames?" },
      nm = { "^blizz ?move", "^move ?any", "^mover$" } },
    { key = "cooldowns", kind = "feature", name = "Cooldowns (manager / timers)",
      kw = { "cooldown manager", "%f[%a]cdm%f[%A]", "cooldown tracker", "cooldown timers?", "omnicc" } },
    -- watch = "screen": Reminders.lua looks at the icons on screen for a buff you lack or a tracking that is off,
    -- shown by two addons at once (EllesmereUI's AuraBuff Reminders, Naowh Forever's Buff Reminders and Tracking
    -- Reminder). Naowh: auraBuffs.enabled (its master), personalBuffs (on by default), raidBuffs;
    -- professions.gatherReminder; trackingReminder.enabled (racial and class tracking, off by default).
    { key = "buffs", kind = "feature", name = "Buff reminders (a buff you lack, tracking off)", watch = "screen",
      sv = { { p = "^enabled$", ctx = { "/aurabuffs$" }, master = true },
             { p = "^personalbuffs$", ctx = { "/aurabuffs$" } },
             { p = "^raidbuffs$", ctx = { "/aurabuffs$" }, onOnly = true },
             { p = "^gatherreminder$", ctx = { "/professions$" }, onOnly = true },
             { p = "^enabled$", ctx = { "/trackingreminder$" } } },
      kw = { "buff reminders?", "raid buffs?", "consumables? reminders?", "missing buffs?", "tracking reminders?" } },
    -- a warning when your gear is about to break: EllesmereUI QoL (on unless turned off), Naowh Forever. loud: "warn"
    -- on other settings only tunes a feature.
    { key = "durability", kind = "feature", name = "Low durability warning",
      sv = { { p = "^repairwarning$", ctx = { "ellesmereui" }, loud = true },
             { p = "^durability$", ctx = { "naowhforever" } }, { p = "^durabilitywarning", loud = true },
             { p = "^lowdurability", loud = true }, { p = "^durabilityalert", loud = true },
             { p = "^warndurability", loud = true }, { p = "^repairreminder", loud = true } },
      kw = { "low durability", "durability warning", "durability alert", "repair warning", "repair reminder" } },
    { key = "flightTimer", kind = "feature", name = "Flight timer",
      sv = { "^showflighttimes?$", { p = "^flighttimer$", ctx = { "naowhforever" } } },
      kw = { "flight timer", "flight time" } },
    { key = "alts", kind = "feature", name = "Alts (data from all your characters)",
      sv = { { p = "^characters$", ctx = { "naowhforever" } } }, -- (Naowh's Characters window)
      kw = { "your alts", "%f[%a]alts%f[%A]", "all your characters", "across characters", "other characters" } },
    { key = "rares", kind = "feature", name = "Rare mob scanner",
      sv = { { p = "^rarealert$", ctx = { "naowhforever" } } },
      kw = { "rare npcs?", "rare ?scanner", "rare mobs?", "rare spawns?", "where rares" },
      nm = { "^silver ?dragon" } },
    { key = "bossMods", kind = "feature", name = "Boss mods (encounter alerts)",
      kw = { "boss ?mods?", "deadly boss", "bigwigs", "%f[%a]dbm%f[%A]", "encounter alerts?" } },
    { key = "mouselook", kind = "feature", name = "Mouselook / action camera",
      kw = { "mouselook", "action[%s%-]camera", "action cam", "combat mode" } },
    { key = "ammo", kind = "feature", name = "Ammo counter",
      kw = { "%f[%a]ammo", "munition" } },
    { key = "procs", kind = "feature", name = "Proc highlights",
      kw = { "spell activation", "proc glow", "glow buttons", "overlays? and glow", "proc alerts?",
             "lights up your action ?bars" } },
    { key = "trainerInfo", kind = "feature", name = "Trainer: what you can learn",
      sv = { { p = "^enabled$", ctx = { "/training$" } } }, -- (Naowh Forever's Training)
      kw = { "class[%s%-]trainer", "your trainer", "what'?s training", "available at your", "you can learn at",
             "what to train", "training planner" },
      win = { "^what'?s training%??$", "^what can i train%??$", "^what can i learn", "^class trainer %- ",
              "^trainer: next spells$", "^spells to learn$",
              -- What's Training? in the two-page spellbook
              { "^class spells$", where = "the spellbook" }, { "^more class spells$", where = "the spellbook" } } },
    -- a build planned ahead, followed level by level: Talents Forever, OneForAll, Naowh Forever's Training Planner
    { key = "talentPlanner", kind = "feature", name = "Talent planner (builds)",
      kw = { "talent plann", "talent builds?", "plan a build", "talent calculator", "calculator inside the game" } },
    { key = "hunterPets", kind = "feature", name = "Hunter pets (abilities, taming)",
      kw = { "pet skills?", "pet abilities", "hunter pets?", "tamed pets?", "pet ?skill" },
      win = { "^hunter pets$" } },
    { key = "libraryBooks", kind = "feature", name = "Library books (where they are, turn-ins)",
      sv = { { p = "^enabled$", ctx = { "/discovery$" } } }, -- (Naowh Forever's Discovery)
      kw = { "library books?" },
      win = { "^library books?$" } },
    { key = "guild", kind = "feature", name = "Guild hub",
      kw = { "your guild", "gildi", "guild hub", "guild center", "guild roster", "guild manager" } },
}

ns.catByKey = {}
for i, c in ipairs(ns.CATEGORIES) do
    c.order = i
    ns.catByKey[c.key] = c
end
