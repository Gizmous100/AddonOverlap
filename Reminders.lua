-- Addon Overlap: the same reminder twice on screen. A reminder is the icon of a buff you could have and haven't (a
-- spell of yours that helps, a buff others cast: Fortitude, Mark of the Wild...) or of a tracking that is off (Find
-- Herbs). Every 4 s out of combat it looks at the icons on screen, not those on action bars, bag slots, windows,
-- nameplates, the map or the minimap: the same icon shown by two addons (not one package) for 8 s or more is recorded
-- in "Buff reminders" like the nameplate marks (AddonOverlapDB.seen) and listed in the window. A buff you have now is
-- left out: its icon is a buff shown, not a reminder.
-- /overlap reminders lists the reminder icons on screen now and who shows them.
local _, ns = ...

local R = {}
ns.Reminders = R

local issecret = issecretvalue or function() return false end
local CAT = "buffs"
local TICK = 4            -- s between looks
local STEADY = 8          -- s two addons must show it together (a loot toast or a flash is shorter)
local BUDGET = 300        -- frames looked at per frame drawn
local MIN_SIZE, MAX_SIZE = 14, 128 -- UI px: an icon
local WINDOW_W, WINDOW_H = 300, 250 -- a frame this big round an icon is a window (a spell list, a trainer page)
local FULL = 0.9          -- ... unless it covers the screen (an addon's layer for its alerts)
local MAX_UP = 15         -- parents looked at above an icon

-- buffs others cast on you, by their first rank (each rank has its icon): Fortitude, Mark of the Wild, Arcane
-- Intellect, Divine Spirit, Shadow Protection (and their group versions), the blessings, Battle Shout, Thorns
local RAID_BUFFS = { 1243, 21562, 1126, 21849, 1459, 23028, 14752, 27681, 976, 27683, 19740, 19742, 20217, 1038,
    19977, 20911, 25782, 25894, 25898, 25895, 25890, 25899, 6673, 467 }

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

local function Num(...)
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) ~= "number" or issecret(v) or v ~= v then return false end
    end
    return true
end

local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(fn, ...)
    if not ok then return nil end
    return a, b, c, d
end

------------------------------------------------------------------------------------------------ which icons
local spellIcons      -- texture -> name: your helpful spells without a cooldown, and the buffs others cast
local spellsDirty = true
local fromAuras = {}  -- texture -> name: buffs of yours seen on you this session (Aspect of the Hawk)

local function Texture(id)
    local S = C_Spell
    local t = S and Call(S.GetSpellTexture, id)
    if t == nil then t = Call(GetSpellTexture, id) end
    if issecret(t) then return nil end
    return t
end

local function SpellName(id)
    local S = C_Spell
    local n = S and Call(S.GetSpellName, id)
    if n == nil then n = Call(GetSpellInfo, id) end
    if type(n) ~= "string" or issecret(n) then return nil end
    return n
end

-- a spell that only helps (not a strike, not a curse) and has no cooldown of its own: a buff a reminder can be for,
-- not one a cooldown bar shows
local function BuffLike(id)
    local S = C_Spell
    local helpful = S and Call(S.IsSpellHelpful, id)
    if helpful == nil then helpful = Call(IsHelpfulSpell, SpellName(id)) end
    if not helpful or issecret(helpful) then return false end
    local cd = Call(GetSpellBaseCooldown, id)
    return not (Num(cd) and cd > 0)
end

local function EachSpell(fn)
    local SB = C_SpellBook
    if SB and SB.GetNumSpellBookSkillLines and SB.GetSpellBookSkillLineInfo and SB.GetSpellBookItemInfo then
        local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
        local SPELL = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell
        for i = 1, Call(SB.GetNumSpellBookSkillLines) or 0 do
            local line = Call(SB.GetSpellBookSkillLineInfo, i)
            if type(line) == "table" and Num(line.itemIndexOffset, line.numSpellBookItems) then
                for idx = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
                    local info = Call(SB.GetSpellBookItemInfo, idx, bank)
                    if type(info) == "table" and info.spellID and not info.isPassive and not info.isOffSpec
                        and (not SPELL or info.itemType == SPELL) then
                        fn(info.spellID, info.name, info.iconID)
                    end
                end
            end
        end
        return
    end
    if GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemInfo then
        for t = 1, Call(GetNumSpellTabs) or 0 do
            local _, _, offset, n = Call(GetSpellTabInfo, t)
            if Num(offset, n) then
                for idx = offset + 1, offset + n do
                    local kind, id = Call(GetSpellBookItemInfo, idx, "spell")
                    if kind == "SPELL" and id and not Call(IsPassiveSpell, id) then fn(id) end
                end
            end
        end
    end
end

local function BuildSpells()
    spellIcons = {}
    for _, id in ipairs(RAID_BUFFS) do
        local tex, name = Texture(id), SpellName(id)
        if tex and name then spellIcons[tex] = name end
    end
    EachSpell(function(id, name, icon)
        if issecret(id) then return end
        if BuffLike(id) then
            local tex = (not issecret(icon) and icon) or Texture(id)
            name = (type(name) == "string" and not issecret(name) and name) or SpellName(id)
            if tex and name and not spellIcons[tex] then spellIcons[tex] = name end
        end
    end)
    spellsDirty = false
end

-- your buffs now: their icons are left out (a buff shown, not a reminder); the ones you cast that have no cooldown
-- are learnt as buffs a reminder can be for
local function AurasNow()
    local now = {}
    local U = C_UnitAuras
    for i = 1, 40 do
        local a = U and Call(U.GetAuraDataByIndex, "player", i, "HELPFUL")
        if type(a) ~= "table" then break end
        local tex = a.icon
        if tex ~= nil and not issecret(tex) then
            now[tex] = true
            local id, name, mine, src = a.spellId, a.name, a.isFromPlayerOrPlayerPet, a.sourceUnit
            if issecret(mine) then mine = nil end
            if issecret(src) then src = nil end
            if (mine == true or src == "player") and not issecret(id) and not issecret(name)
                and type(name) == "string" and not fromAuras[tex] then
                local cd = id and Call(GetSpellBaseCooldown, id)
                if not (Num(cd) and cd > 0) then fromAuras[tex] = name end
            end
        end
    end
    return now
end

-- the trackings: texture -> name, and whether it is on
local function Trackings()
    local list = {}
    local MM = C_Minimap
    if not (MM and MM.GetNumTrackingTypes and MM.GetTrackingInfo) then return list end
    for i = 1, Call(MM.GetNumTrackingTypes) or 0 do
        local a, b, c = Call(MM.GetTrackingInfo, i)
        local name, tex, active
        if type(a) == "table" then name, tex, active = a.name, a.texture, a.active
        else name, tex, active = a, b, c end
        if tex ~= nil and type(name) == "string" and not issecret(tex) and not issecret(name) then
            list[#list + 1] = { tex = tex, name = name, on = active and not issecret(active) }
        end
    end
    return list
end

-- texture -> what it reminds of, for this look
local function Icons()
    if spellsDirty or not spellIcons then BuildSpells() end
    local active = AurasNow()
    local out = {}
    for tex, name in pairs(spellIcons) do
        if not active[tex] then out[tex] = name end
    end
    for tex, name in pairs(fromAuras) do
        if not active[tex] and not out[tex] then out[tex] = name end
    end
    for _, t in ipairs(Trackings()) do
        if t.on then out[t.tex] = nil
        elseif not active[t.tex] then out[t.tex] = t.name end
    end
    return out
end

------------------------------------------------------------------------------------------------ where, whose
local uiScale, screenW, screenH = 1, 0, 0

local function Measure()
    uiScale = (UIParent and Safe(UIParent, "GetEffectiveScale")) or 1
    local w, h = Safe(UIParent, "GetSize")
    screenW, screenH = Num(w) and w or 0, Num(h) and h or 0
end

-- size in UIParent's units
local function SizeOf(obj, scaleFrom)
    local w, h = Safe(obj, "GetSize")
    if not Num(w, h) then return nil end
    local es = Safe(scaleFrom or obj, "GetEffectiveScale")
    local k = (Num(es) and es or uiScale) / uiScale
    return w * k, h * k
end

local SPOTS = { { "top left", "top", "top right" }, { "left", "middle", "right" },
    { "bottom left", "bottom", "bottom right" } }

local function Spot(r, f)
    local x, y = Safe(r, "GetCenter")
    if not Num(x, y) or screenW <= 0 then return "on screen" end
    local es = Safe(f, "GetEffectiveScale")
    local k = (Num(es) and es or uiScale) / uiScale
    x, y = x * k, y * k
    local col = x < screenW / 3 and 1 or x > screenW * 2 / 3 and 3 or 2
    local row = y > screenH * 2 / 3 and 1 or y < screenH / 3 and 3 or 2
    return SPOTS[row][col]
end

-- the map, the minimap, the tooltips: looked at elsewhere, or no reminders
local function GamePart(p)
    return p == _G.WorldMapFrame or p == _G.Minimap or p == _G.GameTooltip or p == _G.ItemRefTooltip
end

-- the unit a frame is for: party and target frames show that unit's buffs, not reminders of yours
local function UnitOfFrame(p)
    local u = rawget(p, "unit")
    if type(u) ~= "string" then u = Safe(p, "GetAttribute", "unit") end
    return type(u) == "string" and u or nil
end

-- false when an icon in frame f is no reminder: in a window, on a nameplate, on another unit's frame, the map, the
-- minimap or a tooltip
local placeOK = setmetatable({}, { __mode = "k" })
local function PlaceOK(f)
    if placeOK[f] ~= nil then return placeOK[f] end
    local ok, p = true, f
    for _ = 1, MAX_UP do
        if type(p) ~= "table" or p == UIParent then break end
        if GamePart(p) or rawget(p, "namePlateUnitToken") ~= nil then ok = false break end
        local name = Safe(p, "GetName")
        if type(name) == "string" and name:find("^NamePlate%d") then ok = false break end
        local unit = UnitOfFrame(p)
        if unit and unit ~= "player" then ok = false break end
        local w, h = SizeOf(p)
        if w and w >= WINDOW_W and h >= WINDOW_H and not (w >= screenW * FULL and h >= screenH * FULL) then
            ok = false
            break
        end
        p = Safe(p, "GetParent")
    end
    placeOK[f] = ok
    return ok
end

-- the addon that shows an icon: who made the texture, else the nearest frame above it that is known
local function OwnerOf(r, f)
    local o = ns.MadeBy and ns.MadeBy(r)
    if o ~= nil then return o end
    local p = f
    for _ = 1, MAX_UP do
        if type(p) ~= "table" or p == UIParent then return nil end
        o = ns.MadeBy(p)
        if o ~= nil then return o end
        local name = Safe(p, "GetName")
        o = type(name) == "string" and ns.AddonByName and ns.AddonByName(name) or nil
        if o then return o end
        p = Safe(p, "GetParent")
    end
end

local ACTION_TYPES = { action = true, pet = true, stance = true, multispellaction = true }

-- a slot that holds a spell or an item for you to use: the action bars', the bags'
local function Slot(f)
    if rawget(f, "action") ~= nil then return true end
    if Safe(f, "IsObjectType", "ItemButton") then return true end
    local kind = Safe(f, "GetAttribute", "type")
    return type(kind) == "string" and ACTION_TYPES[kind] or false
end

-- the reminder icons on frame f: hits[texture][owner] = where on screen
local function Check(f, icons, hits)
    if Safe(f, "IsForbidden") or not Safe(f, "IsVisible") then return end
    if Safe(f, "GetFrameStrata") == "TOOLTIP" or Slot(f) then return end
    if (Safe(f, "GetEffectiveAlpha") or 1) < 0.1 then return end
    for _, r in ipairs(List(f, "GetRegions")) do
        if Safe(r, "GetObjectType") == "Texture" and Safe(r, "IsVisible") then
            local tex = Safe(r, "GetTexture")
            if type(tex) == "string" and GetFileIDFromPath then tex = Call(GetFileIDFromPath, tex) or tex end
            if tex ~= nil and icons[tex] then
                local w, h = SizeOf(r, f)
                local lo, hi = w and math.min(w, h), w and math.max(w, h)
                if lo and lo >= MIN_SIZE and hi <= MAX_SIZE and hi <= 1.6 * lo and PlaceOK(f) then
                    local o = OwnerOf(r, f)
                    if type(o) == "string" then
                        hits[tex] = hits[tex] or {}
                        hits[tex][o] = hits[tex][o] or Spot(r, f)
                    end
                end
            end
        end
    end
end

------------------------------------------------------------------------------------------------ the looks
local together = {} -- texture + addons -> when they were first seen showing it together

-- the same icon from two addons, steady for STEADY s: recorded
local function Settle(hits, icons)
    local now, seenNow = GetTime(), {}
    for tex, by in pairs(hits) do
        local owners = {}
        for o in pairs(by) do owners[#owners + 1] = o end
        table.sort(owners)
        local distinct = ns.DistinctAddons(owners)
        if #distinct >= 2 then
            local key = tostring(tex) .. ":" .. table.concat(distinct, "+")
            seenNow[key] = true
            together[key] = together[key] or now
            if now - together[key] >= STEADY then
                local samples = {}
                for _, o in ipairs(owners) do samples[o] = "icon " .. by[o] end
                local name = icons[tex] or "?"
                ns.RecordSighting(CAT, owners, samples, name, "remind:" .. key, ("your screen (%s)"):format(name))
            end
        end
    end
    for key in pairs(together) do
        if not seenNow[key] then together[key] = nil end
    end
end

-- One look at every frame; `yield` spreads it over several frames drawn.
local function Look(yield)
    Measure()
    wipe(placeOK)
    local icons = Icons()
    if not next(icons) then return {}, icons, 0 end
    local hits, n = {}, 0
    local f = EnumerateFrames and EnumerateFrames()
    while f do
        pcall(Check, f, icons, hits)
        n = n + 1
        if yield and n % BUDGET == 0 then
            coroutine.yield()
            if InCombatLockdown() then return nil end
        end
        f = EnumerateFrames(f)
    end
    return hits, icons, n
end
R.Look = Look -- (tests)

local co
local function Step()
    local ok, hits, icons = coroutine.resume(co)
    if not ok or coroutine.status(co) == "dead" then
        co = nil
        if ok and hits then pcall(Settle, hits, icons) end
    end
end

local acc = 0
local runner = CreateFrame("Frame")
runner:SetScript("OnUpdate", function(_, dt)
    if co then
        if InCombatLockdown() then co = nil return end
        Step()
        return
    end
    acc = acc + dt
    if acc < TICK then return end
    acc = 0
    if not ns.db or ns.db.opts.screen == false or not ns.inventory or not ns.RecordSighting
        or not (ns.catByKey and ns.catByKey[CAT]) or InCombatLockdown() then
        return
    end
    co = coroutine.create(function() return Look(true) end)
end)
runner:RegisterEvent("SPELLS_CHANGED")
runner:RegisterEvent("PLAYER_ENTERING_WORLD")
runner:SetScript("OnEvent", function() spellsDirty = true end)

------------------------------------------------------------------------------------------------ /overlap reminders
-- The reminder icons on screen now and who shows them: to check by eye what is counted.
function R.Inspect()
    local hits, icons, n = Look(false)
    local known = 0
    for _ in pairs(icons or {}) do known = known + 1 end
    ns.Print(("reminder icons on screen now (%d icons a reminder can show; %d frames looked at):")
        :format(known, n or 0))
    local list = {}
    for tex, by in pairs(hits or {}) do
        local owners, shown = {}, {}
        for o, spot in pairs(by) do
            owners[#owners + 1] = o
            shown[#shown + 1] = ("%s (%s)"):format(o, spot)
        end
        table.sort(shown)
        list[#list + 1] = { name = icons[tex] or tostring(tex), shown = shown, n = #ns.DistinctAddons(owners) }
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    if #list == 0 then ns.Print("  none: no addon shows a buff you lack, or a tracking that is off.") end
    for _, e in ipairs(list) do
        ns.Print(("  |cffffd200%s|r: %s%s"):format(e.name, table.concat(e.shown, ", "),
            e.n >= 2 and "  |cffff7070shown twice|r" or ""))
    end
end
