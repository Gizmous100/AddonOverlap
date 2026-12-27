-- Addon Overlap: the inventory of addons, the watch on automatic actions, the settings scan and the analysis.
--
-- Four kinds of evidence, strongest first:
--   action   - a hooked game API (RepairAllItems, AcceptQuest, ...) was called from an addon's code, read from the
--              call stack, with no click / key / pad press of yours right before it (kept in AddonOverlapDB.seen)
--   setting  - an option of that name is on in the addon's saved settings (autoRepair = true, ...)
--   meta     - the addon's name, title or notes in its TOC say so
--   listener - the addon listens to the event that starts it (weak, shown on request)
-- Modules of one package (same Group / name before "_" / a dependency) count as one addon.
local ADDON, ns = ...

local PREFIX = "|cff33ccffAddon Overlap:|r "
local SELF = ADDON:lower()
local GetTime, debugstack, pcall, type, pairs, ipairs, next, rawget, tostring =
    GetTime, debugstack, pcall, type, pairs, ipairs, next, rawget, tostring
local tinsert, tconcat, tsort = table.insert, table.concat, table.sort
local issecret = issecretvalue or function() return false end

ns.session = { notified = {}, offMode = {} }
ns.scanProgress = { done = 0, total = 0 }

------------------------------------------------------------------------------------------------ helpers
local function norm(s) return (tostring(s or ""):lower():gsub("[^%w]", "")) end
ns.norm = norm

local function strip(s)
    s = tostring(s or "")
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", ""):gsub("|n", " ")
    s = s:gsub("|T.-|t", ""):gsub("|A.-|a", "")
    return s
end
ns.strip = strip

function ns.Plural(n, one, many)
    if n == 1 then return one end
    return many
end

-- dates as "Dec 7, 14:05" / "Dec 7, 2026"
function ns.When(ts)
    if not ts then return "?" end
    return (date("%b %d, %H:%M", ts):gsub(" 0(%d,)", " %1"))
end

function ns.Day(ts)
    if not ts then return "?" end
    return (date("%b %d, %Y", ts):gsub(" 0(%d,)", " %1"))
end

function ns.Print(msg)
    (DEFAULT_CHAT_FRAME or ChatFrame1):AddMessage(PREFIX .. msg)
end

-- `catKey` and `addons` (the addons the message is about): no message when you muted or dismissed that conflict
-- with all of them in it
function ns.NotifyOnce(key, msg, catKey, addons)
    if ns.session.notified[key] then return end
    ns.session.notified[key] = true
    if ns.db and ns.db.opts.notify == false then return end
    if catKey and addons and (ns.MuteState(catKey, addons) == "all" or ns.DismissState(catKey, addons) == "all") then
        return
    end
    ns.Print(msg)
end

------------------------------------------------------------------------------------------------ addon list
local CA = C_AddOns or {}
local API = {
    Num = CA.GetNumAddOns or GetNumAddOns,
    Info = CA.GetAddOnInfo or GetAddOnInfo,
    Meta = CA.GetAddOnMetadata or GetAddOnMetadata,
    Loaded = CA.IsAddOnLoaded or IsAddOnLoaded,
    Deps = CA.GetAddOnDependencies or GetAddOnDependencies,
    OptDeps = CA.GetAddOnOptionalDependencies or GetAddOnOptionalDependencies,
    Enable = CA.GetAddOnEnableState,
    EnableOld = GetAddOnEnableState,
}

local function Meta(name, field)
    if not API.Meta then return nil end
    local ok, v = pcall(API.Meta, name, field)
    if ok and type(v) == "string" and v ~= "" then return v end
end

-- an addon's version from its .toc ("1.5.3"), nil when it has none
function ns.Version(name)
    return Meta(name, "Version")
end

local function IsLoaded(name)
    if not API.Loaded then return false end
    local ok, a, b = pcall(API.Loaded, name)
    return ok and (a or b) and true or false
end

local function IsEnabled(name, reason)
    local me = UnitName("player")
    if API.Enable then
        local ok, st = pcall(API.Enable, name, me)
        if ok and type(st) == "number" then return st > 0 end
    end
    if API.EnableOld then
        local ok, st = pcall(API.EnableOld, me, name)
        if ok and type(st) == "number" then return st > 0 end
    end
    return reason ~= "DISABLED"
end

local function Deps(name, fn)
    local deps = {}
    fn = fn or API.Deps
    if not fn then return deps end
    local function grab(ok, ...)
        if not ok then return end
        for i = 1, select("#", ...) do
            local d = select(i, ...)
            if type(d) == "string" and d ~= "" then deps[d] = true end
        end
    end
    grab(pcall(fn, name))
    return deps
end

-- "EllesmereUIBags" -> "Ellesmere UI Bags", so the name reads like words.
local function SplitName(n)
    n = n:gsub("[_%-%.]", " ")
    n = n:gsub("(%l)(%u)", "%1 %2")
    n = n:gsub("(%u)(%u%l)", "%1 %2")
    return n
end

-- The matched words of a description, whole words and a few more after them: "Fishing and fish-cooking guide HUD…".
local function Snip(raw, s, e)
    while s > 1 and raw:sub(s - 1, s - 1):find("[%w%-']") do s = s - 1 end
    while e < #raw and raw:sub(e + 1, e + 1):find("[%w%-']") do e = e + 1 end
    local out = raw:sub(s, e)
    local more = raw:sub(e + 1):match("^[^%.,;:!%?\n%(%)]*") or ""
    local n = 0
    for w in more:gmatch("%S+") do
        if n >= 3 then
            out = out .. "…"
            break
        end
        out = out .. " " .. w
        n = n + 1
    end
    out = out:gsub("\n", " "):gsub("^%s+", ""):gsub("%s+$", "")
    return out
end

-- The package part of a name: "ControllerForever_Bags" -> "controllerforever", "DBM-Core" -> "dbm".
local function BaseName(name)
    local b = name:match("^([^_%-%s]+)[_%-]")
    return norm(b or name)
end

function ns.BuildInventory()
    local inv = { list = {}, byName = {}, byLower = {}, byNorm = {}, index = {} }
    local n = API.Num and API.Num() or 0
    for i = 1, n do
        local ok, name, title, notes, _, reason = pcall(API.Info, i)
        if ok and type(name) == "string" and name ~= ADDON and reason ~= "MISSING" then
            local a = { name = name, index = i }
            a.title = strip(title)
            if a.title == "" then a.title = name end
            a.notes = strip(notes)
            a.category = strip(Meta(name, "Category") or Meta(name, "X-Category") or "")
            a.group = strip(Meta(name, "Group") or "")
            a.loaded = IsLoaded(name)
            a.reason = reason
            -- not loaded and out of date / missing a dependency: it does not run
            a.enabled = a.loaded or (IsEnabled(name, reason) and (reason == nil or reason == "DEMAND_LOADED"))
            -- still running, but already off in the addon list: it stops at the next /reload
            if a.loaded and not IsEnabled(name, reason) then a.pendingOff = ns.session.offMode[name] or "char" end
            a.deps = Deps(name)
            a.optDeps = Deps(name, API.OptDeps)
            a.base = BaseName(name)
            a.fam = { [a.base] = true }
            if a.group ~= "" then
                a.fam[norm(a.group)] = true
                a.fam[BaseName(a.group)] = true
            end
            -- a module of a package with no Group field (EnhanceQoLSkinner, TitanBag) needs the package's core, whose
            -- name starts its own: it and its sibling modules count as one addon. (Not a name that only starts the
            -- same: AtlasLootClassic doesn't need Atlas.)
            for d in pairs(a.deps) do
                local core = BaseName(d)
                if #core >= 5 and core ~= a.base and a.base:sub(1, #core) == core then a.fam[core] = true end
            end
            -- (not the Category field: "Action Bars", "Map & Minimap"... say what an addon is near, not what it replaces)
            local split = SplitName(name)
            a.raw = split .. "\n" .. a.title .. "\n" .. a.notes
            a.text = a.raw:lower()
            a.isLib = a.category:lower():find("librar") ~= nil or name:find("^Lib%u") ~= nil
            a.meta = {}
            if not a.isLib then
                local names = { split, a.title }
                for _, cat in ipairs(ns.CATEGORIES) do
                    local hit
                    for _, src in ipairs(cat.nm and names or {}) do
                        local low = src:lower()
                        for j = 1, #cat.nm do
                            local s, e = low:find(cat.nm[j])
                            if s then hit = Snip(src, s, e) break end
                        end
                        if hit then break end
                    end
                    local kw = cat.kw
                    if not hit and kw then
                        for j = 1, #kw do
                            local s, e = a.text:find(kw[j])
                            if s then hit = Snip(a.raw, s, e) break end
                        end
                    end
                    -- nkw: words that say the match means something else ("threat meter" is no damage meter)
                    if hit and cat.nkw then
                        for j = 1, #cat.nkw do
                            if a.text:find(cat.nkw[j]) then hit = nil break end
                        end
                    end
                    if hit then a.meta[cat.key] = hit end
                end
            end
            tinsert(inv.list, a)
            inv.byName[name] = a
            inv.byLower[name:lower()] = a
            inv.byNorm[norm(name)] = a
        end
    end
    -- An addon whose required addon is off can't load (GatherMate2_Data without GatherMate2): it is off too
    -- (depOff). A required addon not in the list, a part of the game, is left alone.
    local again = true
    while again do
        again = false
        for _, a in ipairs(inv.list) do
            if a.enabled and not a.loaded then
                for d in pairs(a.deps) do
                    local da = inv.byLower[d:lower()]
                    if da and not da.enabled then
                        a.enabled, a.depOff, again = false, da.name, true
                        break
                    end
                end
            end
        end
    end
    -- prefix index (longest first), with package names too ("dbm" -> DBM-Core)
    local rep = {}
    for _, a in ipairs(inv.list) do
        local k = norm(a.name)
        if #k >= 3 then tinsert(inv.index, { k = k, name = a.name }) end
        local cur = rep[a.base] and inv.byName[rep[a.base]]
        if not cur or (a.loaded and not cur.loaded) then rep[a.base] = a.name end
    end
    for base, name in pairs(rep) do
        if #base >= 3 and not inv.byNorm[base] then tinsert(inv.index, { k = base, name = name }) end
    end
    tsort(inv.index, function(x, y) return #x.k > #y.k end)
    ns.inventory = inv
    return inv
end

-- A name of a saved table, an Ace addon or a frame -> the installed addon it belongs to.
function ns.MapName(s)
    local inv = ns.inventory
    if not inv or type(s) ~= "string" then return nil end
    local k = norm(s)
    if k == "" then return nil end
    local a = inv.byNorm[k]
    if a then return a.name end
    for _, e in ipairs(inv.index) do
        if #k > #e.k and k:sub(1, #e.k) == e.k then return e.name end
    end
end

-- Same package, one's name starts the other's, or one needs the other.
function ns.Related(x, y)
    if x == y then return true end
    local inv = ns.inventory
    local a, b = inv and inv.byName[x], inv and inv.byName[y]
    if not a or not b then return norm(x) == norm(y) end
    for k in pairs(a.fam) do if b.fam[k] then return true end end
    local p, q = a.base, b.base
    if #p >= 5 and #q >= 5 and (p:sub(1, #q) == q or q:sub(1, #p) == p) then return true end
    if a.deps[b.name] or b.deps[a.name] then return true end
    return false
end

local function Canonical(folder)
    if not ns.inventory then ns.BuildInventory() end
    local a = ns.inventory.byLower[folder:lower()]
    return a and a.name or folder
end

------------------------------------------------------------------------------------------------ who called
-- (Auctionator keeps LibAHTab in "Libs_ModernAH/", TradeSkillMaster in "EmbeddedLibs/": the tabs it makes in the
-- auction house are not theirs)
local LIBPATHS = { "^libs?[/\\]", "[/\\]libs?[/\\]", "^librar", "[/\\]librar", "^embeds?[/\\]", "^externals?[/\\]",
    "^vendors?[/\\]", "^ace[%w]*%-3%.0", "^callbackhandler", "^libstub", "^lib[%w_%-]*[/\\]", "^embedded%w*[/\\]" }
local function IsLibPath(rest)
    for i = 1, #LIBPATHS do
        if rest:find(LIBPATHS[i]) then return true end
    end
    return false
end

local function FolderOf(lowerLine)
    local folder, rest = lowerLine:match("addons[/\\]([^/\\]+)[/\\]([^%]\"':]+)")
    if folder then return folder, rest end
    -- a long path cut short: "...uestie/Modules/x.lua" - take the first part that is an addon's folder
    local tail = lowerLine:match("%.%.%.([^%]\"':]+)")
    if tail and ns.inventory then
        local pos = 1
        for part in tail:gmatch("([^/\\]+)[/\\]") do
            if ns.inventory.byLower[part] then
                return part, tail:sub(pos + #part + 1)
            end
            pos = pos + #part + 1
        end
    end
end

-- Where a frame, texture or text was made ("Interface/AddOns/Questie/Modules/QuestieNameplate.lua:246") -> its addon.
-- false: the game's own code or this addon; nil: can't tell (a library copy, or no location).
function ns.OwnerOfLocation(loc)
    if type(loc) ~= "string" or issecret(loc) then return nil end
    local folder, rest = FolderOf(loc:lower())
    if not folder then return false end
    if folder == SELF or folder:find("^blizzard_") then return false end
    if IsLibPath(rest or "") then return nil end
    return Canonical(folder)
end

-- The nearest addon on the stack (not this one, not the game's, not a library copy).
function ns.CallerFromStack(stack)
    local fallback
    for line in stack:gmatch("[^\n]+") do
        local folder, rest = FolderOf(line:lower())
        if folder and folder ~= SELF and not folder:find("^blizzard_") then
            if not IsLibPath(rest or "") then return Canonical(folder) end
            fallback = fallback or folder
        end
    end
    return fallback and Canonical(fallback)
end

------------------------------------------------------------------------------------------------ your input
-- A call counts as yours when a click / key / pad press came after the window opened and right before the call.
local INPUT_N = 48
local inputs, inputPos = {}, 0
local function PushInput()
    inputPos = inputPos % INPUT_N + 1
    inputs[inputPos] = GetTime()
end

local padActive, padWasDown = false, false
local function RefreshPad()
    local GP = C_GamePad
    if type(GP) ~= "table" or type(GP.GetDeviceMappedState) ~= "function" then padActive = false return end
    local ok, on = pcall(function()
        if GP.IsEnabled then return GP.IsEnabled() end
        return GP.GetActiveDeviceID ~= nil and GP.GetActiveDeviceID() ~= nil
    end)
    padActive = ok and on and true or false
end

local function PadPressedNow()
    if not padActive then return false end
    local ok, pressed = pcall(function()
        local GP = C_GamePad
        local id = GP.GetActiveDeviceID and GP.GetActiveDeviceID()
        if not id then return false end
        local st = GP.GetDeviceMappedState(id)
        if type(st) ~= "table" or type(st.buttons) ~= "table" then return false end
        for _, b in pairs(st.buttons) do
            if b then return true end
        end
        return false
    end)
    return ok and pressed or false
end

local poll = CreateFrame("Frame")
local pollAcc, padAcc = 0, 5
poll:SetScript("OnUpdate", function(_, elapsed)
    padAcc = padAcc + elapsed
    if padAcc >= 5 then padAcc = 0 RefreshPad() end
    if not padActive then return end
    pollAcc = pollAcc + elapsed
    if pollAcc < 0.05 then return end
    pollAcc = 0
    local down = PadPressedNow()
    if down ~= padWasDown then
        padWasDown = down
        PushInput()
    end
end)

-- Keys: a 1x1 frame that sees every key and passes it on. Turned on only if passing keys on really works.
local keyFrame
local function SetupKeyboard()
    if keyFrame or (InCombatLockdown and InCombatLockdown()) then return end
    if ns.db and ns.db.opts.keys == false then return end
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetFrameStrata("TOOLTIP")
    pcall(f.SetFrameLevel, f, 9000)
    f:SetSize(1, 1)
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    f:EnableMouse(false)
    if type(f.SetPropagateKeyboardInput) ~= "function" then return end
    if not pcall(f.SetPropagateKeyboardInput, f, true) then return end
    if type(f.GetPropagateKeyboardInput) == "function" then
        local ok, on = pcall(f.GetPropagateKeyboardInput, f)
        if not ok or not on then return end
    end
    f:SetScript("OnKeyDown", function(self)
        PushInput()
        if self.GetPropagateKeyboardInput and not self:GetPropagateKeyboardInput() then
            pcall(self.EnableKeyboard, self, false)
        end
    end)
    if not pcall(f.EnableKeyboard, f, true) then
        f:SetScript("OnKeyDown", nil)
        return
    end
    f:Show()
    keyFrame = f
end

------------------------------------------------------------------------------------------------ the watch
local triggerMap = {}
for _, c in ipairs(ns.CATEGORIES) do
    for _, e in ipairs(c.triggers or {}) do
        triggerMap[e] = triggerMap[e] or {}
        tinsert(triggerMap[e], c.key)
    end
end

local trigTime, trigSerial = {}, {}
local merchantOpen = false
local fightEndAt = -1
local OPENING = 15 -- s after a trigger that a cond = "opening" call counts (an auto scan starts 2-3 s after)
local queue, pending = {}, false
local consumed, bursts, acted = {}, {}, {}
local lastCall = {}

-- cat.opens: a call to one of the game's functions that open the window is a trigger, as an event is. Two hooks on
-- one call (the game's OpenAllBags opens each bag) count once.
local function Opened(k)
    local now = GetTime()
    if trigTime[k] == now then return end
    trigTime[k] = now
    trigSerial[k] = (trigSerial[k] or 0) + 1
end

-- Hooked when this file runs and again after login: an addon that puts its own function in place of the game's
-- (Baganator's and EllesmereUIBags' ToggleAllBags) gets hooked too.
local openHooks = {}
function ns.HookOpeners()
    for _, c in ipairs(ns.CATEGORIES) do
        for _, name in ipairs(c.opens or {}) do
            local id = c.key .. ":" .. name
            local fn = rawget(_G, name)
            if type(fn) == "function" and fn ~= openHooks[id] then
                local k = c.key
                if pcall(hooksecurefunc, name, function() Opened(k) end) then openHooks[id] = rawget(_G, name) end
            end
        end
    end
end

local function OnApiCall(catKey, api)
    local stack = debugstack(2, 40, 0)
    if type(stack) ~= "string" then return end
    local addon = ns.CallerFromStack(stack)
    if not addon then return end -- the game's own code: your click on its window
    local now = GetTime()
    -- one action seen through two hooked names (an alias calling the other) counts once
    if lastCall.cat == catKey and lastCall.addon == addon and lastCall.t == now and lastCall.api ~= api then return end
    lastCall.cat, lastCall.addon, lastCall.t, lastCall.api = catKey, addon, now, api
    if not padWasDown and PadPressedNow() then
        padWasDown = true
        PushInput()
    end
    queue[#queue + 1] = {
        cat = catKey, addon = addon, api = api, t = now,
        trig = trigTime[catKey] or 0, serial = trigSerial[catKey] or 0,
    }
    if not pending then
        pending = true
        C_Timer.After(0.2, ns.ProcessQueue)
    end
end

function ns.ProcessQueue()
    pending = false
    local q = queue
    queue = {}
    for _, c in ipairs(q) do
        -- lag: how long after your click the call can come (OneForAll loots the item you wanted only when the
        -- server has taken away the one you destroyed to make room)
        local cat = ns.catByKey[c.cat]
        local lo = c.t - (cat and cat.lag or 0.35)
        if c.trig > lo then lo = c.trig end
        local hi = c.t + 0.1
        local used = consumed[c.cat] or -1
        local found
        for i = 1, INPUT_N do
            local it = inputs[i]
            -- the key or click that opened the window is yours only for a call at that same moment: a sort an addon
            -- makes a moment after the bags open is its own
            if it and it >= lo and it <= hi and it > used and (it > c.trig or it == c.t)
                and (not found or it < found) then found = it end
        end
        local manual = found ~= nil
        if found then consumed[c.cat] = found end
        -- a call right when a fight ends: you asked for it in the fight (ControllerForever's Sort Bags waits for it)
        if not manual and cat and cat.afterFight and c.t >= fightEndAt and c.t - fightEndAt <= 0.5 then manual = true end
        -- a run of calls started by your click (a "sell junk" button) stays yours
        local bk = c.cat .. ":" .. c.addon
        local b = bursts[bk]
        if not manual and b and b.manual and c.t - b.t <= 1.5 then manual = true end
        if not b then
            b = {}
            bursts[bk] = b
        end
        b.t, b.manual = c.t, manual
        ns.Record(c, manual)
    end
    if ns.UI and ns.UI.OnData then ns.UI.OnData() end
end

function ns.Record(c, manual)
    local db = ns.db
    if not db then return end
    local cat = ns.catByKey[c.cat]
    local s = db.seen[c.cat]
    if not s then
        s = { addons = {} }
        db.seen[c.cat] = s
    end
    s.addons = s.addons or {}
    local e = s.addons[c.addon]
    local firstAuto = not manual and not (e and (e.auto or 0) > 0)
    -- found off in its options, and you make it do this by hand: its first one on its own may be a key it answered
    -- late (Analyze holds it back until the second), so no message for it
    if firstAuto and cat and cat.kind == "auto" and e and (e.manual or 0) > 0 and db.offSeen
        and db.offSeen[c.addon .. "|" .. c.cat] then
        firstAuto = false
    end
    if not e then
        e = { auto = 0, manual = 0 }
        s.addons[c.addon] = e
    end
    if manual then e.manual = (e.manual or 0) + 1 else e.auto = (e.auto or 0) + 1 end
    e.last = time() -- any call, also one on your click
    -- (prevAuto: the one on its own before, so Analyze tells a single one since its switch was found off)
    if not manual then e.prevAuto, e.lastAuto = e.lastAuto, e.last end
    e.api = c.api
    if manual then return end

    -- a second addon starts doing what another one already does
    if firstAuto then
        local others = {}
        for name, o in pairs(s.addons) do
            if name ~= c.addon and (o.auto or 0) > 0 and not ns.Related(name, c.addon) then others[#others + 1] = name end
        end
        if #others > 0 then
            local involved = { c.addon }
            for _, o in ipairs(others) do involved[#involved + 1] = o end
            ns.NotifyOnce("new:" .. c.cat .. ":" .. c.addon, ("%s: |cffffffff%s|r does it too (already doing it: %s). Details: /overlap")
                :format(cat.name, c.addon, tconcat(others, ", ")), c.cat, involved)
        end
    end
    -- two addons acting on the same window / event
    if c.serial > 0 then
        local a = acted[c.cat]
        if not a or a.serial ~= c.serial then
            a = { serial = c.serial, list = {} }
            acted[c.cat] = a
        end
        local known = false
        for _, n in ipairs(a.list) do
            if ns.Related(n, c.addon) then known = true break end
        end
        if not known then
            tinsert(a.list, c.addon)
            if #a.list >= 2 then
                if not a.counted then
                    a.counted = true
                    s.clash = (s.clash or 0) + 1
                end
                s.clashWith = tconcat(a.list, " + ")
                s.clashAt = time()
                ns.NotifyOnce("clash:" .. c.cat, ("%s: |cffff5555done at the same moment by %s|r. Details: /overlap")
                    :format(cat.name, s.clashWith), c.cat, a.list)
            end
        end
    end
end

local hooked = {}
local function Resolve(path)
    local t, k = path:match("^([%w_]+)%.([%w_]+)$")
    if t then
        local tbl = rawget(_G, t)
        if type(tbl) == "table" and type(tbl[k]) == "function" then return tbl, k end
        return nil
    end
    if type(rawget(_G, path)) == "function" then return _G, path end
end

-- cond = "gatherTrack": SetTracking(index, true) that turns on Find Herbs or Find Minerals. By spell ID (Forever also
-- lists other ranks of them: 8387, 8388), else by the spell's name in the client's language.
local GATHER_TRACK = { [2383] = true, [2580] = true, [8387] = true, [8388] = true }

local function SpellName(id)
    local ok, n = pcall(function()
        if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
        local old = rawget(_G, "GetSpellInfo")
        return type(old) == "function" and (old(id)) or nil
    end)
    if ok and type(n) == "string" and not issecret(n) then return n end
end

local function TurnsOnGathering(index, on)
    if issecret(index) or issecret(on) or type(index) ~= "number" or on == false then return false end
    local M = C_Minimap
    local get = M and M.GetTrackingInfo or rawget(_G, "GetTrackingInfo")
    if type(get) ~= "function" then return false end
    -- a table on newer clients; name, texture, active, category, nested, spellID on older ones
    local ok, a, _, _, _, _, f = pcall(get, index)
    if not ok then return false end
    local name, spellID
    if type(a) == "table" then name, spellID = a.name, a.spellID else name, spellID = a, f end
    if spellID == nil and M and M.GetTrackingFilter then
        local okF, filter = pcall(M.GetTrackingFilter, index)
        if okF and type(filter) == "table" then spellID = filter.spellID end
    end
    if type(spellID) == "number" and not issecret(spellID) and GATHER_TRACK[spellID] then return true end
    if type(name) ~= "string" or issecret(name) then return false end
    return name == SpellName(2383) or name == SpellName(2580)
end

function ns.InstallHooks()
    for _, cat in ipairs(ns.CATEGORIES) do
        for _, spec in ipairs(cat.apis or {}) do
            for _, path in ipairs(spec) do
                local tbl, key = Resolve(path)
                if tbl then
                    if not hooked[path] then
                        local catKey, cond = cat.key, spec.cond
                        local ok = pcall(hooksecurefunc, tbl, key, function(...)
                            if cond == "merchant" and not merchantOpen then return end
                            if cond == "opening" and not (trigTime[catKey] and GetTime() - trigTime[catKey] <= OPENING) then
                                return
                            end
                            if cond == "gatherTrack" and not TurnsOnGathering(...) then return end
                            pcall(OnApiCall, catKey, path)
                        end)
                        if ok then hooked[path] = catKey end
                    end
                    break -- only the first name that exists
                end
            end
        end
    end
    ns.HookOpeners()
end

function ns.HookCount()
    local n = 0
    for _ in pairs(hooked) do n = n + 1 end
    return n
end

------------------------------------------------------------------------------------------------ settings scan
local OFF_WORDS = { [""] = true, none = true, off = true, never = true, disabled = true, disable = true,
    ["false"] = true, no = true, ["0"] = true, nie = true }
local ENABLE_FIELDS = { "enabled", "enable", "Enabled", "Enable", "on", "active", "isEnabled" }

-- on/off and a short text for a setting's value (and the field read, for { enabled = true }); nil when it is not
-- an on/off kind of value
local function ValueState(v)
    if issecret(v) then return nil end
    local tv = type(v)
    if tv == "boolean" then return v, v and "on" or "off" end
    if tv == "number" then return v ~= 0, tostring(v) end
    if tv == "string" then
        if #v > 32 then return nil end
        return not OFF_WORDS[v:lower()], '"' .. v .. '"'
    end
    if tv == "table" then
        for i = 1, #ENABLE_FIELDS do
            local x = rawget(v, ENABLE_FIELDS[i])
            if type(x) == "boolean" then return x, x and "on" or "off", ENABLE_FIELDS[i] end
        end
    end
    return nil
end

-- the longest piece of plain text a pattern always contains: a cheap filter before the pattern itself
local function LiteralToken(p)
    local s = p:gsub("%%.", " "):gsub("%b[]", " "):gsub(".[%?%*%-]", " "):gsub("[%^%$%(%)%.%+]", " ")
    local best = ""
    for run in s:gmatch("%w+") do
        if #run > #best then best = run end
    end
    return best
end

local RULES
local function CompileRules()
    RULES = {}
    for _, c in ipairs(ns.CATEGORIES) do
        for _, r in ipairs(c.sv or {}) do
            local rule = type(r) == "string" and { p = r } or r
            rule.cat = c.key
            rule.tok = LiteralToken(rule.p)
            if rule.off and not rule.offSet then
                rule.offSet = {}
                for _, w in ipairs(rule.off) do rule.offSet[w] = true end
            end
            tinsert(RULES, rule)
        end
    end
end

local scan, candCache

-- keys that only tune a feature, not turn it on: autoSellReport, autoAcceptKey, autoRepairThreshold...
local NOISE = { "report", "notif", "print", "message", "msg$", "announce", "verbose", "sound", "summary", "debug",
    "log$", "output", "alert", "warn", "chat$", "threshold", "delay", "limit", "max$", "min$", "list$", "exclu",
    "ignore", "whitelist", "blacklist", "except", "filter", "count$", "total", "history", "stats", "time$", "key$",
    "keys$", "modifier", "color", "colour", "position", "scale", "font", "size$", "width", "height", "button",
    "minutes?$", "seconds?$", "hours?$", "interval", "speed$", "format$",
    "tooltip", "style$", "side$", "anchor", "offset", "alpha", "texture", "pos$", "point$" }

-- tables that are not this character's live settings: another addon's backup of them (QuestTrackerProOff),
-- a choice of who does what ("conflicts" = "monra") and what was asked about it ("conflictsAsked" = { autoSell_euiqol
-- = true }), templates for new characters, defaults ("moduleDefaults": NaowhForever writes its defaults there at each
-- login, next to the profile that holds the live switch), presets
local SKIP_TABLES = { "off$", "backup", "^old", "^previous", "original", "restore", "marks$", "conflict",
    "choices?$", "template", "defaults$", "snapshot", "cache", "history", "^presets?$", "^undo" }

local function SkipTable(nk)
    for i = 1, #SKIP_TABLES do
        if nk:find(SKIP_TABLES[i]) then return true end
    end
    return false
end

local function Candidates(nk)
    local c = candCache[nk]
    if c ~= nil then return c end
    c = false
    local noisy = false
    for i = 1, #NOISE do
        if nk:find(NOISE[i]) then
            noisy = true
            break
        end
    end
    for i = 1, #RULES do
        local r = RULES[i]
        -- loud: a rule whose feature is itself such a word (gatherTooltip turns tooltip lines on)
        if (not noisy or r.loud) and (r.tok == "" or nk:find(r.tok, 1, true)) and nk:find(r.p)
            and not (r.no and nk:find(r.no)) then
            if not c then c = {} end
            c[#c + 1] = r
        end
    end
    candCache[nk] = c
    return c
end

-- a ctx word in the parent path; one that ends in "$" must end it ("/bags$": the bags table, not "/bagsort")
local function InPath(ctx, s)
    if s:sub(-1) == "$" then
        local tail = s:sub(1, -2)
        return ctx:sub(-#tail) == tail
    end
    return ctx:find(s, 1, true) ~= nil
end

local function CtxOK(r, ctx)
    if r.ctx then
        local hit = false
        for _, s in ipairs(r.ctx) do
            if InPath(ctx, s) then hit = true break end
        end
        if not hit then return false end
    end
    if r.nctx then
        for _, s in ipairs(r.nctx) do
            if InPath(ctx, s) then return false end
        end
    end
    return true
end

-- ref = where the value lives: { label = the source's name, keys = { ... }, field = "enabled" or nil, bool = true
-- when it is a plain on/off that can be switched }
local function AddSetting(addon, cat, path, vtxt, on, ref, master)
    local A = scan.settings[addon]
    if not A then
        A = {}
        scan.settings[addon] = A
    end
    local L = A[cat]
    if not L then
        L = {}
        A[cat] = L
    end
    for _, s in ipairs(L) do
        if s.path == path then return end
    end
    -- (a main switch always fits: Leatrix Plus has five sub-options for each one)
    if #L >= 6 and not master then return end
    L[#L + 1] = { path = path, v = vtxt, on = on, ref = ref, master = master }
end

-- the keys from the source's root down to k
local function KeysOf(fr, k)
    local keys = { k }
    while fr and fr.key do
        tinsert(keys, 1, fr.key)
        fr = fr.parent
    end
    return keys
end

local function MaybeYield()
    if debugprofilestop() - scan.sliceStart > 6 then coroutine.yield() end
end

-- A setting's path to show. A long one keeps its first key (whose settings) and its last keys (which setting), and
-- drops whole keys from the middle: "EllesmereUIDB.….addons.EllesmereUINameplates.showQuestObjectiveTypeIcon".
local function PathText(path, k)
    local s = path .. "." .. tostring(k)
    if #s <= 72 then return s end
    local root = s:match("^[^.]+")
    if #root > 28 then return "…" .. s:sub(-70) end
    local keep = 68 - #root
    local tail = s:sub(-keep)
    if s:sub(-keep - 1, -keep - 1) ~= "." then
        tail = tail:match("^[^.]*%.(.+)$") -- start the end part at a whole key
    end
    if not tail then return "…" .. s:sub(-70) end -- its last key alone is that long
    return root .. ".…." .. tail
end

local MAXDEPTH, SRC_BUDGET = 7, 25000

-- A key named exactly like a module of the same package: what is below it is that module's settings
-- (EllesmereUIDB.profiles.Default.addons.EllesmereUIQuestTracker.* belongs to EllesmereUIQuestTracker, which can be
-- off while EllesmereUI is on).
-- A package that keeps each module's settings under a short key of its own: NaowhForever has them all in
-- NaowhForeverDB (profiles.<name>.qol is NaowhForever_QoL's, auraBuffs NaowhForever_Combat's...). They are the
-- module's: a module turned off (or not there) doesn't do what its settings say.
local MODULE_KEYS = {
    NaowhForever = { qol = "NaowhForever_QoL", topbar = "NaowhForever_QoL", glimmer = "NaowhForever_QoL",
        aurabuffs = "NaowhForever_Combat", threatmeter = "NaowhForever_Combat", swingtimer = "NaowhForever_Combat",
        journeys = "NaowhForever_Utilities", trackingreminder = "NaowhForever_Utilities",
        groupfinder = "NaowhForever_Utilities", instancetracker = "NaowhForever_Utilities",
        statweights = "NaowhForever_BiS", completo = "NaowhForever_Discovery", discovery = "NaowhForever_Discovery",
        bags = "NaowhForever_Bags", market = "NaowhForever_Market", professions = "NaowhForever_Professions",
        journal = "NaowhForever_DungeonJournal", training = "NaowhForever_Training",
        raidtools = "NaowhForever_RaidTools" },
}

local function ModuleOwner(current, k)
    if #k > 64 then return nil end
    local m = ns.inventory.byLower[k:lower()]
    if m and m.name ~= current and ns.Related(m.name, current) then return m.name end
    local keys = MODULE_KEYS[current]
    return keys and keys[norm(k)] or nil
end

-- Addons that decide for others. Two signs, found in tables the settings scan otherwise skips:
--   a choice table in the addon's own settings ("conflicts" = { autoAccept = "monra" }): it picks who does each
--   feature -> scan.coord[category][addon]
--   marks of another addon inside this one's settings (Questie's profile holds "QuestTrackerProOff"): that one
--   changes these settings -> scan.managed["Questie|questAccept"] = "QuestTrackerPro"
local function NoteCoordination(addon, k, t, ctx)
    local nk = norm(k)
    local owner, choice
    if nk:find("conflicts?$") or nk:find("choices?$") then
        owner, choice = addon, true
    else
        local other = ns.MapName(k)
        if other and other ~= addon and not ns.Related(other, addon) then owner = other end
    end
    if not owner then return end
    local here = ctx .. "/" .. nk
    local n = 0
    for key, val in next, t do
        n = n + 1
        if n > 64 then break end
        if type(key) == "string" and #key <= 48 and (not choice or type(val) == "string") then
            local cands = Candidates(norm(key:match("^[^_]+") or key)) -- "autoAccept_eui" -> "autoaccept"
            if cands then
                for j = 1, #cands do
                    local r = cands[j]
                    if CtxOK(r, here) then
                        if choice then
                            scan.coord[r.cat] = scan.coord[r.cat] or {}
                            scan.coord[r.cat][owner] = true
                        else
                            scan.managed[addon .. "|" .. r.cat] = owner
                        end
                    end
                end
            end
        end
    end
end

-- Level by level, the top first: settings sit near the top and data deep down, so a big database
-- (MastercraftDB: node and price data next to settings.tipNodes) spends the budget on its data last.
local function WalkSource(src)
    local queue = { { t = src.root, path = src.label, depth = 0, ctx = norm(src.label):sub(1, 40) } }
    local head, tail = 1, 1
    local nodes = 0
    while head <= tail do
        local fr = queue[head]
        queue[head] = nil
        head = head + 1
        local t = fr.t
        if not scan.visited[t] then
            scan.visited[t] = true
            if type(rawget(t, 0)) ~= "userdata" then -- not a frame
                local keys = {}
                for k in next, t do keys[#keys + 1] = k end
                local isAce = type(rawget(t, "profileKeys")) == "table" and type(rawget(t, "profiles")) == "table"
                local charMap = rawget(t, scan.charAce) ~= nil or rawget(t, scan.charDash) ~= nil
                for i = 1, #keys do
                    local k = keys[i]
                    nodes = nodes + 1
                    if nodes > SRC_BUDGET then return end
                    if type(k) == "string" and (not fr.only or k == fr.only) then
                        local skip = (isAce and k == "profileKeys")
                            or (charMap and k ~= scan.charAce and k ~= scan.charDash and k:find("^[^%-]+ ?%- ?[^%-]+$") ~= nil)
                        if not skip then
                            local v = rawget(t, k)
                            if #k <= 48 then
                                local nk = norm(k)
                                local cands = Candidates(nk)
                                if cands then
                                    local on, vtxt, field = ValueState(v)
                                    if on ~= nil then
                                        local where = PathText(fr.path, field and (k .. "." .. field) or k)
                                        local ref
                                        for j = 1, #cands do
                                            -- nonum: a number under that name is not the switch (TradeSkillMaster
                                            -- keeps a version number next to each setting, by the same name)
                                            local r = cands[j]
                                            if CtxOK(r, fr.ctx) and not (r.nonum and type(v) == "number") then
                                                ref = ref or { label = src.label, keys = KeysOf(fr, k), field = field,
                                                    bool = field ~= nil or type(v) == "boolean" }
                                                -- off: a choice that means the feature is off (TrackByTarget "keep")
                                                local isOn = on
                                                if r.offSet and type(v) == "string" and r.offSet[v:lower()] then
                                                    isOn = false
                                                end
                                                -- onOnly: off, it says nothing (another part, on by default, stays)
                                                if isOn or not r.onOnly then
                                                    -- (a table read by its switch is its module's: Naowh's
                                                    -- instanceTracker.enabled is NaowhForever_Utilities')
                                                    local owner = fr.owner or src.addon
                                                    if field then owner = ModuleOwner(owner, k) or owner end
                                                    AddSetting(owner, r.cat, where, vtxt, isOn, ref, r.master)
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                            local skipT = type(v) == "table" and #k <= 48 and SkipTable(norm(k))
                            if skipT and not scan.visited[v] then NoteCoordination(fr.owner or src.addon, k, v, fr.ctx) end
                            if type(v) == "table" and fr.depth < MAXDEPTH and not scan.visited[v] and not skipT then
                                local child = { t = v, path = fr.path .. "." .. k, depth = fr.depth + 1,
                                    ctx = (fr.ctx .. "/" .. norm(k)):sub(-80), parent = fr, key = k,
                                    owner = ModuleOwner(fr.owner or src.addon, k) or fr.owner }
                                if isAce then -- AceDB: only what this character uses
                                    if k == "profiles" then
                                        local pk = rawget(t, "profileKeys")
                                        child.only = rawget(pk, scan.charAce) or "Default"
                                    elseif k == "char" then child.only = scan.charAce
                                    elseif k == "realm" then child.only = scan.realm
                                    elseif k == "class" then child.only = scan.class
                                    elseif k == "race" then child.only = scan.race
                                    elseif k == "faction" then child.only = scan.faction
                                    elseif k == "factionrealm" then child.only = scan.faction .. " - " .. scan.realm
                                    end
                                end
                                tail = tail + 1
                                queue[tail] = child
                            end
                        end
                    end
                    if i % 64 == 0 then MaybeYield() end
                end
            end
        end
        MaybeYield()
    end
end

local SV_SUFFIX = { "db", "data", "config", "cfg", "conf", "settings", "setting", "options", "option", "opts", "vars",
    "saved", "savedvariables", "sv", "svpc", "dbpc", "profile", "profiles", "prefs", "preferences", "character", "char",
    "account", "global", "store", "storage", "perchar", "percharacter", "database" }

local function HasSvSuffix(nk)
    nk = nk:gsub("%d+$", "")
    for i = 1, #SV_SUFFIX do
        local s = SV_SUFFIX[i]
        if #nk > #s and nk:sub(-#s) == s then return true end
    end
    return false
end

local function GetLib(name)
    local LS = rawget(_G, "LibStub")
    if type(LS) ~= "table" or type(LS.GetLibrary) ~= "function" then return nil end
    local ok, lib = pcall(LS.GetLibrary, LS, name, true)
    return ok and type(lib) == "table" and lib or nil
end

-- saved settings whose name doesn't start with their addon's (the game doesn't tell an addon's SavedVariables)
local SV_OWNER = { leaplusdb = "Leatrix_Plus", leamapsdb = "Leatrix_Maps", mauttab = "MapUtils",
    mauttabpc = "MapUtils" }

local function CollectSources()
    local inv = ns.inventory
    local list, seen = {}, {}
    local function add(addon, root, label)
        if type(root) ~= "table" or seen[root] or type(rawget(root, 0)) == "userdata" then return end
        seen[root] = true
        list[#list + 1] = { addon = addon, root = root, label = label }
    end
    -- 1) Ace addons: their live settings (this character's profile, defaults included)
    local AA = GetLib("AceAddon-3.0")
    if AA and type(AA.addons) == "table" then
        for name, obj in pairs(AA.addons) do
            local addon = type(name) == "string" and ns.MapName(name)
            if addon and type(obj) == "table" then
                local db = rawget(obj, "db")
                if type(db) == "table" then
                    for _, sec in ipairs({ "profile", "global", "char" }) do
                        add(addon, rawget(db, sec), name .. ".db." .. sec)
                    end
                end
            end
        end
    end
    -- 2) the TOC's SavedVariables, when the game tells them
    for _, a in ipairs(inv.list) do
        if a.loaded then
            for _, field in ipairs({ "SavedVariables", "SavedVariablesPerCharacter" }) do
                local v = Meta(a.name, field)
                if v then
                    for n in v:gmatch("[^,%s]+") do add(a.name, rawget(_G, n), n) end
                end
            end
        end
    end
    -- 3) globals that look like saved settings and start with an addon's name (MonraBagSystemDB, QuestieConfig...),
    --    or are known to be its own (SV_OWNER)
    for k, v in pairs(_G) do
        if type(v) == "table" and type(k) == "string" and #k <= 64 then
            local nk = norm(k)
            if HasSvSuffix(nk) or SV_OWNER[nk] then
                local addon = ns.MapName(k)
                if not (addon and inv.byName[addon]) then addon = SV_OWNER[nk] end
                local a = addon and inv.byName[addon]
                if a and a.loaded then add(addon, v, k) end
            end
        end
    end
    return list
end

------------------------------------------------------------------------------------------------ switching things off
-- The table a setting's ref points to, and the key to write: the same walk the scan made (raw keys only).
local function ResolveRoot(label)
    local name, sec = label:match("^(.+)%.db%.(%a+)$")
    if name then
        local AA = GetLib("AceAddon-3.0")
        local obj = AA and type(AA.addons) == "table" and AA.addons[name]
        local db = type(obj) == "table" and rawget(obj, "db")
        local t = type(db) == "table" and rawget(db, sec)
        if type(t) == "table" then return t end
    end
    local t = rawget(_G, label)
    return type(t) == "table" and t or nil
end

local function ResolveSetting(ref)
    local t = ResolveRoot(ref.label)
    if not t then return nil end
    local n = #ref.keys
    for i = 1, n - 1 do
        t = rawget(t, ref.keys[i])
        if type(t) ~= "table" then return nil end
    end
    local k = ref.keys[n]
    if ref.field then
        t = rawget(t, k)
        if type(t) ~= "table" then return nil end
        k = ref.field
    end
    if type(rawget(t, k)) ~= "boolean" then return nil end
    return t, k
end

-- the settings of one addon for one category that can be switched off now
function ns.SwitchableSettings(addon, catKey)
    local out = {}
    local byCat = ns.settings and ns.settings[addon]
    for _, s in ipairs(byCat and byCat[catKey] or {}) do
        if s.on and s.ref and s.ref.bool then out[#out + 1] = s end
    end
    return out
end

local function ChangeKey(addon, catKey) return addon .. "|" .. catKey end

-- this character, for a change of settings that are its own alone: "addon|category@Name-Realm"
local function CharKey()
    local realm = GetRealmName and GetRealmName() or "?"
    return (UnitName("player") or "?") .. "-" .. tostring(realm)
end

-- A change holds here while a switch it turned off is still off on this character (or can't be read). All of them
-- on again, and it doesn't count here: another character's settings (TheSentencedDB is each character's own), put
-- back in the addon's options, or by the addon itself at its load.
local function Holds(ch)
    if type(ch) ~= "table" or type(ch.list) ~= "table" or #ch.list == 0 then return true end
    for _, r in ipairs(ch.list) do
        if type(r) ~= "table" or type(r.label) ~= "string" or type(r.keys) ~= "table" or #r.keys == 0 then
            return true
        end
        local t, k = ResolveSetting(r)
        if not t or rawget(t, k) ~= true then return true end
    end
    return false
end

-- The change in force here for this addon and feature, and its key in AddonOverlapDB.changes: this character's own
-- first, else one for all characters (and those older versions saved, which didn't say whose they were).
function ns.ChangeOf(addon, catKey)
    local key = ChangeKey(addon, catKey)
    local mine = ns.db.changes[key .. "@" .. CharKey()]
    if mine and Holds(mine) then return mine, key .. "@" .. CharKey() end
    local ch = ns.db.changes[key]
    if ch and Holds(ch) then return ch, key end
    return nil
end

-- True when today's rules take none of the switches Addon Overlap turned off there for this feature: an older
-- version took the wrong one (GatherLite's minimap.tooltips is its minimap button's tooltip, not the skill on herb
-- tooltips). The row says so: Undo puts it back. Checked against the rules, not the last scan, which can stop short
-- in a big settings file.
function ns.ChangeStray(change, catKey)
    if type(change) ~= "table" or type(change.list) ~= "table" or #change.list == 0 then return false end
    if not RULES then CompileRules() end
    for _, r in ipairs(change.list) do
        local keys = type(r.keys) == "table" and r.keys or {}
        if #keys == 0 then return false end -- (can't tell)
        -- the parent path as the scan builds it: the source's name, then the keys down to the switch
        local ctx = norm(r.label):sub(1, 40)
        for i = 1, #keys - 1 do ctx = (ctx .. "/" .. norm(keys[i])):sub(-80) end
        local nk = norm(keys[#keys])
        local noisy = false
        for i = 1, #NOISE do
            if nk:find(NOISE[i]) then noisy = true break end
        end
        for _, rule in ipairs(RULES) do
            if rule.cat == catKey and (not noisy or rule.loud) and nk:find(rule.p)
                and not (rule.no and nk:find(rule.no)) and CtxOK(rule, ctx) then
                return false
            end
        end
    end
    return true
end

-- Turns the feature off in that addon's own settings. Remembered, so it can be put back (also after a /reload).
function ns.TurnOff(addon, catKey)
    local done = {}
    for _, s in ipairs(ns.SwitchableSettings(addon, catKey)) do
        local t, k = ResolveSetting(s.ref)
        if t then
            t[k] = false
            s.on, s.v = false, "off"
            done[#done + 1] = { label = s.ref.label, keys = s.ref.keys, field = s.ref.field, path = s.path }
        end
    end
    local n = #done
    if n == 0 then return 0 end
    -- turned off before (a switch the rules found later, Altoholic's ShowTotalItemCount): Undo puts back both
    local old = ns.ChangeOf(addon, catKey)
    for _, r in ipairs(old and old.list or {}) do
        local dup = false
        for _, d in ipairs(done) do
            if d.path == r.path then dup = true end
        end
        if not dup then done[#done + 1] = r end
    end
    -- settings that are this character's alone (QuestTrackerProDB, TheSentencedDB): the change is this character's,
    -- and another character's own settings are not shown as turned off
    local own = true
    for _, d in ipairs(done) do
        if not select(3, ns.ShareInfo(d)) then own = false break end
    end
    local key = ChangeKey(addon, catKey) .. (own and ("@" .. CharKey()) or "")
    ns.db.changes[key] = { list = done, when = time() }
    ns.Analyze()
    return n
end

function ns.TurnBackOn(addon, catKey)
    local ch, key = ns.ChangeOf(addon, catKey)
    if not ch or not key then return 0 end
    local n = 0
    for _, r in ipairs(ch.list) do
        local t, k = ResolveSetting(r)
        if t then
            t[k] = true
            n = n + 1
        end
    end
    ns.db.changes[key] = nil
    local byCat = ns.settings and ns.settings[addon]
    for _, s in ipairs(byCat and byCat[catKey] or {}) do
        for _, r in ipairs(ch.list) do
            if s.path == r.path then s.on, s.v = true, "on" end
        end
    end
    ns.Analyze()
    return n
end

------------------------------------------------------------------------------------------------ muted conflicts
-- Conflicts you keep on purpose: no chat messages about them, the window still lists them. A mute keeps the addons
-- that were in the conflict then, so an addon that joins it later is still reported.
-- AddonOverlapDB.muted[category] = { addons = { names }, when }
local function InMute(list, name)
    for _, m in ipairs(list) do
        if m == name or ns.Related(m, name) then return true end
    end
    return false
end

-- "all": muted, with every one of `names` in it; "part": muted, but not with all of them (the new ones come second);
-- nil: not muted. `book`: another list kept the same way (AddonOverlapDB.dismissed).
function ns.MuteState(catKey, names, book)
    local m = ns.db and (book or ns.db.muted)[catKey]
    if not m then return nil end
    local fresh = {}
    local inv = ns.inventory
    for _, n in ipairs(names) do
        -- (a name that is no installed addon isn't listed in the window either)
        if not InMute(m.addons, n) and not (inv and not inv.byName[n]) then fresh[#fresh + 1] = n end
    end
    if #fresh > 0 then return "part", fresh end
    return "all"
end

function ns.MutedSince(catKey)
    local m = ns.db.muted[catKey]
    return m and m.when
end

function ns.Mute(catKey, names)
    local list = {}
    for i, n in ipairs(names) do list[i] = n end
    ns.db.muted[catKey] = { addons = list, when = time() }
end

function ns.Unmute(catKey)
    ns.db.muted[catKey] = nil
end

-- Dismissed conflicts (AddonOverlapDB.dismissed): you checked them and don't want them in the list. They move to
-- the bottom of the window, grayed, out of the counts and the chat, until another addon starts doing it too.
function ns.DismissState(catKey, names)
    return ns.MuteState(catKey, names, ns.db and ns.db.dismissed or {})
end

function ns.DismissedSince(catKey)
    local d = ns.db.dismissed[catKey]
    return d and d.when
end

function ns.Dismiss(catKey, names)
    local list = {}
    for i, n in ipairs(names) do list[i] = n end
    ns.db.dismissed[catKey] = { addons = list, when = time() }
end

function ns.Restore(catKey)
    ns.db.dismissed[catKey] = nil
end

-- The addons that need this one: they stop too when it is off.
function ns.Dependents(name)
    local out = {}
    for _, a in ipairs(ns.inventory.list) do
        if a.enabled and a.deps[name] then out[#out + 1] = a.name end
    end
    tsort(out)
    return out
end

-- Turns a whole addon off (or back on) in the addon list: for this character or all. Takes effect after /reload.
function ns.SetAddonEnabled(name, enable, allChars)
    local fn = enable and (CA.EnableAddOn or EnableAddOn) or (CA.DisableAddOn or DisableAddOn)
    if not fn then return false end
    local ok
    if allChars then
        ok = pcall(fn, name)
    else
        ok = pcall(fn, name, UnitName("player"))
    end
    if not ok then return false end
    if CA.SaveAddOns then pcall(CA.SaveAddOns) end
    ns.session.offMode[name] = (not enable) and (allChars and "all" or "char") or nil
    local a = ns.inventory.byName[name]
    if a then a.pendingOff = ns.session.offMode[name] end
    ns.session.reloadNeeded = true
    ns.Analyze()
    return true
end

-- The addon that decides who does this feature for `addon` (itself included), when there is one: then its own
-- window is the place to change it, not a direct switch.
function ns.ManagerOf(addon, catKey)
    local inv = ns.inventory
    local function on(name)
        local a = inv and inv.byName[name]
        return a and a.enabled and not a.pendingOff
    end
    local m = ns.managed and ns.managed[addon .. "|" .. catKey]
    if m and on(m) then return m end
    local owners = ns.coord and ns.coord[catKey]
    if not owners then return nil end
    for owner in pairs(owners) do
        if on(owner) then
            if ns.Related(owner, addon) then return owner end
            -- the addons it is written to work with (its OptionalDeps) are the ones it decides for
            local o = inv.byName[owner]
            for dep in pairs(o.optDeps or {}) do
                if dep == addon or ns.Related(dep, addon) then return owner end
            end
        end
    end
    return nil
end

-- Where an addon's own settings open: its page in the game's Settings window, else its chat command.
local function SettingsCategories()
    local SP = rawget(_G, "SettingsPanel")
    if type(SP) ~= "table" then return nil end
    local ok, list = pcall(function()
        if SP.GetAllCategories then return SP:GetAllCategories() end
        local cl = SP.GetCategoryList and SP:GetCategoryList()
        return cl and cl.GetAllCategories and cl:GetAllCategories()
    end)
    return ok and type(list) == "table" and list or nil
end

local function SlashFor(a)
    local want = { norm(a.name), norm(a.title), a.base }
    local best
    for key in pairs(SlashCmdList or {}) do
        local nk = norm(key)
        for _, w in ipairs(want) do
            if #w >= 4 and (nk == w or (#nk >= 4 and (w:sub(1, #nk) == nk or nk:sub(1, #w) == w))) then
                local cmd = rawget(_G, "SLASH_" .. key .. "1")
                if type(cmd) == "string" and (not best or #cmd < #best) then best = cmd end
            end
        end
    end
    return best
end

function ns.FindOptions(name)
    local a = ns.inventory and ns.inventory.byName[name]
    if not a or not a.loaded then return nil end
    local cats = SettingsCategories()
    if cats then
        local want = { [norm(a.name)] = true, [norm(a.title)] = true }
        for _, c in ipairs(cats) do
            local ok, cname = pcall(c.GetName, c)
            if ok and type(cname) == "string" and want[norm(strip(cname))] then
                local ok2, id = pcall(c.GetID, c)
                if ok2 and id then return { id = id, title = a.title } end
            end
        end
    end
    local cmd = SlashFor(a)
    if cmd then return { cmd = cmd, title = a.title } end
    return nil
end

function ns.OpenOptions(name)
    local o = ns.FindOptions(name)
    if not o then
        ns.Print(("could not find %s's options. Look for them in the game's Settings, AddOns tab."):format(name))
        return false
    end
    if o.id and Settings and Settings.OpenToCategory then
        if InCombatLockdown() then
            ns.Print("the Settings window cannot open in combat: try again after the fight.")
            return false
        end
        if pcall(Settings.OpenToCategory, o.id) then return true end
    end
    if o.cmd then
        ns.Print(("%s's options: type |cffffffff%s|r"):format(name, o.cmd))
        return true
    end
    return false
end

-- The saved settings a TOC keeps per character (SavedVariablesPerCharacter: QuestTrackerProDB, TheSentencedDB).
local perCharNames
local function PerCharacter(label)
    if not perCharNames then
        if not ns.inventory then return false end
        perCharNames = {}
        for _, a in ipairs(ns.inventory and ns.inventory.list or {}) do
            local v = Meta(a.name, "SavedVariablesPerCharacter")
            for n in (type(v) == "string" and v or ""):gmatch("[^,%s]+") do perCharNames[n] = true end
        end
    end
    return perCharNames[label] == true
end

-- Who else a setting reaches: a profile several characters use, this character only, or (unknown) probably all.
-- Returns the text, true when other characters get it too, and true when it is this character's alone.
function ns.ShareInfo(ref)
    local root = ResolveRoot(ref.label)
    local keys = ref.keys
    local profile, users
    if PerCharacter(ref.label) then return "this character only", false, true end
    local name, sec = ref.label:match("^(.+)%.db%.(%a+)$")
    if name then
        local AA = GetLib("AceAddon-3.0")
        local db = AA and type(AA.addons) == "table" and type(AA.addons[name]) == "table" and rawget(AA.addons[name], "db")
        if type(db) == "table" then
            if sec == "char" then return "this character only", false, true end
            if sec == "global" then return "all your characters", true end
            local dk = rawget(db, "keys")
            profile = type(dk) == "table" and dk.profile or nil
            local sv = rawget(db, "sv")
            users = type(sv) == "table" and rawget(sv, "profileKeys") or nil
        end
    elseif type(root) == "table" and keys[1] == "profiles" then
        profile = keys[2]
        users = rawget(root, "profileKeys")
    end
    if profile then
        if type(users) ~= "table" then
            return ("profile \"%s\": every character that uses this profile gets the change"):format(profile), true
        end
        local n = 0
        for _, p in pairs(users) do if p == profile then n = n + 1 end end
        if n > 1 then
            return ("profile \"%s\", used by %d of your characters: all of them get the change"):format(profile, n), true
        end
        return ("profile \"%s\", used only by this character so far"):format(profile), false
    end
    local l = ref.label:lower()
    if l:find("char") or l:find("pc$") or keys[1] == "char" then return "this character only", false, true end
    return "probably all your characters (account-wide settings)", true
end

------------------------------------------------------------------------------------------------ listeners (weak hint)
local function FrameOwner(f)
    if type(f) ~= "table" then return nil end
    if f.IsForbidden then
        local ok, forbidden = pcall(f.IsForbidden, f)
        if not ok or forbidden then return nil end
    end
    if f.GetSourceLocation then
        local ok, loc = pcall(f.GetSourceLocation, f)
        if ok and type(loc) == "string" then
            local folder, rest = FolderOf(loc:lower())
            if not folder then return nil end -- the game's own frame
            if folder == SELF or folder:find("^blizzard_") then return nil end
            if not IsLibPath(rest or "") then
                local a = ns.inventory.byLower[folder]
                return a and a.name
            end
        end
    end
    if f.GetName then
        local ok, name = pcall(f.GetName, f)
        if ok and type(name) == "string" then return ns.MapName(name) end
    end
end

local function CollectListeners()
    local out, cache = {}, {}
    local AE = GetLib("AceEvent-3.0")
    local reg = AE and type(AE.events) == "table" and rawget(AE.events, "events")
    for _, c in ipairs(ns.CATEGORIES) do
        for _, e in ipairs(c.hints or {}) do
            local owners = cache[e]
            if not owners then
                owners = {}
                if GetFramesRegisteredForEvent then
                    local ok, frames = pcall(function() return { GetFramesRegisteredForEvent(e) } end)
                    if ok then
                        for _, f in ipairs(frames) do
                            local a = FrameOwner(f)
                            if a then owners[a] = true end
                        end
                    end
                end
                local L = type(reg) == "table" and rawget(reg, e)
                if type(L) == "table" then
                    for obj in pairs(L) do
                        local n = type(obj) == "string" and obj
                            or (type(obj) == "table" and (rawget(obj, "name") or rawget(obj, "moduleName")))
                        local a = type(n) == "string" and ns.MapName(n)
                        if a then owners[a] = true end
                    end
                end
                cache[e] = owners
            end
            for a in pairs(owners) do
                out[c.key] = out[c.key] or {}
                out[c.key][a] = out[c.key][a] or {}
                tinsert(out[c.key][a], e)
            end
        end
    end
    scan.listeners = out
end

------------------------------------------------------------------------------------------------ scan runner
local runner = CreateFrame("Frame")
runner:Hide()

function ns.Scan()
    if ns.scanCo then return end
    ns.BuildInventory()
    if not RULES then CompileRules() end
    candCache = {}
    local me, realm = UnitName("player") or "?", GetRealmName and GetRealmName() or "?"
    local _, class = UnitClass("player")
    local _, race = UnitRace("player")
    scan = {
        visited = {}, settings = {}, listeners = {}, coord = {}, managed = {},
        charAce = me .. " - " .. realm, charDash = me .. "-" .. realm,
        realm = realm, class = class or "", race = race or "", faction = UnitFactionGroup("player") or "",
        sliceStart = debugprofilestop(),
    }
    scan.visited[AddonOverlapDB or scan] = true
    ns.scanProgress.done, ns.scanProgress.total = 0, 0
    ns.scanCo = coroutine.create(function()
        local sources = CollectSources()
        ns.scanProgress.total = #sources
        for i, src in ipairs(sources) do
            ns.scanProgress.done = i
            WalkSource(src)
            MaybeYield()
        end
        CollectListeners()
    end)
    runner:Show()
    if ns.UI and ns.UI.OnProgress then ns.UI.OnProgress() end
end

runner:SetScript("OnUpdate", function(self)
    local co = ns.scanCo
    if not co then self:Hide() return end
    scan.sliceStart = debugprofilestop()
    local ok, err = coroutine.resume(co)
    if not ok then ns.scanError = err end
    if coroutine.status(co) == "dead" then
        ns.scanCo = nil
        self:Hide()
        ns.FinishScan()
    elseif ns.UI and ns.UI.OnProgress then
        ns.UI.OnProgress()
    end
end)

-- What was seen under older rules, checked under today's: Windows, Tooltips and Map drop a record those would not
-- make (a button that is another addon's launcher, a line that is no price, a rare's icon taken for a quest mark).
-- Once a session, after the first scan (Map needs the settings, Windows the launchers addons made at login).
function ns.RecheckSeen()
    local gone = {}
    for _, m in ipairs({ ns.Windows, ns.Tooltips, ns.Map }) do
        local ok, list = pcall(function() return m and m.Recheck and m.Recheck() end)
        for _, k in ipairs(ok and type(list) == "table" and list or {}) do gone[#gone + 1] = k end
    end
    for _, k in ipairs(gone) do
        -- the last "together" note of that category named it: it goes too
        local catKey, name = k:match("^(.-)|(.+)$")
        local s = ns.db.seen[catKey]
        if s and s.clashWith and (" + " .. s.clashWith .. " + "):find(" + " .. name .. " + ", 1, true) then
            s.clash, s.clashWith, s.clashAt, s.clashSample = nil, nil, nil, nil
        end
        -- and so does it in the others' "with" (Plates.lua, Record)
        for _, rec in pairs(s and s.addons or {}) do
            if type(rec.with) == "table" then
                rec.with[name] = nil
                if next(rec.with) == nil then rec.with = nil end
            end
        end
    end
    if #gone > 0 and ns.db.opts.notify ~= false then
        ns.Print(("%d old %s no longer %s today's rules, dropped: %s."):format(#gone, ns.Plural(#gone, "record",
            "records"), #gone == 1 and "fits" or "fit", table.concat(gone, ", "):gsub("|", ": ")))
    end
    return gone
end

function ns.FinishScan()
    ns.settings = scan.settings
    ns.coord, ns.managed = scan.coord, scan.managed
    ns.listeners = scan.listeners
    ns.lastScan = time()
    if not ns.session.rechecked then
        ns.session.rechecked = true
        ns.RecheckSeen()
    end
    ns.Analyze()
    if ns.UI and ns.UI.OnData then ns.UI.OnData(true) end
    if not ns.session.loginReported then
        ns.session.loginReported = true
        local s = ns.summary
        -- the conflicts you muted are left out
        local c = s and s.conflict - s.muted.conflict or 0
        local m = s and s.maybe - s.muted.maybe or 0
        local sim = s and s.similar - s.muted.similar or 0
        if (c > 0 or m > 0) and ns.db.opts.notify ~= false then
            ns.Print(("%d %s, %d %s to check, %d %s. Type |cffffffff/overlap|r.")
                :format(c, ns.Plural(c, "conflict", "conflicts"),
                    m, ns.Plural(m, "automatic action", "automatic actions"),
                    sim, ns.Plural(sim, "group of similar modules", "groups of similar modules")))
        end
    end
end

------------------------------------------------------------------------------------------------ analysis
-- When an addon last did it on its own (AddonOverlapDB.seen[...].addons[addon]), nil when not known. Before 1.5.2
-- only `last` was kept, also set by a call on your click: it tells only for an addon never seen on your click.
function ns.LastAuto(rec)
    if type(rec) ~= "table" then return nil end
    if rec.lastAuto then return rec.lastAuto end
    if (rec.manual or 0) == 0 then return rec.last end
    return nil
end

local RANK = { conflict = 1, maybe = 2, single = 3, none = 4 }

local function Group(list)
    tsort(list, function(x, y)
        if #x.a.name ~= #y.a.name then return #x.a.name < #y.a.name end
        return x.a.name < y.a.name
    end)
    local groups = {}
    for _, e in ipairs(list) do
        local home
        for _, g in ipairs(groups) do
            for _, m in ipairs(g) do
                if ns.Related(e.a.name, m.a.name) then home = g break end
            end
            if home then break end
        end
        if home then home[#home + 1] = e else groups[#groups + 1] = { e } end
    end
    for _, g in ipairs(groups) do
        g.best = -1
        for _, e in ipairs(g) do
            if e.counts and e.level > g.best then g.best = e.level end
        end
        tsort(g, function(x, y)
            if x.level ~= y.level then return x.level > y.level end
            if x.a.loaded ~= y.a.loaded then return x.a.loaded end
            if #x.a.name ~= #y.a.name then return #x.a.name < #y.a.name end
            return x.a.name < y.a.name
        end)
    end
    tsort(groups, function(x, y)
        if x.best ~= y.best then return x.best > y.best end
        return x[1].a.name < y[1].a.name
    end)
    return groups
end

-- the addons one leaves a job to (Categories.lua, leaves): one name or a list of them
local function LeavesTo(to)
    if type(to) == "table" then return to end
    return to and { to } or {}
end

function ns.Analyze()
    local inv = ns.inventory or ns.BuildInventory()
    local db = ns.db
    local opts = db.opts
    local settings, listeners = ns.settings or {}, ns.listeners or {}
    local results = { auto = {}, feature = {} }
    local sum = { conflict = 0, maybe = 0, similar = 0, installed = #inv.list, enabled = 0, dismissed = 0,
        muted = { conflict = 0, maybe = 0, similar = 0 } } -- muted: of those, the ones muted in chat
    for _, a in ipairs(inv.list) do
        if a.enabled then sum.enabled = sum.enabled + 1 end
    end

    for _, cat in ipairs(ns.CATEGORIES) do
        local entries = {}
        local function E(name)
            local a = inv.byName[name] or inv.byLower[tostring(name):lower()]
            if not a then return nil end
            local e = entries[a.name]
            if not e then
                e = { a = a }
                entries[a.name] = e
            end
            return e
        end
        for _, a in ipairs(inv.list) do
            if a.meta[cat.key] then E(a.name).meta = a.meta[cat.key] end
        end
        for name, byCat in pairs(settings) do
            local L = byCat[cat.key]
            local e = L and E(name)
            if e then
                tsort(L, function(x, y) return (x.on and 1 or 0) > (y.on and 1 or 0) end)
                e.settings = L
                local masterOff = false
                for _, s in ipairs(L) do
                    if s.on then e.setOn = true else e.setOff = true end
                    if s.master and not s.on then masterOff = true end
                end
                -- its main switch off: the others don't matter (Mastercraft's nodesWhen = "never")
                if masterOff then e.setOn = nil end
            end
        end
        local seen = db.seen[cat.key]
        if seen and seen.addons then
            for name, rec in pairs(seen.addons) do
                local e = E(name)
                if e then e.action = rec end
            end
        end
        if listeners[cat.key] then
            for name, evs in pairs(listeners[cat.key]) do
                local e = E(name)
                if e then e.events = evs end
            end
        end
        -- An addon that leaves the job to another while that one's own switch is on (cat.leaves): its own switch on
        -- doesn't count then. QuestTrackerPro skips its sale and repair while Monra UI: Bags' own are on (a list:
        -- that addon by its names, old and new).
        for name, to in pairs(cat.leaves or {}) do
            local e = entries[name]
            for _, other in ipairs(e and e.setOn and LeavesTo(to) or {}) do
                local t = entries[other]
                if t and t.setOn and t.a.enabled and not t.a.pendingOff then
                    e.setOn, e.leftTo = nil, other
                    break
                end
            end
        end
        -- An addon that gets what it shows from another alone (cat.needs): while that one isn't loaded, its switch
        -- on doesn't count. TradeSkillMaster has no auction price without TradeSkillMaster_AppHelper.
        for name, need in pairs(cat.needs or {}) do
            local e = entries[name]
            local n = inv.byName[need]
            if e and e.setOn and not (n and n.loaded and not n.pendingOff) then e.setOn, e.lacks = nil, need end
        end

        local list = {}
        for _, e in pairs(entries) do
            -- turned off in the addon's own options: the scan finds its switch for this off. What it showed before
            -- the scan first found it off no longer counts either (AddonOverlapDB.offSeen, dropped when the switch
            -- is found on again)
            local offKey = e.a.name .. "|" .. cat.key
            -- leaving it to another has a date of its own ("QuestTrackerPro|sell>MonraUIBags"): what it did
            -- before that no longer counts either. The date of leaving it to another of its list goes (after a scan).
            for _, other in ipairs(cat.leaves and LeavesTo(cat.leaves[e.a.name]) or {}) do
                if other ~= e.leftTo and ns.settings then db.offSeen[offKey .. ">" .. other] = nil end
            end
            if e.leftTo then
                local leftKey = offKey .. ">" .. e.leftTo
                db.offSeen[leftKey] = db.offSeen[leftKey] or time()
                e.offSince = db.offSeen[leftKey]
                db.offSeen[offKey] = nil -- its switch is on
            else
                -- (lacking the addon it needs is no switch turned off: it gets no date)
                if e.setOff and not e.setOn and not e.lacks then
                    db.offSeen[offKey] = db.offSeen[offKey] or time()
                    e.offSince = db.offSeen[offKey]
                elseif e.setOn or e.lacks or ns.settings then
                    -- on again, or (after a scan) no switch found for it any more: a rule that took the wrong one
                    -- (EllesmereUINameplates' showQuestObjectiveTypeIcon) must not keep its date
                    db.offSeen[offKey] = nil
                end
            end
        end
        -- A module with no switch of its own goes by its package's: EllesmereUIQoL and EllesmereUIBags sell junk by
        -- EllesmereUIDB.autoSellJunk, which the scan finds under EllesmereUI. Off there, and on nowhere in the
        -- package, it is off for them too.
        for _, e in pairs(entries) do
            if not (e.setOn or e.setOff or e.leftTo or e.lacks) then
                local since, via, on
                for _, o in pairs(entries) do
                    if o ~= e and ns.Related(o.a.name, e.a.name) then
                        if o.setOn then on = true end
                        if o.offSince and not o.leftTo and (not since or o.offSince > since) then
                            since, via = o.offSince, o.a.name
                        end
                    end
                end
                if since and not on then e.offSince, e.offVia = since, via end
            end
        end
        for _, e in pairs(entries) do
            -- turned off here: what it did before the next load no longer counts (if it acts again after a
            -- /reload, the switch didn't work)
            e.change = ns.ChangeOf(e.a.name, cat.key)
            e.changeStray = e.change and ns.ChangeStray(e.change, cat.key) or nil
            local acted = e.action and (e.action.auto or 0) > 0
            -- (when it last did it on its own: a click of yours it answered later doesn't make that new)
            local autoAt = acted and ns.LastAuto(e.action) or 0
            if acted and e.change and autoAt <= (e.change.live or math.huge) then
                acted = false
                e.stale = true
            end
            if acted and e.offSince and autoAt <= e.offSince then
                acted = false
                e.stale = true
            end
            -- its switch off (found off, or turned off here), then on its own just once, while you also make it do
            -- this by hand: most likely a key of yours it answered late (DialogueUI's Complete, its own auto turn-in
            -- off). It counts from the second time.
            e.once = nil
            if acted and cat.kind == "auto" and (e.action.manual or 0) > 0 then
                local since = math.max(e.offSince or 0, (e.change and not e.changeStray and e.change.live) or 0)
                local prev = e.action.prevAuto
                if prev == nil and (e.action.auto or 0) >= 2 then prev = math.huge end -- (recorded before 1.5.14)
                if since > 0 and (prev or 0) <= since then
                    acted = false
                    e.once = true
                end
            end
            local lv = 0
            if acted then lv = 3
            elseif e.setOn then lv = cat.weakSv and 1 or 2
            elseif e.setOff or e.offVia or e.leftTo or e.lacks then lv = 0
            elseif e.meta then lv = 1 end
            e.level = lv
            e.counts = e.a.enabled and not e.a.pendingOff and lv >= 1
            if e.a.enabled or opts.disabled then list[#list + 1] = e end
        end
        local groups = Group(list)
        local touched = false -- something here was turned off by Addon Overlap: keep it listed, for Undo
        for _, e in ipairs(list) do
            if e.change or e.a.pendingOff then touched = true end
        end
        local strong, any = 0, 0
        for _, g in ipairs(groups) do
            if g.best >= 2 then strong = strong + 1 end
            if g.best >= 1 then any = any + 1 end
        end
        local status
        if strong >= 2 then status = "conflict"
        elseif any >= 2 then status = "maybe"
        elseif any == 1 then status = "single"
        else status = "none" end
        -- the addons in it, for a mute: every module that counts (addons), one name per package (who)
        local addons, who = {}, {}
        for _, g in ipairs(groups) do
            local lead
            for _, e in ipairs(g) do
                if e.counts then
                    addons[#addons + 1] = e.a.name
                    lead = lead or e.a.name
                end
            end
            if lead then who[#who + 1] = lead end
        end
        local mute, fresh = ns.MuteState(cat.key, addons)
        -- dismissed: a conflict or a possible one you put aside, with no other addon in it since
        local dismissed = (status == "conflict" or status == "maybe") and ns.DismissState(cat.key, addons) == "all"
        tinsert(results[cat.kind], { cat = cat, status = status, groups = groups, n = any, seen = seen,
            touched = touched, addons = addons, who = who, mute = mute, muteNew = fresh, dismissed = dismissed })
        local bucket = status == "conflict" and "conflict"
            or status == "maybe" and (cat.kind == "auto" and "maybe" or "similar") or nil
        if dismissed then
            sum.dismissed = sum.dismissed + 1
        elseif bucket then
            sum[bucket] = sum[bucket] + 1
            if mute == "all" then sum.muted[bucket] = sum.muted[bucket] + 1 end
        end
    end
    for _, k in ipairs({ "auto", "feature" }) do
        tsort(results[k], function(x, y)
            if RANK[x.status] ~= RANK[y.status] then return RANK[x.status] < RANK[y.status] end
            if x.n ~= y.n then return x.n > y.n end
            return x.cat.order < y.cat.order
        end)
    end
    ns.results, ns.summary = results, sum
    return results
end

------------------------------------------------------------------------------------------------ start
function ns.InitDB()
    AddonOverlapDB = type(AddonOverlapDB) == "table" and AddonOverlapDB or {}
    local db = AddonOverlapDB
    db.seen = db.seen or {}
    -- settings Addon Overlap turned off: [addon|category] = { list = {...}, when, live }; "addon|category@Name-Realm"
    -- for settings that are that character's alone
    db.changes = db.changes or {}
    -- live: the first load after it. It writes the switch straight into the addon's settings, and many addons only
    -- go by it after a /reload (Questie keeps the minimap icons it drew): what the addon did before that is old.
    for _, ch in pairs(db.changes) do
        if type(ch) == "table" and not ch.live then ch.live = time() end
    end
    -- (after 1.5.7 a package's module settings became the module's, NaowhForever's qol NaowhForever_QoL's: a switch
    -- turned off here moves with them, for Undo)
    local moves = {}
    for key, ch in pairs(db.changes) do
        local addon, cat = key:match("^(.-)|(.+)$")
        local mods = addon and MODULE_KEYS[addon]
        if mods and type(ch) == "table" and type(ch.list) == "table" then
            local mod
            for _, r in ipairs(ch.list) do
                for _, k in ipairs(type(r) == "table" and type(r.keys) == "table" and r.keys or {}) do
                    mod = mod or (type(k) == "string" and mods[norm(k)]) or nil
                end
            end
            if mod and not db.changes[mod .. "|" .. cat] then moves[#moves + 1] = { key, mod .. "|" .. cat } end
        end
    end
    for _, m in ipairs(moves) do
        db.changes[m[2]], db.changes[m[1]] = db.changes[m[1]], nil
    end
    db.muted = db.muted or {} -- conflicts kept on purpose, no chat messages: [category] = { addons = {...}, when }
    db.dismissed = db.dismissed or {} -- conflicts put aside, at the bottom of the list: [category] = { addons, when }
    db.offSeen = db.offSeen or {} -- [addon|category] = when a scan first found its switch off in its own options
    db.collapsed = db.collapsed or {} -- cards folded in the window to their heading: [category] = true
    db.opts = db.opts or {}
    if db.opts.onlyDup == nil then db.opts.onlyDup = true end
    if db.opts.weak == nil then db.opts.weak = false end
    if db.opts.disabled == nil then db.opts.disabled = false end
    if db.opts.notify == nil then db.opts.notify = true end
    db.since = db.since or time()
    -- A new version of Addon Overlap: what the older one recorded under its own rules goes, and the list of
    -- conflicts starts again. Your choices stay: muted and dismissed cards, the switches it turned off (Undo),
    -- folded cards, the options, and when a switch was first found off.
    local ver = ns.Version(ADDON)
    if ver and db.version ~= ver then
        if db.version or next(db.seen) then
            wipe(db.seen)
            db.since = time()
            ns.session.updated = ver
        end
        db.version = ver
        db.mapRev, db.tipsRev = nil, nil -- the older, partial clean-ups (1.4.1, 1.5.1)
    end
    ns.db = db
end

function ns.OnLogin()
    if not ns.db then ns.InitDB() end
    if ns.session.updated and ns.db.opts.notify ~= false then
        ns.Print(("updated to %s: the list of conflicts starts again, actions are recorded from now.")
            :format(ns.session.updated))
    end
    ns.BuildInventory()
    ns.InstallHooks() -- again: catches functions the game added after this file ran
    C_Timer.After(2, ns.HookOpeners) -- after the other addons' own login code (Baganator's ToggleAllBags)
    SetupKeyboard()
    RefreshPad()
    if ns.MinimapButton then
        local ok, err = pcall(ns.MinimapButton.Init)
        if not ok then ns.Print("could not add the minimap button: " .. tostring(err)) end
    end
    C_Timer.After(12, ns.Scan)
end

local ev = CreateFrame("Frame")
local function Register(e) return pcall(ev.RegisterEvent, ev, e) end
for _, e in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_REGEN_ENABLED", "MERCHANT_SHOW", "MERCHANT_CLOSED",
    "GLOBAL_MOUSE_DOWN", "GLOBAL_MOUSE_UP", "GAME_PAD_BUTTON_DOWN" }) do
    Register(e)
end
for e in pairs(triggerMap) do Register(e) end

ev:SetScript("OnEvent", function(_, e, arg1)
    if e == "GLOBAL_MOUSE_DOWN" or e == "GLOBAL_MOUSE_UP" or e == "GAME_PAD_BUTTON_DOWN" then
        PushInput()
        return
    end
    local cats = triggerMap[e]
    if cats then
        local now = GetTime()
        for i = 1, #cats do
            local k = cats[i]
            trigTime[k] = now
            trigSerial[k] = (trigSerial[k] or 0) + 1
        end
    end
    if e == "MERCHANT_SHOW" then
        merchantOpen = true
    elseif e == "MERCHANT_CLOSED" then
        merchantOpen = false
    elseif e == "ADDON_LOADED" and arg1 == ADDON then
        ns.InitDB()
    elseif e == "PLAYER_LOGIN" then
        ns.OnLogin()
    elseif e == "PLAYER_REGEN_ENABLED" then
        fightEndAt = GetTime()
        SetupKeyboard()
    end
end)

-- Hook now, before the other addons load: an addon that keeps its own copy of a function at load time
-- then keeps the hooked one. (This folder starts with "!" so it loads first.)
ns.InstallHooks()

------------------------------------------------------------------------------------------------ commands
SLASH_ADDONOVERLAP1 = "/overlap"
SLASH_ADDONOVERLAP2 = "/ovl"
SlashCmdList.ADDONOVERLAP = function(msg)
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if not ns.db then ns.InitDB() end
    if msg == "scan" then
        ns.Scan()
        ns.UI.Show()
    elseif msg == "quiet" then
        ns.db.opts.notify = not ns.db.opts.notify
        ns.Print(ns.db.opts.notify and "chat messages on." or "chat messages off (the window still works).")
    elseif msg == "keys" then
        ns.db.opts.keys = ns.db.opts.keys == false
        if not ns.db.opts.keys and keyFrame then
            pcall(keyFrame.EnableKeyboard, keyFrame, false)
            keyFrame:Hide()
            keyFrame = nil
        else
            SetupKeyboard()
        end
        ns.Print(ns.db.opts.keys and "watching your key presses: on."
            or "watching your key presses: off (actions done with a key may now look automatic).")
    elseif msg == "minimap" then
        ns.MinimapButton.Toggle()
    elseif msg == "plates" then
        ns.Plates.Inspect()
    elseif msg == "tips" then
        ns.Tooltips.Inspect()
    elseif msg == "windows" then
        ns.Windows.Inspect()
    elseif msg == "map" then
        ns.Map.Inspect()
    elseif msg == "reminders" then
        ns.Reminders.Inspect()
    elseif msg == "skins" then
        ns.Skins.Inspect()
    elseif msg == "report" then
        ns.UI.ShowCopy(ns.UI.ReportText())
    elseif msg == "reset" then
        wipe(ns.db.seen)
        ns.db.since = time()
        ns.Print("action history cleared.")
        if ns.UI then ns.UI.Refresh() end
    elseif msg == "help" or msg == "?" then
        ns.Print("|cffffffff/overlap|r: open the list  ·  |cffffffff/overlap scan|r: scan again  ·  "
            .. "|cffffffff/overlap quiet|r: chat messages on/off  ·  |cffffffff/overlap reset|r: clear the action history  ·  "
            .. "|cffffffff/overlap keys|r: watching your key presses on/off  ·  "
            .. "|cffffffff/overlap minimap|r: minimap button on/off  ·  "
            .. "|cffffffff/overlap plates|r: what each addon shows over your target  ·  "
            .. "|cffffffff/overlap tips|r: who wrote what on the last herb or ore tooltip, and the prices on the last item  ·  "
            .. "|cffffffff/overlap windows|r: which open windows show a known feature  ·  "
            .. "|cffffffff/overlap map|r: which addon puts which icons on the open map or the minimap  ·  "
            .. "|cffffffff/overlap reminders|r: which addon shows which buff reminder on screen  ·  "
            .. "|cffffffff/overlap skins|r: texts drawn twice on the open game windows, and whose  ·  "
            .. "|cffffffff/overlap report|r: every conflict with its evidence, to copy into a bug report")
        ns.Print(("game functions hooked: %d. Actions recorded since %s."):format(ns.HookCount(), ns.Day(ns.db.since)))
    else
        ns.UI.Toggle()
    end
end

function AddonOverlap_OnCompartmentClick()
    ns.UI.Toggle()
end

function AddonOverlap_OnCompartmentEnter(_, button)
    if not GameTooltip or not button then return end
    GameTooltip:SetOwner(button, "ANCHOR_LEFT")
    GameTooltip:SetText("Addon Overlap")
    GameTooltip:AddLine("Addons doing the same job (auto sell, auto accept...)", 1, 1, 1, true)
    GameTooltip:AddLine("/overlap", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

function AddonOverlap_OnCompartmentLeave()
    if GameTooltip then GameTooltip:Hide() end
end
