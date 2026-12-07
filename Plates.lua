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

------------------------------------------------------------------------------------------------ who made it
local UNKNOWN = {}
local ownerCache = setmetatable({}, { __mode = "k" })

-- an addon's name, false for the game's own code, nil when it can't be told
local function MadeBy(obj)
    local c = ownerCache[obj]
    if c == nil then
        c = ns.OwnerOfLocation((Safe(obj, "GetSourceLocation")))
        if c == nil then c = UNKNOWN end
        ownerCache[obj] = c
    end
    if c == UNKNOWN then return nil end
    return c
end

------------------------------------------------------------------------------------------------ one plate
local function Add(found, owner, what, value, quest)
    local e = found[owner]
    if not e then
        e = { icons = {}, n = 0 }
        found[owner] = e
    end
    e.n = e.n + 1
    if what == "progress" then
        e.progress = e.progress or value
    elseif what == "icon" then
        e.icons[value] = true
        if quest then e.quest = e.quest or value end
    end
end

-- What each addon shows on this plate: found[addon] = { progress = "7/8", quest = icon, icons = { [icon] = true } }.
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
                            local id = Safe(r, "GetAtlas")
                            if type(id) ~= "string" or id == "" then id = Safe(r, "GetTextureFilePath") end
                            if id == nil or id == "" then id = Safe(r, "GetTexture") end
                            if id ~= nil and id ~= "" then
                                id = tostring(id)
                                local low = id:lower()
                                if not HasWord(low, PART_WORDS) then
                                    -- no addon known as the maker (unknown, or only the game's plate above it):
                                    -- a file in an addon's folder tells whose it is
                                    if type(o) ~= "string" then
                                        local byPath = ns.OwnerOfLocation(id)
                                        if type(byPath) == "string" then o = byPath end
                                    end
                                    if type(o) == "string" then Add(found, o, "icon", id, HasWord(low, QUEST_WORDS))
                                    elseif all then Add(found, o == false and "(game)" or "?", "icon", id) end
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

-- true / false, or nil when the game can't tell
local function QuestUnit(unit)
    local f = C_QuestLog and C_QuestLog.UnitIsRelatedToActiveQuest
    if not f then return nil end
    local ok, v = pcall(f, unit)
    if not ok or issecret(v) then return nil end
    return v and true or false
end

local function UnitLabel(unit)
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

local function Record(catKey, owners, samples, unitName, key)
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
        e.last = now
        e.api = unitName .. ": " .. (samples[o] or "?")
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
            ("%s: |cffff5555%s shows it twice, from %s|r. Details: /overlap"):format(cat.name, unitName, s.clashWith))
    end
    if ns.UI and ns.UI.OnData then ns.UI.OnData() end
end

local function Short(id)
    id = tostring(id)
    return id:match("([^/\\]+)$") or id
end

local function CheckPlate(plate)
    if Safe(plate, "IsForbidden") then return end
    local unit = UnitOf(plate)
    if not unit then return end
    local found = Collect(plate)
    if not next(found) then return end
    local label, key = UnitLabel(unit), UnitKey(unit, plate)

    -- quest marks: a progress text or a quest icon
    if QuestUnit(unit) ~= false then
        local owners, samples = {}, {}
        for o, e in pairs(found) do
            if e.progress or e.quest then
                owners[#owners + 1] = o
                samples[o] = e.progress and e.quest and (e.progress .. " + icon") or e.progress or ("icon " .. Short(e.quest))
            end
        end
        if #owners > 0 then Record("questPlates", owners, samples, label, key) end
    end

    -- the very same icon from two addons (quest icons are counted above)
    local byIcon = {}
    for o, e in pairs(found) do
        for id in pairs(e.icons) do
            if id ~= e.quest then
                byIcon[id] = byIcon[id] or {}
                table.insert(byIcon[id], o)
            end
        end
    end
    for id, owners in pairs(byIcon) do
        if #Distinct(owners) >= 2 then
            local samples = {}
            for _, o in ipairs(owners) do samples[o] = "icon " .. Short(id) end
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
    ns.Print(("over |cffffffff%s|r (quest unit: %s; the game tells who made frames: %s):"):format(UnitLabel(unit),
        q == nil and "unknown" or (q and "yes" or "no"), Safe(plate, "GetSourceLocation") and "yes" or "no"))
    local found = Collect(plate, true)
    local names = {}
    for o in pairs(found) do names[#names + 1] = o end
    table.sort(names)
    if #names == 0 then ns.Print("  nothing that looks like an icon or a progress text.") end
    for _, o in ipairs(names) do
        local e = found[o]
        local parts = {}
        if e.progress then parts[#parts + 1] = "progress |cffffffff" .. e.progress .. "|r" end
        if e.quest then parts[#parts + 1] = "quest icon |cffffffff" .. Short(e.quest) .. "|r" end
        local others = 0
        for id in pairs(e.icons) do if id ~= e.quest then others = others + 1 end end
        if others > 0 then parts[#parts + 1] = ("%d other %s"):format(others, ns.Plural(others, "icon", "icons")) end
        ns.Print(("  |cffffd200%s|r: %s"):format(o, table.concat(parts, ", ")))
    end
end
