-- Addon Overlap: windows, tabs and buttons that do the same job (two "what can I learn" tabs on the spellbook, two
-- dungeon journals). An addon's window on screen is read for a heading that names a known feature (Categories.lua
-- `win`: "Class trainer - Hunter", "Dungeon Journal", "Library Books"), and so is the title of the tooltip of an
-- addon's button or tab ("Trainer: next spells"), in the game's tooltip or in one the addon made for itself. A match
-- counts as that addon seen showing the feature, like the nameplate marks (AddonOverlapDB.seen, kind "window"), and is
-- listed in the window. An addon's window made on UIParent but anchored to a game window (What's Training?'s page over
-- the spellbook) counts as in that game window.
-- Windows are read when they open (a look every 2 s out of combat) and again after a click inside them (another tab).
-- /overlap windows lists what the open windows show.
local _, ns = ...

local W = {}
ns.Windows = W

local issecret = issecretvalue or function() return false end
local TICK = 2          -- seconds between looks for windows that opened
local AFTER_CLICK = 0.3 -- a click can switch a window's page: read it again once the page is up
local MAX_NODES = 400   -- frames and texts read per window
local MAX_TEXT = 60     -- a heading, not a sentence
local MIN_FONT = 12     -- px: headings and titles, not small print
local MIN_W, MIN_H = 160, 100
local RECOUNT = 600     -- the same addon and feature count again after 10 minutes

-- the game's windows addons put pages, tabs or buttons into, and how to name them
local GAME_WINDOWS = {
    { "PlayerSpellsFrame", "the spellbook" }, { "SpellBookFrame", "the spellbook" },
    { "CharacterFrame", "the character window" }, { "WorldMapFrame", "the world map" },
    { "QuestLogFrame", "the quest log" }, { "FriendsFrame", "the friends list" },
    { "ClassTrainerFrame", "the trainer window" }, { "TradeSkillFrame", "the profession window" },
    { "MerchantFrame", "the vendor window" }, { "MailFrame", "the mailbox" },
    { "AuctionHouseFrame", "the auction house" }, { "AuctionFrame", "the auction house" },
    { "PVEFrame", "the group finder" }, { "LFGParentFrame", "the group finder" },
    { "GossipFrame", "the NPC window" }, { "CollectionsJournal", "the collections" },
    { "EncounterJournal", "the adventure guide" }, { "PlayerTalentFrame", "the talents" },
    { "TalentFrame", "the talents" },
}
W.GAME_WINDOWS = GAME_WINDOWS -- (Skins.lua)

local function Safe(obj, method, ...)
    local fn = type(obj) == "table" and obj[method]
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, obj, ...)
    if not ok or issecret(a) or issecret(b) then return nil end
    return a, b
end

local function List(obj, method)
    local fn = type(obj) == "table" and obj[method]
    if type(fn) ~= "function" then return {} end
    local t = { pcall(fn, obj) }
    if not t[1] then return {} end
    table.remove(t, 1)
    return t
end

-- frame -> "the spellbook", for the game's windows that exist now (some load later)
local function GameWindows()
    local map = {}
    for _, gw in ipairs(GAME_WINDOWS) do
        local f = _G[gw[1]]
        if type(f) == "table" then map[f] = gw[2] end
    end
    return map
end

-- the game window a frame or texture is part of ("the spellbook"); nil for none
local function InGame(f, games)
    for _ = 1, 12 do
        if type(f) ~= "table" or f == UIParent then return nil end
        if games[f] then return games[f] end
        f = Safe(f, "GetParent")
    end
end

-- the game window a frame is in, or hangs over: made on UIParent but anchored to a game window or a part of it
-- (What's Training?'s page sits on the spellbook, its tab next to the spellbook's tabs)
local function PlaceOf(f, games)
    local where = InGame(f, games)
    if where then return where end
    local n = Safe(f, "GetNumPoints")
    for i = 1, type(n) == "number" and math.min(n, 4) or 0 do
        local _, rel = Safe(f, "GetPoint", i)
        where = InGame(rel, games)
        if where then return where end
    end
end

------------------------------------------------------------------------------------------------ what it says
local patterns
local function Patterns()
    if patterns then return patterns end
    patterns = {}
    for _, cat in ipairs(ns.CATEGORIES) do
        for _, p in ipairs(cat.win or {}) do
            if type(p) == "table" then
                patterns[#patterns + 1] = { cat = cat, p = p[1], where = p.where }
            else
                patterns[#patterns + 1] = { cat = cat, p = p }
            end
        end
    end
    return patterns
end

-- "Class trainer - Hunter" -> the category it names, the text as shown, and true when the pattern counts only in
-- that game window. `where`: the game window the text is in or hangs over ("the spellbook").
local function Match(text, where)
    if type(text) ~= "string" or issecret(text) or #text > 300 then return nil end
    local plain = ns.strip(text):gsub("\226\128\153", "'"):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    if #plain < 4 or #plain > MAX_TEXT then return nil end
    local low = plain:lower()
    for _, w in ipairs(Patterns()) do
        if (not w.where or w.where == where) and low:find(w.p) then return w.cat, plain, w.where ~= nil end
    end
end
W.Match = Match -- (tests)

------------------------------------------------------------------------------------------------ whose it is
local ownerOf = setmetatable({}, { __mode = "k" })

-- a frame named after its addon: "WhatsTrainingFrame" -> WhatsTraining (when the game doesn't tell who made it)
local function ByName(name)
    local inv = ns.inventory
    if not inv or type(name) ~= "string" then return nil end
    local low, best = name:lower(), nil
    for _, a in ipairs(inv.list) do
        local n = a.name:lower()
        if #n >= 4 and low:sub(1, #n) == n and (not best or #n > #best) then best = n end
    end
    if best then
        for _, a in ipairs(inv.list) do
            if a.name:lower() == best then return a.name end
        end
    end
end
ns.AddonByName = ByName -- (Reminders.lua)

-- the addon that made a frame; nil for the game's own, this addon's, or one that can't be told. A tab LibAHTab made
-- in the auction house belongs to the addon whose page it opens (frameRef).
local function Owner(f)
    local c = ownerOf[f]
    if c == nil then
        local page = type(f) == "table" and rawget(f, "frameRef")
        if type(page) == "table" and page ~= f then c = Owner(page) or nil end
        if c == nil then c = ns.MadeBy and ns.MadeBy(f) end
        if c == nil then
            local name = Safe(f, "GetName")
            if type(name) == "string" then c = ByName(name) end
        end
        if c == nil then c = false end
        ownerOf[f] = c
    end
    return c or nil
end

------------------------------------------------------------------------------------------------ reading
-- What a window shows: found[catKey] = { cat = ..., text = "Class trainer - Hunter" }. `where`: the game window it is
-- in or hangs over.
local function Read(f, found, where)
    local queue, head, tail, n = { f }, 1, 1, 0
    while head <= tail and n < MAX_NODES do
        local fr = queue[head]
        queue[head] = nil
        head = head + 1
        n = n + 1
        for _, r in ipairs(List(fr, "GetRegions")) do
            n = n + 1
            if Safe(r, "GetObjectType") == "FontString" and Safe(r, "IsVisible") then
                local cat, text, scoped = Match((Safe(r, "GetText")), where)
                if cat and not found[cat.key] then
                    -- small print counts for a text that names the feature only in this game window (a tab)
                    local _, size = Safe(r, "GetFont")
                    if scoped or type(size) ~= "number" or size >= MIN_FONT then
                        found[cat.key] = { cat = cat, text = text }
                    end
                end
            end
        end
        for _, c in ipairs(List(fr, "GetChildren")) do
            if Safe(c, "IsVisible") then
                tail = tail + 1
                queue[tail] = c
            end
        end
    end
    return found
end

-- A game window: its own parts are looked through; a frame an addon put in it is read as that addon's.
local function WalkGame(win, where, out)
    local queue, head, tail, n = { { f = win, d = 0 } }, 1, 1, 0
    while head <= tail and n < MAX_NODES do
        local node = queue[head]
        queue[head] = nil
        head = head + 1
        for _, c in ipairs(List(node.f, "GetChildren")) do
            n = n + 1
            if Safe(c, "IsVisible") then
                local owner = Owner(c)
                if owner then
                    out[#out + 1] = { f = c, owner = owner, where = where }
                elseif node.d < 3 then
                    tail = tail + 1
                    queue[tail] = { f = c, d = node.d + 1 }
                end
            end
        end
    end
end

------------------------------------------------------------------------------------------------ recording
local counted = {} -- addon|category -> when it was last counted

-- One addon seen showing a feature. `sample` says where: 'window "Dungeon Journal"'.
local function Note(cat, addon, sample)
    local db = ns.db
    if not db or cat.watch then return end -- (nameplates and tooltips count their own way)
    local now = time()
    local k = addon .. "|" .. cat.key
    if counted[k] and now - counted[k] < RECOUNT then return end
    counted[k] = now
    local s = db.seen[cat.key] or {}
    db.seen[cat.key] = s
    s.addons = s.addons or {}
    local e = s.addons[addon]
    if not e then
        e = { auto = 0, manual = 0 }
        s.addons[addon] = e
    end
    e.auto = (e.auto or 0) + 1
    e.last, e.lastAuto = now, now
    e.api = sample
    e.kind = "window"
    -- two addons seen showing the same thing: say so once
    local names = {}
    for name, rec in pairs(s.addons) do
        if rec.kind == "window" and (rec.auto or 0) > 0 then names[#names + 1] = name end
    end
    local distinct = ns.DistinctAddons and ns.DistinctAddons(names) or names
    if #distinct >= 2 then
        local who = table.concat(distinct, " + ")
        ns.NotifyOnce("windows:" .. cat.key .. ":" .. who,
            ("%s: |cffff5555seen from %s|r. Details: /overlap"):format(cat.name, who), cat.key, distinct)
    end
    if ns.UI and ns.UI.OnData then ns.UI.OnData() end
end

local function Sample(where, text)
    if where then return ('in %s: "%s"'):format(where, text) end
    return ('window "%s"'):format(text)
end

------------------------------------------------------------------------------------------------ looking
local shownBefore = setmetatable({}, { __mode = "k" }) -- top-level windows open at the last look

-- The addon windows to read: those that opened since the last look, and `again` (the window clicked in).
-- With `all`, every open one (for /overlap windows).
local function Targets(again, all)
    local games, out, now = GameWindows(), {}, setmetatable({}, { __mode = "k" })
    for _, f in ipairs(List(UIParent, "GetChildren")) do
        if Safe(f, "IsVisible") then
            now[f] = true
            if all or not shownBefore[f] or f == again then
                if games[f] then
                    WalkGame(f, games[f], out)
                else
                    local w, h = Safe(f, "GetSize")
                    local owner = type(w) == "number" and type(h) == "number" and w >= MIN_W and h >= MIN_H and Owner(f)
                    if owner then out[#out + 1] = { f = f, owner = owner, where = PlaceOf(f, games) } end
                end
            end
        end
    end
    if not all then shownBefore = now end
    return out
end

function W.Look(again)
    if InCombatLockdown() or not ns.db or not ns.inventory then return end
    for _, t in ipairs(Targets(again)) do
        for _, v in pairs(Read(t.f, {}, t.where)) do
            Note(v.cat, t.owner, Sample(t.where, v.text))
        end
    end
end

-- the window a frame belongs to (its last parent under UIParent)
local function TopOf(f)
    for _ = 1, 40 do
        local p = Safe(f, "GetParent")
        if p == nil or p == UIParent then return f end
        f = p
    end
end

local pending
local function OnClick()
    if pending or InCombatLockdown() then return end
    local foci = GetMouseFoci and GetMouseFoci()
    local f = type(foci) == "table" and foci[1] or (GetMouseFocus and GetMouseFocus())
    local win = type(f) == "table" and f ~= WorldFrame and TopOf(f) or nil
    pending = true
    C_Timer.After(AFTER_CLICK, function()
        pending = nil
        pcall(W.Look, win)
    end)
end

local function Tick()
    pcall(W.Look)
    C_Timer.After(TICK, Tick)
end

-- A tooltip's title: its first line. A named tooltip has it as <name>TextLeft1; an unnamed one as its first text.
local function TipTitle(tip)
    local name = Safe(tip, "GetName")
    local fs = type(name) == "string" and _G[name .. "TextLeft1"]
    if type(fs) == "table" then return (Safe(fs, "GetText")) end
    for _, r in ipairs(List(tip, "GetRegions")) do
        if Safe(r, "GetObjectType") == "FontString" then
            local s = Safe(r, "GetText")
            if type(s) == "string" and s ~= "" then return s end
        end
    end
end

-- A broker launcher another addon shows (EllesmereUIDataBars' bar, a minimap button collector): the button is the
-- host's, the feature its tooltip names is the addon's that made the launcher ("DungeonJournal" is
-- ForeverDungeonJournal's, "What can I train?" WhatsTraining's). nil when no launcher has this text.
local function BrokerOwner(text)
    local LS = rawget(_G, "LibStub")
    if type(LS) ~= "table" or type(LS.GetLibrary) ~= "function" then return nil end
    local ok, ldb = pcall(LS.GetLibrary, LS, "LibDataBroker-1.1", true)
    if not ok or type(ldb) ~= "table" or type(ldb.DataObjectIterator) ~= "function" then return nil end
    local low = text:lower()
    local found
    pcall(function()
        for name, obj in ldb:DataObjectIterator() do
            if type(name) == "string" and type(obj) == "table" then
                local hit = name:lower() == low
                for _, k in ipairs({ "label", "text" }) do
                    local v = obj[k]
                    if type(v) == "string" and not issecret(v) and ns.strip(v):lower() == low then hit = true end
                end
                if hit then
                    local toc = obj.tocname
                    found = type(toc) == "string" and ns.inventory.byName[toc] and toc or ByName(name)
                        or ns.MapName(name)
                    if found then return end
                end
            end
        end
    end)
    return found
end

-- The tooltip of an addon's button or tab: its title names a feature ("Trainer: next spells"). The game's tooltip,
-- or one an addon made for itself (What's Training?'s "What can I train?" on its spellbook tab).
local lastTip
local recent = setmetatable({}, { __mode = "k" }) -- tooltip -> what it showed last: one shown again and again is read once
local function OnTip(tip)
    if InCombatLockdown() or not ns.db then return end
    local text = TipTitle(tip)
    if type(text) ~= "string" then return end
    local owner = Safe(tip, "GetOwner")
    if type(owner) ~= "table" or owner == UIParent or owner == WorldFrame then return end
    local last, now = recent[tip], GetTime()
    if last and last.owner == owner and last.text == text and now - last.t < 5 then return end
    recent[tip] = { owner = owner, text = text, t = now }
    local where = PlaceOf(owner, GameWindows())
    local cat, shown = Match(text, where)
    if not cat then return end
    -- the addon whose launcher it is, else the addon that made the button, else the addon whose code shows the
    -- tooltip (a tab of the game's own kind)
    local who = BrokerOwner(shown) or Owner(owner) or ns.CallerFromStack(debugstack(2, 20, 0) or "")
    if not who then return end
    lastTip = { who = who, text = shown, cat = cat, where = where }
    Note(cat, who, ('button%s: "%s"'):format(where and (" in " .. where) or "", shown))
end

-- What was recorded under older rules, checked under today's (once a session, after the first scan): a heading that
-- no longer names its feature ("Dungeons and raids"), or a button that is another addon's launcher, goes. Returns
-- the addons dropped, as "category|addon".
function W.Recheck()
    local gone = {}
    for _, cat in ipairs(ns.CATEGORIES) do
        local s = cat.win and ns.db.seen[cat.key]
        for name, rec in pairs(s and s.addons or {}) do
            local api = rec.api
            local text = rec.kind == "window" and type(api) == "string" and api:match('"(.*)"$')
            if type(api) == "string" and text then
                local where = api:match('^in (.-): "') or api:match('^button in (.-): "')
                local now = Match(text, where)
                local launcher = api:find("^button") and BrokerOwner(text)
                if now ~= cat or (launcher and launcher ~= name and not ns.Related(launcher, name)) then
                    s.addons[name] = nil
                    gone[#gone + 1] = cat.key .. "|" .. name
                end
            end
        end
    end
    return gone
end

do
    local ev = CreateFrame("Frame")
    pcall(ev.RegisterEvent, ev, "PLAYER_LOGIN")
    pcall(ev.RegisterEvent, ev, "GLOBAL_MOUSE_UP")
    ev:SetScript("OnEvent", function(_, e)
        if e == "GLOBAL_MOUSE_UP" then
            OnClick()
        elseif e == "PLAYER_LOGIN" then
            C_Timer.After(15, Tick) -- after the first scan: the windows open at login are read once
        end
    end)
    if GameTooltip and GameTooltip.HookScript then
        GameTooltip:HookScript("OnShow", function(self) pcall(OnTip, self) end)
    end
    -- the tooltips addons make for themselves share one table of methods with the game's: hook Show there.
    -- (GameTooltip itself is read by its OnShow above, which also sees it shown by the game's own code.)
    local mt = GameTooltip and getmetatable(GameTooltip)
    local methods = mt and mt.__index
    if type(methods) == "table" and type(methods.Show) == "function" then
        hooksecurefunc(methods, "Show", function(self)
            if self ~= GameTooltip then pcall(OnTip, self) end
        end)
    end
end

------------------------------------------------------------------------------------------------ /overlap windows
function W.Inspect()
    local list = Targets(nil, true)
    local shown, quiet = 0, 0
    for _, t in ipairs(list) do
        local found = Read(t.f, {}, t.where)
        local parts = {}
        for _, v in pairs(found) do parts[#parts + 1] = ('%s ("%s")'):format(v.cat.name, v.text) end
        if #parts > 0 then
            if shown == 0 then ns.Print("open windows that show a known feature:") end
            shown = shown + 1
            table.sort(parts)
            ns.Print(("  |cffffd200%s|r%s: %s"):format(t.owner, t.where and (" in " .. t.where) or "",
                table.concat(parts, ", ")))
        else
            quiet = quiet + 1
        end
    end
    if shown == 0 then
        ns.Print("no open window shows a feature this addon knows by its heading. Open one (a journal, a tab) "
            .. "and type |cffffffff/overlap windows|r again.")
    end
    if quiet > 0 then
        ns.Print(("  %d other addon %s open, with no known heading."):format(quiet,
            ns.Plural(quiet, "window", "windows")))
    end
    if lastTip then
        ns.Print(('  last button tooltip: |cffffd200%s|r%s: %s ("%s")'):format(lastTip.who,
            lastTip.where and (" in " .. lastTip.where) or "", lastTip.cat.name, lastTip.text))
    end
end
