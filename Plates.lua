-- Addon Overlap: the same mark twice over one unit. Every 1.5 s out of combat it looks at the nameplates: which
-- addon made each frame, texture and text on them (the file it was created in) and which of them are quest marks:
-- a progress text like "7/8" or a quest icon. Two addons showing a quest mark over the same unit, or the very same
-- icon, are recorded like the automatic actions (AddonOverlapDB.seen) and listed in the window.
-- /overlap plates lists what each addon put over your target, to check it by eye.
local _, ns = ...

local P = {}
ns.Plates = P

local issecret = issecretvalue or function() return false end
local INTERVAL = 1.5
local MAX_NODES = 250 -- frames + textures + texts looked at on one plate
local RECOUNT = 300   -- the same unit counts again after 5 minutes

-- words in a texture's file or atlas that make an icon a quest mark (QuestTrackerPro: BankerGossipIcon,
-- PortraitQuestBadge; OneForAll: Crosshair_Attack_32 / Crosshair_pickup_32; Questie: its Icons folder)
local QUEST_WORDS = { "quest", "objective", "loot", "pickup", "attack", "banker", "badge", "slay", "kill",
    "crosshair", "interact", "treasure" }
-- textures that are parts of a frame, not icons
local PART_WORDS = { "white8", "statusbar", "border", "glow", "shadow", "highlight", "mask", "backdrop", "spark",
    "flash", "tooltip", "background", "blank", "empty", "gradient", "solid", "edge" }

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

------------------------------------------------------------------------------------------------ which icon
-- WoW Forever gives a texture's file as a number (its file ID) and no atlas name, so "PortraitQuestBadge"
-- (QuestTrackerPro) or "Crosshair_Quest_64" (EllesmereUI) can't be read off an icon. The icons addons use as quest
-- marks, and the plain fills of frames, are set once on hidden textures: what the client gives back for each is then
-- known. An atlas is a part of a bigger file: it is known by the file and that part.
local KNOWN_ATLASES = { "Crosshair_Quest_64", "Crosshair_Quest_32", "Crosshair_Attack_32", "Crosshair_Attack_64",
    "Crosshair_pickup_32", "Crosshair_pickup_64", "Crosshair_Interact_32", "Crosshair_Questturnin_32", "QuestNormal",
    "QuestDaily", "QuestTurnin", "QuestRepeatableTurnin", "QuestLegendary", "SmallQuestBang", "QuestObjective" }
local KNOWN_FILES = { "Interface\\TargetingFrame\\PortraitQuestBadge", "Interface\\GossipFrame\\BankerGossipIcon",
    "Interface\\GossipFrame\\AvailableQuestIcon", "Interface\\GossipFrame\\ActiveQuestIcon",
    "Interface\\GossipFrame\\IncompleteQuestIcon", "Interface\\GossipFrame\\DailyQuestIcon",
    "Interface\\GossipFrame\\DailyActiveQuestIcon", "Interface\\Cursor\\Attack", "Interface\\Cursor\\Pickup",
    "Interface\\Cursor\\Quest", "Interface\\Cursor\\QuestRepeatable", "Interface\\Cursor\\QuestTurnIn",
    "Interface\\Cursor\\Interact",
    -- herbs and ore on the map (Map.lua: TheSentenced's guild pins use them)
    "Interface\\Icons\\Trade_Mining", "Interface\\Icons\\Trade_Herbalism",
    -- fills, not icons (PART_WORDS)
    "Interface\\Buttons\\WHITE8X8", "Interface\\ChatFrame\\ChatFrameBackground",
    "Interface\\TargetingFrame\\UI-StatusBar", "Interface\\Tooltips\\UI-Tooltip-Background",
    "Interface\\Tooltips\\UI-Tooltip-Border", "Interface\\TargetingFrame\\UI-TargetingFrame-BarFill" }
local known -- what the client gives back -> the name above

local function CoordKey(r)
    local t = List(r, "GetTexCoord")
    for i = 1, #t do
        if type(t[i]) ~= "number" or issecret(t[i]) then return "" end
        t[i] = ("%.3f"):format(t[i])
    end
    return table.concat(t, ",")
end

-- A texture: its file as the client gives it (an atlas name, a path or a file ID), and that with the part shown.
local function TexId(r)
    local atlas = Safe(r, "GetAtlas")
    if type(atlas) == "string" and atlas ~= "" then return atlas, atlas end
    local file = Safe(r, "GetTextureFilePath")
    if file == nil or file == "" then file = Safe(r, "GetTexture") end
    if file == nil or file == "" then return nil end
    file = tostring(file)
    return file, file .. "@" .. CoordKey(r)
end

local function Learn()
    known = {}
    local ok, holder = pcall(CreateFrame, "Frame")
    if not ok or type(holder) ~= "table" then return end
    holder:Hide()
    local function Probe() local okT, t = pcall(holder.CreateTexture, holder) return okT and t or nil end
    local atlasInfo = C_Texture and C_Texture.GetAtlasInfo
    for _, a in ipairs(KNOWN_ATLASES) do
        local okI, info = pcall(atlasInfo or error, a)
        local t = okI and info and Probe()
        if t and pcall(t.SetAtlas, t, a) then
            local _, part = TexId(t)
            if part and part ~= a then known[part] = a end
        end
    end
    for _, path in ipairs(KNOWN_FILES) do
        local t = Probe()
        local okS, set = false, nil
        if t then okS, set = pcall(t.SetTexture, t, path) end
        if okS and set ~= false then -- (a missing file would give the "missing" file's ID)
            local file = TexId(t)
            if file and file ~= path then known[file] = path end
        end
    end
end

P.LearnIcons = Learn -- (again, for the tests)

-- what an icon is called (its atlas, its file, or the name it was learnt by), and what tells it apart
local function IconOf(r)
    local file, part = TexId(r)
    if not file then return nil end
    if not known then Learn() end
    return known[part] or known[file] or file, part
end
P.IconOf = IconOf -- (Map.lua)

------------------------------------------------------------------------------------------------ who made it
local UNKNOWN = {}
local ownerCache = setmetatable({}, { __mode = "k" })

-- Seen being made: what an addon creates under a nameplate (CreateFrame, CreateTexture, CreateFontString), noted at
-- once from the call stack. For a client whose frames don't tell where they were made (GetSourceLocation).
local createdBy = setmetatable({}, { __mode = "k" })
local plateCache = setmetatable({}, { __mode = "k" })

-- true when f is a nameplate or something on one
local function OnPlate(f)
    local seen = {}
    for _ = 1, 10 do
        if type(f) ~= "table" then break end
        local c = plateCache[f]
        if c ~= nil then
            for i = 1, #seen do plateCache[seen[i]] = c end
            return c
        end
        seen[#seen + 1] = f
        if rawget(f, "namePlateUnitToken") ~= nil then
            for i = 1, #seen do plateCache[seen[i]] = true end
            return true
        end
        local name = Safe(f, "GetName")
        if type(name) == "string" and name:find("^NamePlate%d") then
            for i = 1, #seen do plateCache[seen[i]] = true end
            return true
        end
        f = Safe(f, "GetParent")
    end
    return false -- (not kept: a frame can be put on a plate later)
end

local function Last(obj, method)
    local t = List(obj, method)
    return t[#t]
end

-- after frame:CreateTexture / CreateFontString: the new region is the frame's last one
function P.NoteRegion(frame)
    if not OnPlate(frame) then return end
    local who = ns.CallerFromStack(debugstack(3, 20, 0) or "")
    local r = who and Last(frame, "GetRegions")
    if type(r) == "table" and createdBy[r] == nil then createdBy[r] = who end
end

-- after CreateFrame(type, name, parent): the new frame is the parent's last child
function P.NoteChild(parent)
    if type(parent) ~= "table" or not OnPlate(parent) then return end
    local who = ns.CallerFromStack(debugstack(3, 20, 0) or "")
    local c = who and Last(parent, "GetChildren")
    if type(c) == "table" and createdBy[c] == nil then createdBy[c] = who end
end

do
    hooksecurefunc("CreateFrame", function(_, _, parent) pcall(P.NoteChild, parent) end)
    -- the methods every frame type shares sit in one table per type: hook the types quest marks are made of
    for _, kind in ipairs({ "Frame", "Button", "StatusBar" }) do
        local ok, sample = pcall(CreateFrame, kind)
        local mt = ok and getmetatable(sample)
        local methods = mt and mt.__index
        if type(methods) == "table" then
            for _, m in ipairs({ "CreateTexture", "CreateFontString" }) do
                if type(methods[m]) == "function" then
                    hooksecurefunc(methods, m, function(frame) pcall(P.NoteRegion, frame) end)
                end
            end
        end
    end
end

-- an addon's name, false for the game's own code, nil when it can't be told
local function MadeBy(obj)
    local c = ownerCache[obj]
    if c == nil then
        c = ns.OwnerOfLocation((Safe(obj, "GetSourceLocation")))
        if c == nil then c = createdBy[obj] end
        if c == nil then c = UNKNOWN end
        ownerCache[obj] = c
    end
    if c == UNKNOWN then return nil end
    return c
end
ns.MadeBy = MadeBy -- (Windows.lua)

------------------------------------------------------------------------------------------------ one plate
local function Add(found, owner, what, value, quest, name)
    local e = found[owner]
    if not e then
        e = { icons = {}, n = 0 }
        found[owner] = e
    end
    e.n = e.n + 1
    if what == "progress" then
        e.progress = e.progress or value
    elseif what == "icon" then
        e.icons[value] = name or value
        if quest then e.quest = e.quest or value end
    end
end

local function Short(id)
    id = tostring(id)
    return id:match("([^/\\]+)$") or id
end

-- What each addon shows on this plate: found[addon] = { progress = "7/8", quest = icon, icons = { [icon] = name } }.
-- With `all`, also found["?"] (no owner known) and found["(game)"], for /overlap plates.
local function Collect(plate, all)
    local found = {}
    local stack = { { f = plate, owner = false, bar = false } }
    local n = 0
    while #stack > 0 and n < MAX_NODES do
        local node = table.remove(stack)
        local f = node.f
        n = n + 1
        if Safe(f, "IsVisible") and (Safe(f, "GetEffectiveAlpha") or 1) > 0.05 then
            local owner = node.owner
            local own = MadeBy(f)
            if own ~= nil then owner = own end -- a frame made by an addon (or the game) owns what is under it
            local bar = node.bar or Safe(f, "IsObjectType", "StatusBar") == true
            for _, r in ipairs(List(f, "GetRegions")) do
                n = n + 1
                if Safe(r, "IsVisible") and (Safe(r, "GetAlpha") or 1) > 0.05 then
                    local o = MadeBy(r)
                    if o == nil then o = owner end
                    local kind = Safe(r, "GetObjectType")
                    if kind == "FontString" and not bar then
                        local text = Safe(r, "GetText")
                        if type(text) == "string" and #text <= 40 then
                            local plain = ns.strip(text)
                            if plain:find("%d+%s*/%s*%d+") then
                                if type(o) == "string" then Add(found, o, "progress", plain)
                                elseif all then Add(found, o == false and "(game)" or "?", "progress", plain) end
                            end
                        end
                    elseif kind == "Texture" then
                        local w, h = Safe(r, "GetSize")
                        if type(w) == "number" and type(h) == "number" and w >= 8 and h >= 8 and w <= 64 and h <= 64
                            and math.max(w, h) <= 1.5 * math.min(w, h) then
                            local name, id = IconOf(r)
                            if name then
                                local low = name:lower()
                                if not HasWord(low, PART_WORDS) then
                                    -- no addon known as the maker (unknown, or only the game's plate above it):
                                    -- a file in an addon's folder tells whose it is
                                    if type(o) ~= "string" then
                                        local byPath = ns.OwnerOfLocation(name)
                                        if type(byPath) == "string" then o = byPath end
                                    end
                                    if type(o) == "string" then
                                        Add(found, o, "icon", id, HasWord(low, QUEST_WORDS), name)
                                    elseif all then
                                        Add(found, o == false and "(game)" or "?", "icon", id, false, name)
                                    end
                                end
                            end
                        end
                    end
                end
            end
            for _, c in ipairs(List(f, "GetChildren")) do
                stack[#stack + 1] = { f = c, owner = owner, bar = bar }
            end
        end
    end
    return found
end

local function UnitOf(plate)
    local u = plate.namePlateUnitToken
    if type(u) ~= "string" and type(plate.UnitFrame) == "table" then u = plate.UnitFrame.unit end
    if type(u) == "string" and not issecret(u) then return u end
end

-- true / false, or nil when the game can't tell. WoW Forever's own check can miss: its unit tooltip lists kill
-- objectives but not quest items (OneForAll's notes), so a "no" is only a "not sure".
local function QuestUnit(unit)
    local f = C_QuestLog and C_QuestLog.UnitIsRelatedToActiveQuest
    local answer
    if f then
        local ok, v = pcall(f, unit)
        if ok and not issecret(v) then
            if v then return true end
            answer = false
        end
    end
    local get, T = C_TooltipInfo and C_TooltipInfo.GetUnit, Enum and Enum.TooltipDataLineType
    if get and T and T.QuestObjective then
        local ok, data = pcall(get, unit)
        if ok and type(data) == "table" and type(data.lines) == "table" then
            for _, line in ipairs(data.lines) do
                local t = type(line) == "table" and line.type
                if t ~= nil and not issecret(t) and (t == T.QuestObjective or t == T.QuestTitle) then return true end
            end
            answer = false
        end
    end
    return answer
end

-- A mob's name, kept with what was seen over it; a player's name stays out (a report is pasted where all can read it)
local function UnitLabel(unit)
    local okP, player = pcall(UnitIsPlayer, unit)
    if okP and not issecret(player) and player then return "a player" end
    local ok, name = pcall(UnitName, unit)
    if ok and type(name) == "string" and not issecret(name) then return name end
    return "?"
end

local function UnitKey(unit, plate)
    local ok, g = pcall(UnitGUID, unit)
    if ok and type(g) == "string" and not issecret(g) then return g end
    return tostring(plate)
end

-- one per package: ControllerForever and ControllerForever_Bags are one addon
local function Distinct(list)
    local out = {}
    for _, nm in ipairs(list) do
        local dup = false
        for _, m in ipairs(out) do
            if ns.Related(nm, m) then dup = true break end
        end
        if not dup then out[#out + 1] = nm end
    end
    table.sort(out)
    return out
end

------------------------------------------------------------------------------------------------ recording
local counted = {} -- unit + category -> time it was last counted

-- Counts what owners were seen showing (samples[owner] = what) on one unit or tooltip, once per `key` in 5 minutes.
-- `subject` names it in the chat message ("the tooltip of Small Thorium Vein"); the unit's name by default.
local function Record(catKey, owners, samples, unitName, key, subject)
    local cat = ns.catByKey[catKey]
    local db = ns.db
    local now = time()
    local ck = key .. "|" .. catKey
    if counted[ck] and now - counted[ck] < RECOUNT then return end
    counted[ck] = now
    local s = db.seen[catKey] or {}
    db.seen[catKey] = s
    s.addons = s.addons or {}
    for _, o in ipairs(owners) do
        local e = s.addons[o]
        if not e then
            e = { auto = 0, manual = 0 }
            s.addons[o] = e
        end
        e.auto = (e.auto or 0) + 1
        e.last, e.lastAuto = now, now
        e.api = unitName .. ": " .. (samples[o] or "?")
        -- who it was seen with, and how often (e.with[addon] = times): s.clashWith keeps only the last pair, and a
        -- card can list many addons (UI.lua)
        local done = {}
        for _, m in ipairs(owners) do
            if m ~= o and not done[m] and not ns.Related(m, o) then
                done[m] = true
                e.with = e.with or {}
                e.with[m] = (e.with[m] or 0) + 1
            end
        end
    end
    local distinct = Distinct(owners)
    if #distinct >= 2 then
        s.clash = (s.clash or 0) + 1
        s.clashWith = table.concat(distinct, " + ")
        s.clashAt = now
        local parts = {}
        for _, o in ipairs(distinct) do parts[#parts + 1] = samples[o] or "?" end
        s.clashSample = unitName .. ": " .. table.concat(parts, " · ")
        ns.NotifyOnce("plates:" .. catKey .. ":" .. s.clashWith,
            ("%s: |cffff5555%s shows it %s, from %s|r. Details: /overlap"):format(cat.name, subject or unitName,
                #distinct == 2 and "twice" or (#distinct .. " times"), s.clashWith), catKey, distinct)
    end
    if ns.UI and ns.UI.OnData then ns.UI.OnData() end
end
ns.RecordSighting = Record -- (Tooltips.lua)
ns.DistinctAddons = Distinct

local function CheckPlate(plate)
    if Safe(plate, "IsForbidden") then return end
    local unit = UnitOf(plate)
    if not unit then return end
    local found = Collect(plate)
    if not next(found) then return end
    local label, key = UnitLabel(unit), UnitKey(unit, plate)

    -- quest marks: a progress text or a quest icon. When the game says the unit is no quest's, a progress text
    -- counts only next to a quest icon of the same addon ("540/1000" alone can be health); a quest icon always counts
    -- (an addon that draws one knows the quest: a bag over a mob that drops a quest item).
    local questUnit = QuestUnit(unit)
    local owners, samples = {}, {}
    for o, e in pairs(found) do
        local progress = (questUnit ~= false or e.quest) and e.progress or nil
        if progress or e.quest then
            owners[#owners + 1] = o
            samples[o] = progress and e.quest and (progress .. " + icon") or progress
                or ("icon " .. Short(e.icons[e.quest]))
        end
    end
    if #owners > 0 then Record("questPlates", owners, samples, label, key) end

    -- the very same icon from two addons (quest icons are counted above)
    local byIcon, nameOf = {}, {}
    for o, e in pairs(found) do
        for id, name in pairs(e.icons) do
            if id ~= e.quest then
                byIcon[id] = byIcon[id] or {}
                table.insert(byIcon[id], o)
                nameOf[id] = name
            end
        end
    end
    for id, owners in pairs(byIcon) do
        if #Distinct(owners) >= 2 then
            local samples = {}
            for _, o in ipairs(owners) do samples[o] = "icon " .. Short(nameOf[id]) end
            Record("plateIcons", owners, samples, label, key .. id)
        end
    end
end

function P.Scan()
    if not (C_NamePlate and C_NamePlate.GetNamePlates) or not ns.inventory then return end
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if not ok or type(plates) ~= "table" then return end
    for _, plate in ipairs(plates) do
        pcall(CheckPlate, plate)
    end
end

local acc = 0
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, dt)
    acc = acc + dt
    if acc < INTERVAL then return end
    acc = 0
    if not ns.db or ns.db.opts.plates == false or InCombatLockdown() then return end
    P.Scan()
end)

------------------------------------------------------------------------------------------------ /overlap plates
-- What each addon put over your target (or the unit under the mouse): to check by eye what is counted.
function P.Inspect()
    local plate, unit
    for _, u in ipairs({ "target", "mouseover" }) do
        local ok, p = pcall(C_NamePlate.GetNamePlateForUnit, u)
        if ok and p then plate, unit = p, u break end
    end
    if not plate then
        ns.Print("target a unit with a nameplate first, then type |cffffffff/overlap plates|r again.")
        return
    end
    if Safe(plate, "IsForbidden") then
        ns.Print("the game doesn't let addons look at this nameplate (friendly units in instances).")
        return
    end
    local q = QuestUnit(unit)
    local made = 0
    for _ in pairs(createdBy) do made = made + 1 end
    ns.Print(("over |cffffffff%s|r (quest unit: %s; the game tells who made frames: %s; seen being made: %d):")
        :format(UnitLabel(unit), q == nil and "unknown" or (q and "yes" or "no"),
            Safe(plate, "GetSourceLocation") and "yes" or "no", made))
    local found = Collect(plate, true)
    local names = {}
    for o in pairs(found) do names[#names + 1] = o end
    table.sort(names)
    if #names == 0 then ns.Print("  nothing that looks like an icon or a progress text.") end
    for _, o in ipairs(names) do
        local e = found[o]
        local parts = {}
        if e.progress then parts[#parts + 1] = "progress |cffffffff" .. e.progress .. "|r" end
        if e.quest then parts[#parts + 1] = "quest icon |cffffffff" .. Short(e.icons[e.quest]) .. "|r" end
        -- the other icons by name (a file ID when the game gives no more): to tell what they are
        local others = {}
        for id, name in pairs(e.icons) do
            if id ~= e.quest then others[#others + 1] = Short(name) end
        end
        table.sort(others)
        if #others > 0 then
            parts[#parts + 1] = ("%d other %s (%s)"):format(#others, ns.Plural(#others, "icon", "icons"),
                table.concat(others, ", ", 1, math.min(#others, 4)) .. (#others > 4 and ", …" or ""))
        end
        ns.Print(("  |cffffd200%s|r: %s"):format(o, table.concat(parts, ", ")))
    end
end
