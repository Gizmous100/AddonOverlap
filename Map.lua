-- Addon Overlap: the same place marked twice on the map. While the world map is open (a look every 2 s) and on the
-- minimap (every 3 s out of combat) it notes each addon's icons and where they sit on screen. Two addons (not one
-- package) whose icons sit on the same spot, at 2 or more places, are recorded like the nameplate marks
-- (AddonOverlapDB.seen), by what the icons are: quest marks (mapQuests), herbs and ore (mapNodes), guild members and
-- friends (mapGuild), anything else (mapIcons: a dungeon's entrance twice, a rare). A pin made by a library
-- (HereBeDragons) belongs to the addon whose icon is in it.
-- /overlap map lists what each addon shows on the open map (or the minimap) and the spots they share.
local _, ns = ...

local M = {}
ns.Map = M

local issecret = issecretvalue or function() return false end
local TICK_MAP, TICK_MINI = 2, 3
local MAX_NODES = 15000         -- frames and textures looked at per look (a stitched map has thousands of tiles)
local SAME_VIEW = 10            -- s: an unchanged world map view is looked at again only after this
local MIN_SIZE = 5              -- UI px: an icon, not a dot
local MAX_SIZE = 64             -- on the world map (zoomed in, pins grow)
local MAX_SIZE_MINI = 26        -- on the minimap: its buttons (31 px) are no pins
local NEAR = 0.5                -- two centres closer than half the smaller icon: the same spot
local MIN_PLACES = 2            -- one shared spot can be chance; two are a habit
local APART_MAP = 0.01          -- two places on one world map: 1% of it apart
local APART_YARDS = 15          -- two places seen on the minimap
local FORGET = 1800             -- the spots two addons shared are kept 30 minutes

-- words in an icon's file or atlas that make it a quest mark (Questie: Icons\available.blp, complete.blp, slay.blp;
-- the game's AvailableQuestIcon, ActiveQuestIcon; atlases QuestNormal, QuestTurnin...)
local QUEST_WORDS = { "quest", "available", "complete", "turnin", "turn_in", "objective", "exclam", "question",
    "bang", "slay", "pickup" }
-- a herb or ore (an item icon is a number: then both addons being gathering ones tells it)
local NODE_WORDS = { "herb", "mining", "mineral", "inv_ore", "_ore_", "deposit", "vein", "gathermate", "gatherlite" }
-- a player: a guild member or friend where they stand (OneForAll's guild dots use the game's PlayerPartyBlip)
local PEOPLE_WORDS = { "partyblip", "raidblip", "playerparty", "playerraid" }
-- a dungeon or raid entrance (the atlases Dungeon and Raid: DungeonNav, ForeverDungeonJournal, LegacyForever)
local DUNGEON_WORDS = { "dungeon", "%f[%a]raid%f[%A]" }
-- textures that are parts of a pin, not its icon
local PART_WORDS = { "white8", "border", "glow", "shadow", "highlight", "mask", "backdrop", "background", "blank",
    "ring", "circle", "arrow", "spark" }

------------------------------------------------------------------------------------------------ safe reads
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

local function HasWord(s, list)
    for i = 1, #list do
        if s:find(list[i], 1, true) then return true end
    end
    return false
end

local function Short(id)
    id = tostring(id)
    return id:match("([^/\\]+)$") or id
end

local function Num(...)
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) ~= "number" or issecret(v) or v ~= v then return false end
    end
    return true
end

------------------------------------------------------------------------------------------------ where, how big
local uiScale = 1

-- centre and size in UIParent's units (the same for the world map and the minimap, whatever their scale)
local function Box(obj, parent)
    local x, y = Safe(obj, "GetCenter")
    local w, h = Safe(obj, "GetSize")
    if not Num(x, y, w, h) then return nil end
    local es = Safe(obj, "GetEffectiveScale")
    if not Num(es) then es = Safe(parent, "GetEffectiveScale") end
    if not Num(es) then return nil end
    local k = es / uiScale
    return x * k, y * k, math.min(w, h) * k, math.max(w, h) * k
end

local function IconSized(lo, hi, maxSize)
    return lo and lo >= MIN_SIZE and hi <= maxSize and hi <= 1.6 * lo
end

-- a pin's look: the first icon-like texture of it or of its children
local function IconTexture(f, depth)
    local IconOf = ns.Plates and ns.Plates.IconOf
    if not IconOf then return nil end
    for _, r in ipairs(List(f, "GetRegions")) do
        if Safe(r, "GetObjectType") == "Texture" and Safe(r, "IsVisible") then
            local name, part = IconOf(r)
            if name and not HasWord(tostring(name):lower(), PART_WORDS) then return name, part end
        end
    end
    if depth < 2 then
        for _, c in ipairs(List(f, "GetChildren")) do
            local name, part = IconTexture(c, depth + 1)
            if name then return name, part end
        end
    end
end

------------------------------------------------------------------------------------------------ the icons
-- One icon per addon per spot: a pin made of a few textures is one.
local function AddIcon(out, owner, x, y, size, name, id)
    for _, o in ipairs(out) do
        if o.owner == owner and math.abs(o.x - x) <= NEAR * size and math.abs(o.y - y) <= NEAR * size then return end
    end
    out[#out + 1] = { owner = owner, x = x, y = y, size = size, name = name and tostring(name), id = id }
end

-- Every addon icon under `root` (the world map's canvas, the minimap). `keep(x, y)` says whether a spot counts (on the
-- minimap: inside it, not its buttons round the edge). With `all`, icons whose maker isn't known come as "?".
local function Collect(root, maxSize, keep, all)
    local out = {}
    local rootOwner = ns.MadeBy and ns.MadeBy(root)
    if rootOwner == nil then rootOwner = false end
    local stack = { { f = root, owner = rootOwner } }
    local n = 0
    while #stack > 0 and n < MAX_NODES do
        local node = table.remove(stack)
        local f = node.f
        n = n + 1
        -- textures right on a frame that is no addon's icon: a pin from the game's pool with an addon's template.
        -- (a region has its frame's scale; its size first: the map's tiles stop at the second question)
        local fk = Safe(f, "GetEffectiveScale")
        fk = (Num(fk) and fk or 1) / uiScale
        for _, r in ipairs(List(f, "GetRegions")) do
            n = n + 1
            local w, h = Safe(r, "GetSize")
            local lo, hi = Num(w, h) and math.min(w, h) * fk, Num(w, h) and math.max(w, h) * fk
            if IconSized(lo, hi, maxSize) and Safe(r, "GetObjectType") == "Texture" and Safe(r, "IsVisible")
                and (Safe(r, "GetAlpha") or 1) > 0.05 then
                local x, y = Safe(r, "GetCenter")
                if Num(x, y) then x, y = x * fk, y * fk else x = nil end
                if x and (not keep or keep(x, y)) then
                    local IconOf = ns.Plates and ns.Plates.IconOf
                    local name, id = IconOf and IconOf(r)
                    if name and not HasWord(tostring(name):lower(), PART_WORDS) then
                        local o = ns.MadeBy(r)
                        if o == nil and type(node.owner) ~= "string" then o = ns.OwnerOfLocation(tostring(name)) end
                        if o == nil then o = node.owner end
                        if type(o) == "string" then AddIcon(out, o, x, y, lo, name, id)
                        elseif all and o == nil then AddIcon(out, "?", x, y, lo, name, id) end
                    end
                end
            end
        end
        for _, c in ipairs(List(f, "GetChildren")) do
            n = n + 1
            local cname = Safe(c, "GetName")
            local button = type(cname) == "string" and (cname:find("^LibDBIcon") or cname:find("MinimapButton"))
            if not button and Safe(c, "IsVisible") and (Safe(c, "GetEffectiveAlpha") or 1) > 0.05
                and not Safe(c, "IsForbidden") then
                local own = ns.MadeBy(c)
                local owner = own
                if owner == nil then owner = node.owner end -- made by a library or not known: as its parent
                local x, y, lo, hi = Box(c, f)
                if type(owner) == "string" and own ~= nil and IconSized(lo, hi, maxSize) then
                    -- an addon's own small frame: one of its icons (what is under it is part of it)
                    if not keep or keep(x, y) then
                        local name, id = IconTexture(c, 0)
                        AddIcon(out, owner, x, y, lo, name, id)
                    end
                else
                    stack[#stack + 1] = { f = c, owner = owner }
                end
            end
        end
    end
    return out, n
end

------------------------------------------------------------------------------------------------ the spots shared
-- what an icon looks like: "people", "quest", "dungeon", "node", "other" (a name without those words) or "?" (only
-- a file number)
local function LookOf(icon)
    local name = (icon.name or ""):lower()
    if HasWord(name, PEOPLE_WORDS) then return "people" end
    if HasWord(name, QUEST_WORDS) then return "quest" end
    local base = name:match("([^/\\]+)$") or name -- (a file's own name: not "ForeverDungeonJournal" in its folder)
    for _, p in ipairs(DUNGEON_WORDS) do
        if base:find(p) then return "dungeon" end
    end
    if HasWord(name, NODE_WORDS) then return "node" end
    if name == "" or name:find("^%-?%d+$") then return "?" end -- (an addon's own file: a negative number)
    return "other"
end

-- What an addon is known to put on a map, from its description or its settings: "quest" (quest marks), "node"
-- (herbs and ore), "rare" (rare mobs), "dungeon" (dungeon and raid entrances: a journal or maps of dungeons).
local KNOWN = { quest = { "mapQuests", "questPlates", "questTracker" },
    node = { "mapNodes", "nodeTips", "gathering", "gatherTrack" }, rare = { "rares" },
    dungeon = { "dungeonJournal", "dungeonMaps" } }
local function Known(a, kind)
    local set = ns.settings and ns.settings[a.name]
    for _, c in ipairs(KNOWN[kind]) do
        if (a.meta and a.meta[c]) or (set and set[c]) then return true end
    end
    return false
end

-- An icon known only by its file ("?") can be a quest mark (a herb), unless its addon is known for other things on a
-- map and not for that: RareScanner's rare on a quest giver, GatherMate2's treasure on a quest object are two things.
local function MayBe(a, kind)
    if not a or Known(a, kind) then return true end
    for k in pairs(KNOWN) do
        if k ~= kind and Known(a, k) then return false end
    end
    return true
end

-- The category of two icons on one spot, nil when they aren't the same thing twice: a waypoint (TomTom, a path)
-- sits on a quest giver or a herb on purpose; a quest mark next to a herb is two things in one place, and so is a
-- guild member standing on one, or a quest mark on a dungeon's entrance (Questie's for a quest inside on DungeonNav's
-- entrance). Two entrances on one spot are the same thing twice (mapIcons).
local function KindOf(a, b)
    local inv = ns.inventory
    local A, B = inv and inv.byName[a.owner], inv and inv.byName[b.owner]
    if (A and A.meta and A.meta.navigation) or (B and B.meta and B.meta.navigation) then return nil end
    local la, lb = LookOf(a), LookOf(b)
    if la == "people" or lb == "people" then
        if (la == "people" or la == "?") and (lb == "people" or lb == "?") then return "mapGuild" end
        return nil
    end
    if la == "quest" or lb == "quest" then
        if (la == "quest" or (la == "?" and MayBe(A, "quest"))) and (lb == "quest" or (lb == "?" and MayBe(B, "quest"))) then
            return "mapQuests"
        end
        return nil
    end
    if la == "dungeon" or lb == "dungeon" then
        if (la == "dungeon" or (la == "?" and MayBe(A, "dungeon")))
            and (lb == "dungeon" or (lb == "?" and MayBe(B, "dungeon"))) then
            return "mapIcons"
        end
        return nil
    end
    local gatherers = A and B and A.meta and B.meta and A.meta.gathering and B.meta.gathering
    if la == "node" or lb == "node" or gatherers then
        if la == "other" or lb == "other" then
            if not gatherers then return nil end
        end
        if not gatherers and ((la == "?" and not MayBe(A, "node")) or (lb == "?" and not MayBe(B, "node"))) then
            return nil
        end
        return "mapNodes"
    end
    -- two icons known only by their files, of two addons known for quest marks (QuestTrackerPro's objective dots,
    -- Questie's own icons): quest marks twice, not other icons
    if la == "?" and lb == "?" and A and B and Known(A, "quest") and Known(B, "quest") then return "mapQuests" end
    return "mapIcons"
end
M.KindOf = KindOf -- (tests)

-- What was recorded under older rules, checked under today's (once a session, after the first scan): a quest mark or
-- herb recorded for an icon known only by its file, from an addon now known for something else, goes. Returns the
-- addons dropped, as "category|addon".
function M.Recheck()
    local db, inv, gone = ns.db, ns.inventory, {}
    for catKey, kind in pairs({ mapQuests = "quest", mapNodes = "node" }) do
        local s = db.seen[catKey]
        for name, rec in pairs(s and s.addons or {}) do
            local icon = type(rec.api) == "string" and rec.api:match("icon (.+)$")
            if icon and LookOf({ name = icon }) == "?" and not MayBe(inv.byName[name], kind) then
                s.addons[name] = nil
                gone[#gone + 1] = catKey .. "|" .. name
            end
        end
    end
    return gone
end

-- Icons of two addons (not one package) on the same spot: list of { a, b, kind } (a.owner < b.owner)
local function Shared(icons)
    local cell, grid = 24, {}
    local function key(cx, cy) return cx .. ":" .. cy end
    for _, o in ipairs(icons) do
        local cx, cy = math.floor(o.x / cell), math.floor(o.y / cell)
        local k = key(cx, cy)
        grid[k] = grid[k] or {}
        table.insert(grid[k], o)
    end
    local out, used = {}, {}
    for _, a in ipairs(icons) do
        local cx, cy = math.floor(a.x / cell), math.floor(a.y / cell)
        for dx = -1, 1 do
            for dy = -1, 1 do
                for _, b in ipairs(grid[key(cx + dx, cy + dy)] or {}) do
                    if b ~= a and a.owner < b.owner and not used[a] and not used[b] then
                        local near = NEAR * math.min(a.size, b.size)
                        if math.abs(a.x - b.x) <= near and math.abs(a.y - b.y) <= near
                            and not ns.Related(a.owner, b.owner) then
                            local kind = KindOf(a, b)
                            if kind then
                                used[a], used[b] = true, true
                                out[#out + 1] = { a = a, b = b, kind = kind }
                            end
                        end
                    end
                end
            end
        end
    end
    return out
end

------------------------------------------------------------------------------------------------ recording
local places = {} -- kind|addon|addon -> { { where, x, y, at }, ... }

local function Remember(pk, where, px, py, apart)
    local now = GetTime()
    local list = places[pk] or {}
    places[pk] = list
    for i = #list, 1, -1 do
        if now - list[i].at > FORGET then table.remove(list, i) end
    end
    for _, p in ipairs(list) do
        if p.where == where and math.abs(p.x - px) < apart and math.abs(p.y - py) < apart then
            p.at = now
            return #list
        end
    end
    list[#list + 1] = { where = where, x = px, y = py, at = now }
    return #list
end

-- `place(icon)` gives where an icon is in the world (a map and its x / y, or yards), nil when it can't be told:
-- then only spots shared in this one look count.
local function Note(pairsFound, label, subject, place, apart, source)
    local byPair = {}
    for _, p in ipairs(pairsFound) do
        local pk = source .. "|" .. p.kind .. "|" .. p.a.owner .. "|" .. p.b.owner
        local e = byPair[pk]
        if not e then
            e = { kind = p.kind, a = p.a, b = p.b, here = 0, total = 0 }
            byPair[pk] = e
        end
        e.here = e.here + 1
        local where, px, py = place(p.a)
        if where then e.total = Remember(pk, where, px, py, apart) end
    end
    for pk, e in pairs(byPair) do
        local n = math.max(e.here, e.total)
        if n >= MIN_PLACES then
            local samples = { [e.a.owner] = "icon " .. Short(e.a.name or "?"),
                [e.b.owner] = "icon " .. Short(e.b.name or "?") }
            ns.RecordSighting(e.kind, { e.a.owner, e.b.owner }, samples, ("%s, %d spots"):format(label, n),
                pk, subject)
        end
    end
end

------------------------------------------------------------------------------------------------ the world map
local function Canvas()
    local wm = _G.WorldMapFrame
    if type(wm) ~= "table" or not Safe(wm, "IsVisible") then return nil end
    local sc = rawget(wm, "ScrollContainer")
    local canvas = type(sc) == "table" and rawget(sc, "Child")
    if type(canvas) ~= "table" then canvas = Safe(wm, "GetCanvas") end
    if type(canvas) ~= "table" then return nil end
    return canvas, wm
end

local function MapName(id)
    local info = id and C_Map and C_Map.GetMapInfo and select(2, pcall(C_Map.GetMapInfo, id))
    return type(info) == "table" and type(info.name) == "string" and info.name or "the world map"
end

local lastView, lastViewAt

local function LookWorldMap(all, quick)
    local canvas, wm = Canvas()
    if not canvas then return nil end
    local mapID = Safe(wm, "GetMapID")
    local cx, cy, clo = Box(canvas)
    if quick then
        local view = ("%s:%d:%d:%d"):format(tostring(mapID), math.floor((clo or 0) + 0.5), math.floor((cx or 0) + 0.5),
            math.floor((cy or 0) + 0.5))
        if view == lastView and GetTime() - lastViewAt < SAME_VIEW then return nil end
        lastView, lastViewAt = view, GetTime()
    end
    local icons, looked = Collect(canvas, MAX_SIZE, nil, all)
    local cw, ch = Safe(canvas, "GetSize")
    local k = (Safe(canvas, "GetEffectiveScale") or 1) / uiScale
    local function place(icon)
        if not (Num(cx, cy, cw, ch) and clo and cw > 0 and ch > 0) then return nil end
        return mapID or "map", (icon.x - cx) / (cw * k), (icon.y - cy) / (ch * k)
    end
    return icons, place, MapName(mapID), looked
end

------------------------------------------------------------------------------------------------ the minimap
local function LookMinimap(all)
    local mm = _G.Minimap
    if type(mm) ~= "table" or not Safe(mm, "IsVisible") then return nil end
    local mx, my, mlo = Box(mm)
    if not mx then return nil end
    local square = type(GetMinimapShape) == "function" and select(2, pcall(GetMinimapShape)) == "SQUARE"
    local r = mlo / 2
    local function keep(x, y)
        local dx, dy = x - mx, y - my
        if square then return math.abs(dx) <= 0.9 * r and math.abs(dy) <= 0.9 * r end
        return dx * dx + dy * dy <= (0.85 * r) ^ 2
    end
    local icons, looked = Collect(mm, MAX_SIZE_MINI, keep, all)
    -- in the world: your position plus the icon's distance from the minimap's middle, in yards
    local radius = Safe(mm, "GetViewRadius")
    local ok, py, px, _, inst = pcall(UnitPosition, "player")
    local rotate = GetCVar and select(2, pcall(GetCVar, "rotateMinimap")) == "1"
    local facing = rotate and GetPlayerFacing and select(2, pcall(GetPlayerFacing)) or 0
    local function place(icon)
        if not (ok and Num(py, px, radius, facing) and r > 0) then return nil end
        local ypp = radius / r
        local dx, dy = (icon.x - mx) * ypp, (icon.y - my) * ypp
        local east = dx * math.cos(facing) - dy * math.sin(facing)
        local north = dx * math.sin(facing) + dy * math.cos(facing)
        return "i" .. tostring(inst), px + north, py - east
    end
    return icons, place, looked
end

------------------------------------------------------------------------------------------------ coordinates
-- Coordinates on the world map: an addon's text on the map's frame (its border, title bar and overlays, not the map
-- itself) that is one or two pairs of numbers from 0 to 100 among words: "45.2, 33.8", EllesmereUI's "P: 45, 33",
-- "Cursor: 12.3, 45.6", TomTom's "Elwynn Forest: 45.20, 33.80". Each addon seen showing them is recorded (mapCoords),
-- two at once as shown twice. Text an addon writes into the game's own title (Questie) is the game's text here: its
-- setting tells.
local MAX_COORD_NODES = 4000
local COORDS_EVERY = 6 -- s between two looks while the map stays open

local function Pct(s)
    local v = tonumber(s)
    return v ~= nil and v >= 0 and v <= 100
end

local PAIR = "%d+%.?%d*%s*,%s*%d+%.?%d*"

local function IsCoords(text)
    if type(text) ~= "string" or #text > 60 then return false end
    local t = ns.strip(text):gsub("[^%d%.,]", " ")
    local n = 0
    for x, y in t:gmatch("(%d+%.?%d*)%s*,%s*(%d+%.?%d*)") do
        if not (Pct(x) and Pct(y)) then return false end
        n = n + 1
    end
    if n < 1 or n > 2 then return false end
    -- no other number in it (not "3, 5 of 10")
    return not (t:gsub(PAIR, "")):find("%d")
end
M.IsCoords = IsCoords -- (tests)

-- addon -> its coordinates text, on the open world map's frame; and the addons in the order found
local function CoordTexts(wm, canvas)
    local texts, order = {}, {}
    local rootOwner = ns.MadeBy(wm)
    local stack = { { f = wm, owner = rootOwner == nil and false or rootOwner } }
    local n = 0
    while #stack > 0 and n < MAX_COORD_NODES do
        local node = table.remove(stack)
        local f = node.f
        n = n + 1
        for _, r in ipairs(List(f, "GetRegions")) do
            n = n + 1
            if Safe(r, "GetObjectType") == "FontString" and Safe(r, "IsVisible") then
                local text = Safe(r, "GetText")
                if type(text) == "string" and text ~= "" and IsCoords(text) then
                    local o = ns.MadeBy(r)
                    if o == nil then o = node.owner end
                    if type(o) == "string" and not texts[o] then
                        texts[o] = ns.strip(text)
                        order[#order + 1] = o
                    end
                end
            end
        end
        for _, c in ipairs(List(f, "GetChildren")) do
            n = n + 1
            if c ~= canvas and Safe(c, "IsVisible") and not Safe(c, "IsForbidden") then
                local own = ns.MadeBy(c)
                if own == nil then own = node.owner end
                stack[#stack + 1] = { f = c, owner = own }
            end
        end
    end
    table.sort(order)
    return order, texts
end

local coordsAt = -COORDS_EVERY

local function LookCoords()
    if GetTime() - coordsAt < COORDS_EVERY then return end
    local canvas, wm = Canvas()
    if not wm then return end
    coordsAt = GetTime()
    local owners, texts = CoordTexts(wm, canvas)
    if #owners == 0 then return end
    local name = MapName(Safe(wm, "GetMapID"))
    ns.RecordSighting("mapCoords", owners, texts, name, "coords:" .. table.concat(owners, "+"), "the world map")
end

------------------------------------------------------------------------------------------------ the looks
function M.Look()
    if not ns.inventory or not ns.RecordSighting then return end
    uiScale = (UIParent and Safe(UIParent, "GetEffectiveScale")) or 1
    if ns.catByKey and ns.catByKey.mapCoords then LookCoords() end
    local icons, place, name = LookWorldMap(false, true)
    if icons then
        Note(Shared(icons), name, "the world map (" .. name .. ")", place, APART_MAP, "map")
    end
end

function M.LookMinimap()
    if not ns.inventory or not ns.RecordSighting then return end
    uiScale = (UIParent and Safe(UIParent, "GetEffectiveScale")) or 1
    local icons, place = LookMinimap()
    if icons then Note(Shared(icons), "the minimap", "the minimap", place, APART_YARDS, "mini") end
end

local accMap, accMini = 0, 0
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, dt)
    accMap, accMini = accMap + dt, accMini + dt
    if accMap < TICK_MAP and accMini < TICK_MINI then return end
    if not ns.db or ns.db.opts.map == false or InCombatLockdown() then
        accMap, accMini = 0, 0
        return
    end
    if accMap >= TICK_MAP then
        accMap = 0
        pcall(M.Look)
    end
    if accMini >= TICK_MINI then
        accMini = 0
        pcall(M.LookMinimap)
    end
end)

------------------------------------------------------------------------------------------------ /overlap map
-- What each addon shows on the open world map (or else on the minimap), and the spots two of them share.
function M.Inspect()
    uiScale = (UIParent and Safe(UIParent, "GetEffectiveScale")) or 1
    local icons, _, name, looked = LookWorldMap(true)
    local where = name and ("the world map (" .. name .. ")")
    if not icons then
        icons, _, looked = LookMinimap(true)
        where = "the minimap"
    end
    if not icons then
        ns.Print("open the world map (or show the minimap), then type |cffffffff/overlap map|r again.")
        return
    end
    ns.Print(("on |cffffffff%s|r (%d frames and textures looked at):"):format(where, looked or 0))
    local by, names = {}, {}
    for _, o in ipairs(icons) do
        if not by[o.owner] then
            by[o.owner] = { n = 0, looks = {} }
            names[#names + 1] = o.owner
        end
        local e = by[o.owner]
        e.n = e.n + 1
        local s = Short(o.name or "?")
        if not e.looks[s] then
            e.looks[s] = true
            e.looks[#e.looks + 1] = s
        end
    end
    table.sort(names)
    if #names == 0 then ns.Print("  no addon icons found.") end
    for _, o in ipairs(names) do
        local e = by[o]
        ns.Print(("  |cffffd200%s|r: %d %s (%s)"):format(o == "?" and "? (maker not known)" or o, e.n,
            ns.Plural(e.n, "icon", "icons"),
            table.concat(e.looks, ", ", 1, math.min(#e.looks, 4)) .. (#e.looks > 4 and ", …" or "")))
    end
    local shared = {}
    for _, p in ipairs(Shared(icons)) do
        if p.a.owner ~= "?" and p.b.owner ~= "?" then
            local k = p.a.owner .. " + " .. p.b.owner
            if not shared[k] then
                shared[k] = { n = 0, kind = p.kind, a = Short(p.a.name or "?"), b = Short(p.b.name or "?") }
                shared[#shared + 1] = k
            end
            shared[k].n = shared[k].n + 1
        end
    end
    for _, k in ipairs(shared) do
        local s = shared[k]
        ns.Print(("  |cffff7070%s|r: %d shared %s (%s / %s) — %s"):format(k, s.n, ns.Plural(s.n, "spot", "spots"),
            s.a, s.b, ns.catByKey[s.kind] and ns.catByKey[s.kind].name or s.kind))
    end
    if #shared == 0 and #names > 0 then ns.Print("  no spot marked by two addons here.") end
    local canvas, wm = Canvas()
    if wm then
        local owners, texts = CoordTexts(wm, canvas)
        for _, o in ipairs(owners) do
            ns.Print(("  |cffffd200%s|r: coordinates \"%s\""):format(o, texts[o]))
        end
        if #owners >= 2 then ns.Print("  |cffff7070coordinates shown twice|r: " .. table.concat(owners, " + ")) end
    end
end
