---@diagnostic disable: undefined-global
-- What the Addon Overlap window shows for each screenshot, from the real addon code run on a character's saved data:
-- UI.BuildBlocks, the Turn off / Disable dialogs (UI.Confirm) and UI.ReportText, written as JSON for render.js.
--   luajit dump.lua <addon dir> <WTF account dir> <AddOns dir> <realm folder> <character folder> <out.json>
--     [installed enabled]
-- installed / enabled: the counts the game shows at the top (this harness lists more folders than the game counts).
local DIR, W, AO, REALM, CHAR, OUT = arg[1], arg[2], arg[3], arg[4], arg[5], arg[6]
assert(OUT, "usage: luajit dump.lua <addon dir> <WTF account dir> <AddOns dir> <realm> <character> <out.json>")
local INSTALLED, ENABLED = tonumber(arg[7]), tonumber(arg[8])
local ADDON = "!AddonOverlap"

------------------------------------------------------------------------------------------------ the game, stubbed
local now = 1000
function GetTime() return now end
function time() return os.time() end
date = os.date
function debugprofilestop() return os.clock() * 1000 end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
tinsert = table.insert
function debugstack() return "" end
local timers = {}
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local frames = {}
function CreateFrame()
    local f = { scripts = {}, events = {} }
    function f:SetScript(name, fn) self.scripts[name] = fn end
    function f:RegisterEvent(e) self.events[e] = true end
    frames[#frames + 1] = f
    return setmetatable(f, { __index = function() return function() end end })
end
local function fire(e, ...)
    for _, f in ipairs(frames) do
        if f.events[e] and f.scripts.OnEvent then f.scripts.OnEvent(f, e, ...) end
    end
end
function hooksecurefunc() end
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
SlashCmdList = {}
-- the character folder is "<realm>-<name>"
function UnitName() return CHAR:match("%-(.+)$") or CHAR end
function GetRealmName() return CHAR:match("^(.-)%-") or REALM end
function UnitClass() return "Hunter", "HUNTER" end
function UnitRace() return "Dwarf", "Dwarf" end
function UnitFactionGroup() return "Alliance" end
function InCombatLockdown() return false end

-- the TOC fields of a folder's addon
local function ReadToc(folder)
    local f = io.open(AO .. "/" .. folder .. "/" .. folder .. ".toc")
    if not f then
        local q = io.popen('ls "' .. AO .. "/" .. folder .. '"')
        for n in q:lines() do
            if not f and n:match("%.toc$") then f = io.open(AO .. "/" .. folder .. "/" .. n) end
        end
        q:close()
    end
    if not f then return nil end
    local a = { folder, folder, "", meta = {} }
    for line in f:lines() do
        local k, v = line:match("^##%s*([%w%-]+):%s*(.-)%s*$")
        if k then
            a.meta[k] = v
            if k == "Title" then a[2] = v
            elseif k == "Notes" then a[3] = v
            elseif k == "Dependencies" or k == "RequiredDeps" then a.deps = v end
        end
    end
    f:close()
    return a
end

-- which addons are on for this character
local state = {}
for line in io.lines(W .. "/" .. REALM .. "/" .. CHAR .. "/AddOns.txt") do
    local n, s = line:match("^(.-): (%a+)")
    if n then state[n] = s end
end
local ADDONS = {}
local p = io.popen('ls "' .. AO .. '"')
for folder in p:lines() do
    if folder ~= ADDON then
        local a = ReadToc(folder)
        if a then
            a.on = state[folder] ~= "disabled"
            ADDONS[#ADDONS + 1] = a
        end
    end
end
p:close()
-- an addon whose required addon is off doesn't load (DEP_DISABLED)
local byN = {}
for _, a in ipairs(ADDONS) do byN[a[1]] = a end
for _ = 1, 3 do
    for _, a in ipairs(ADDONS) do
        for d in (a.deps or ""):gmatch("[^,%s]+") do
            if not (byN[d] and byN[d].on) then a.on = false end
        end
    end
end
local function find(name) for _, a in ipairs(ADDONS) do if a[1] == name then return a end end end
C_AddOns = {
    GetNumAddOns = function() return #ADDONS end,
    GetAddOnInfo = function(i) local a = ADDONS[i] return a[1], a[2], a[3], a.on, (not a.on) and "DISABLED" or nil end,
    GetAddOnMetadata = function(name, field) local a = find(name) return a and a.meta[field] end,
    IsAddOnLoaded = function(name) local a = find(name) return a and a.on or false end,
    GetAddOnEnableState = function(name) local a = find(name) return a and a.on and 2 or 0 end,
    GetAddOnDependencies = function(name)
        local a = find(name)
        if a and a.deps then
            local t = {} for d in a.deps:gmatch("[^,%s]+") do t[#t + 1] = d end
            return unpack(t)
        end
    end,
    GetAddOnOptionalDependencies = function() end,
}

-- the saved settings (a file LuaJIT can't load is left out: see the fallbacks below)
local function loadDir(d)
    local q = io.popen('ls "' .. d .. '"')
    for f in q:lines() do
        if f:match("%.lua$") then
            local chunk = loadfile(d .. "/" .. f)
            if chunk then pcall(chunk) end
        end
    end
    q:close()
end
loadDir(W .. "/SavedVariables")
loadDir(W .. "/" .. REALM .. "/" .. CHAR .. "/SavedVariables")
-- too big for LuaJIT (too many constants): their switches, as saved in the game
All4OneData = All4OneData or { opt = { muteOthers = true, netUse = true, scanHint = true, tooltip = false,
    netShare = true, minimap = {}, limit = 100, castTime = false, gatherInfo = false, chatVerbose = false,
    autoScan = true, netMessage = true } }
MastercraftDB = MastercraftDB or { settings = { tipPrice = false, tipVendor = false, tipCost = false, tipCrafted = true,
    tipNodes = true, nodesMinimap = true, nodesWhen = "never", nodesMapButton = true } }
-- only the saved settings of addons that are on for this character are in the game
for _, a in ipairs(ADDONS) do
    if not a.on then
        for _, field in ipairs({ "SavedVariables", "SavedVariablesPerCharacter" }) do
            for n in (a.meta[field] or ""):gmatch("[^,%s]+") do _G[n] = nil end
        end
    end
end

-- the game's version, from the install's .build.info (the WoW Forever line)
local GAME_VERSION, GAME_BUILD = "?", "?"
do
    local f = io.open(AO .. "/../../../.build.info")
    if f then
        local head, col
        for line in f:lines() do
            local fields = {}
            for v in (line .. "|"):gmatch("(.-)|") do fields[#fields + 1] = v end
            if not head then
                head = fields
                for i, h in ipairs(head) do if h:match("^Version!") then col = i end end
            elseif col and line:find("|wowf", 1, true) and fields[col] then
                GAME_VERSION, GAME_BUILD = fields[col]:match("^(.*)%.(%d+)$")
            end
        end
        f:close()
    end
end
local SELF = ReadToc(ADDON) or { meta = {} }

-- the rest of the game the other files touch at load
UIParent, WorldFrame, Minimap = CreateFrame(), CreateFrame(), CreateFrame()
GameTooltip = CreateFrame()
UISpecialFrames = {}
function CreateFont() return setmetatable({}, { __index = function() return function() end end }) end
function GetBuildInfo() return GAME_VERSION or "?", GAME_BUILD or "?", "", tonumber(SELF.meta.Interface) or 0 end
function GetLocale() return "enUS" end
function issecretvalue() return false end
-- LibDataBroker isn't loaded here: the launchers two of these addons make in the game
local OBJ = { ForeverDungeonJournal = { type = "launcher", text = "DungeonJournal" },
    WhatsTrainingMinimap = { type = "launcher", text = "What can I train?" } }
local LDB = { DataObjectIterator = function() return pairs(OBJ) end }
LibStub = setmetatable({ GetLibrary = function(_, n) if n == "LibDataBroker-1.1" then return LDB end end },
    { __call = function(self, n) return self:GetLibrary(n) end })

------------------------------------------------------------------------------------------------ the addon
local ns = {}
for _, file in ipairs({ "Categories.lua", "Hints.lua", "Core.lua", "UI.lua", "Minimap.lua", "Plates.lua", "Tooltips.lua",
    "Windows.lua", "Map.lua", "Reminders.lua", "Skins.lua" }) do
    local ok, err = pcall(assert(loadfile(DIR .. "/" .. file)), ADDON, ns)
    if not ok then print("LOAD " .. file .. ": " .. tostring(err)) end
end
fire("ADDON_LOADED", ADDON)
ns.BuildInventory()
ns.Scan()
local guard = 0
while ns.scanCo and guard < 1000000 do
    guard = guard + 1
    for _, f in ipairs(frames) do
        if f.scripts.OnUpdate then f.scripts.OnUpdate(f, 0.01) end
    end
end
assert(not ns.scanError, tostring(ns.scanError))

------------------------------------------------------------------------------------------------ JSON
local function esc(s)
    return (s:gsub('[%c"\\]', function(c)
        if c == '"' then return '\\"' elseif c == "\\" then return "\\\\" elseif c == "\n" then return "\\n"
        elseif c == "\t" then return "\\t" else return ("\\u%04x"):format(c:byte()) end
    end))
end
local function enc(v)
    local t = type(v)
    if t == "string" then return '"' .. esc(v) .. '"'
    elseif t == "number" then return tostring(v)
    elseif t == "boolean" then return v and "true" or "false"
    elseif t == "table" then
        if #v > 0 or next(v) == nil then
            local o = {}
            for i = 1, #v do o[i] = enc(v[i]) end
            return "[" .. table.concat(o, ",") .. "]"
        end
        local o = {}
        for k, x in pairs(v) do
            if type(x) ~= "function" then o[#o + 1] = '"' .. esc(tostring(k)) .. '":' .. enc(x) end
        end
        return "{" .. table.concat(o, ",") .. "}"
    end
    return "null"
end

------------------------------------------------------------------------------------------------ the shots
local UI = ns.UI
-- a button as render.js needs it: its label and style
local function act(a) return a and { label = a[1], style = a[4] } or nil end
local function blocksJSON(blocks)
    local out = {}
    for _, b in ipairs(blocks) do
        local c = {}
        for k, v in pairs(b) do
            if k == "mute" or k == "dismiss" then c[k] = act(v)
            elseif k == "actions" then
                c.actions = {}
                for i, a in ipairs(v) do c.actions[i] = act(a) end
            elseif type(v) ~= "function" then c[k] = v end
        end
        out[#out + 1] = c
    end
    return out
end
-- a dialog is kept, not shown
local captured
UI.Confirm = function(text, buttons, border)
    local bl = {}
    for i, b in ipairs(type(text) == "table" and text or { text }) do
        bl[i] = type(b) == "string" and { text = b } or b
    end
    local bt = {}
    for i, b in ipairs(buttons) do bt[i] = { label = b[1], width = b[2] or 120 } end
    captured = { blocks = bl, buttons = bt, border = border or { 1, 0.5, 0.2, 0.9 } }
end
ns.lastScan = time()
local Version = ns.Version
ns.Version = function(n)
    if n == ADDON then return SELF.meta.Version end
    return Version(n)
end
local Analyze = ns.Analyze
ns.Analyze = function(...)
    local r = Analyze(...)
    if ns.summary and INSTALLED then ns.summary.installed, ns.summary.enabled = INSTALLED, ENABLED or INSTALLED end
    return r
end

local shots = {}
local function base()
    local o = ns.db.opts
    o.help, o.weak, o.disabled, o.onlyDup = false, false, false, true
    wipe(ns.db.collapsed)
    ns.session.reloadNeeded = false
    captured = nil
end
local function collapseAll(except)
    for _, cat in ipairs(ns.CATEGORIES) do
        if not (except and except[cat.key]) then ns.db.collapsed[cat.key] = true end
    end
end
-- presses the button `label` of addon `name` in card `catKey`; false when there is none
local function press(blocks, catKey, name, label)
    local inCard
    for _, b in ipairs(blocks) do
        if b.kind == "head" then inCard = b.catKey == catKey end
        if inCard and b.kind == "entry" and b.name:find(name, 1, true) then
            for _, a in ipairs(b.actions or {}) do
                if a[1] == label then a[3]() return true end
            end
        end
    end
    return false
end
-- view: scroll = { card = key } / { section = title } / { bottom = true }; press = { catKey, addon, button };
-- report = true (the Copy report window)
local function shot(name, setup, view)
    base()
    if setup then setup() end
    ns.Analyze()
    local blocks = UI.BuildBlocks()
    local overlay
    if view and view.press then
        if not press(blocks, view.press[1], view.press[2], view.press[3]) then
            print(("skipped %s: no %s button for %s in %s"):format(name, view.press[3], view.press[2], view.press[1]))
            return
        end
        overlay = { confirm = captured }
    elseif view and view.report then
        overlay = { copy = UI.ReportText() }
    end
    local s = ns.summary
    local folded = false
    for _, b in ipairs(blocks) do if b.kind == "head" and b.folded then folded = true end end
    local o = ns.db.opts
    shots[#shots + 1] = {
        name = name, blocks = blocksJSON(blocks), overlay = overlay or false,
        scroll = view and view.scroll or false,
        chips = { s.conflict, s.maybe, s.similar },
        info1 = ("|cffffffff%d|r addons installed  ·  |cffffffff%d|r enabled"):format(s.installed, s.enabled),
        info2 = ("Last scan %s  ·  actions recorded since %s"):format(date("%H:%M", ns.lastScan), ns.Day(ns.db.since)),
        help = o.help and "Hide help" or "Help", fold = folded and "Expand all" or "Collapse all",
        reload = ns.session.reloadNeeded and true or false,
        checks = { o.onlyDup and true or false, o.weak and true or false, o.disabled and true or false },
    }
end

-- The cards and buttons below are those of the character the images were first made from: another one may need
-- others (a shot whose button is missing is skipped).
shot("01-conflicts-overview", function() collapseAll() end)
shot("02-coordinates-conflict", function() collapseAll({ mapCoords = true, rankTips = true }) end,
    { scroll = { card = "rankTips" } })
shot("03-turn-off-dialog", function() collapseAll({ mapCoords = true }) end,
    { press = { "mapCoords", "OpenMap", "Turn off" }, scroll = { card = "mapCoords" } })
shot("04-disable-dialog", function() collapseAll({ sell = true }) end,
    { press = { "sell", "EllesmereUI", "Disable" }, scroll = { card = "sell" } })
shot("05-help", function() ns.db.opts.help = true collapseAll() end)
shot("06-weak-hints-disabled-addons", function()
    local o = ns.db.opts
    o.weak, o.disabled, o.onlyDup = true, true, false
    collapseAll({ questAccept = true, questTurnIn = true, mail = true, resurrect = true, confirmBind = true })
end, { scroll = { card = "questAccept" } })
shot("07-copy-report", function() collapseAll() end, { report = true })
shot("08-dismissed", function() collapseAll({ mapIcons = true }) end, { scroll = { bottom = true } })

local f = assert(io.open(OUT, "wb"))
f:write(enc({ shots = shots }))
f:close()
print(("%d shots"):format(#shots))
