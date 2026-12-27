-- Addon Overlap: the game's windows dressed by two addons. A skin hides a window's own text and draws its own copy;
-- another skin that shows the game's text again leaves two copies in one place (EllesmereUI Blizzard Skins+ and
-- Monra UI on the mailbox's "Inbox" tab). When a game window opens and after a click in it (out of combat), the texts
-- on it are compared: the same words drawn twice at almost the same spot, at two looks at least a second apart, are
-- recorded in "Game windows restyled twice" (AddonOverlapDB.seen, like the nameplate marks).
-- Whose: the addon that made each copy; for a copy that is the game's own, the addons that dressed the part it is on
-- (made a texture, a text or a frame on it). One addon's own two copies (a shadow, a glow) don't count, nor a black
-- copy (a shadow), nor two of the game's own, nor one addon's text over the game's own that no other addon dressed
-- (LFG - How It Should Be's "Hyjal" in the group finder): two addons (not one package) or more.
-- /overlap skins lists the texts drawn twice on the open windows now.
local _, ns = ...

local S = {}
ns.Skins = S

local issecret = issecretvalue or function() return false end
local CAT = "skins"
local TICK = 2           -- s between looks
local AFTER_CLICK = 0.4  -- a click can switch a tab: look again once it is up
local STEADY = 1         -- s: seen at two looks at least this far apart (a fade from one label to the other is shorter)
local MAX_NODES = 1500   -- frames and texts read per window
local MAX_TEXT = 60      -- a label, not a sentence
local MIN_W, MIN_H = 200, 150 -- UI px: a window
local NEAR_X, NEAR_Y = 0.75, 0.6 -- how close two copies sit, in text heights
local MAX_UP = 6         -- frames looked at above a text for its maker

------------------------------------------------------------------------------------------------ safe reads
local function Safe(obj, method, ...)
    local fn = type(obj) == "table" and obj[method]
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, obj, ...)
    if not ok or issecret(a) or issecret(b) then return nil end
    return a, b
end

-- all of a method's results, or nil when any is a secret or not a number
local function Nums(obj, method)
    local fn = type(obj) == "table" and obj[method]
    if type(fn) ~= "function" then return nil end
    local t = { pcall(fn, obj) }
    if not t[1] then return nil end
    table.remove(t, 1)
    for i = 1, #t do
        if type(t[i]) ~= "number" or issecret(t[i]) or t[i] ~= t[i] then return nil end
    end
    return t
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

------------------------------------------------------------------------------------------------ which windows
local uiScale = 1

-- "the mailbox" for the game's windows Windows.lua knows, else the frame's name
local function Label(f)
    for _, gw in ipairs(ns.Windows and ns.Windows.GAME_WINDOWS or {}) do
        if rawget(_G, gw[1]) == f then return gw[2] end
    end
    local name = Safe(f, "GetName")
    return type(name) == "string" and name or "a game window"
end

local function KnownName(f)
    for _, gw in ipairs(ns.Windows and ns.Windows.GAME_WINDOWS or {}) do
        if rawget(_G, gw[1]) == f then return true end
    end
    return false
end

-- The game's own windows open now: frames on UIParent the game made, the size of a window, not the whole screen
-- (nor the world map: its labels are many and looked at in Map.lua).
local function Windows()
    uiScale = Safe(UIParent, "GetEffectiveScale") or 1
    local sw, sh = Safe(UIParent, "GetSize")
    local out = {}
    for _, f in ipairs(List(UIParent, "GetChildren")) do
        if f ~= _G.WorldMapFrame and Safe(f, "IsVisible") and not Safe(f, "IsForbidden")
            and Safe(f, "GetFrameStrata") ~= "TOOLTIP" then
            local made = ns.MadeBy and ns.MadeBy(f)
            if made == false or (made == nil and KnownName(f)) then
                local w, h = Safe(f, "GetSize")
                if Num(w, h) and w >= MIN_W and h >= MIN_H
                    and not (Num(sw, sh) and w >= sw * 0.9 and h >= sh * 0.9) then
                    out[#out + 1] = f
                end
            end
        end
    end
    return out
end

------------------------------------------------------------------------------------------------ the texts
-- "|cffffd200Inbox|r " -> "Inbox"; nil for no words
local function Plain(text)
    if type(text) ~= "string" or issecret(text) or #text > 300 then return nil end
    local p = ns.strip(text):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    if p == "" or #p > MAX_TEXT or not p:find("%w") then return nil end
    return p
end

-- who made a text: an addon's name, false for the game's own, nil when it can't be told (then the frames above it)
local function Maker(r, f)
    local o = ns.MadeBy and ns.MadeBy(r)
    if o ~= nil then return o end
    local p = f
    for _ = 1, MAX_UP do
        if type(p) ~= "table" or p == UIParent then return nil end
        o = ns.MadeBy(p)
        if o ~= nil then return o end
        p = Safe(p, "GetParent")
    end
end

-- Where the words of a text are drawn, in UIParent's units: their middle and height (a text box can be wider than
-- its words: they sit at its left, middle or right).
local function Spot(r, f)
    local rect = Nums(r, "GetRect")
    if not rect or #rect < 4 then return nil end
    local l, b, w, h = rect[1], rect[2], rect[3], rect[4]
    local tw = Safe(r, "GetUnboundedStringWidth")
    if not Num(tw) or tw <= 0 then tw = Safe(r, "GetStringWidth") end
    local th = Safe(r, "GetStringHeight")
    if not Num(tw, th) or tw <= 0 or th <= 0 then return nil end
    if w > 0 and tw > w then tw = w end
    if h > 0 and th > h then th = h end
    local jh, jv = Safe(r, "GetJustifyH"), Safe(r, "GetJustifyV")
    local x = jh == "LEFT" and l + tw / 2 or jh == "RIGHT" and l + w - tw / 2 or l + w / 2
    local y = jv == "TOP" and b + h - th / 2 or jv == "BOTTOM" and b + th / 2 or b + h / 2
    local es = Safe(r, "GetEffectiveScale") or Safe(f, "GetEffectiveScale")
    local k = (Num(es) and es or uiScale) / uiScale
    return x * k, y * k, th * k
end

-- a text you can see: shown, not see-through, not black (a shadow under another copy)
local function Seen(r, f)
    if not Safe(r, "IsVisible") then return false end
    if (Safe(r, "GetAlpha") or 1) <= 0.05 or (Safe(f, "GetEffectiveAlpha") or 1) <= 0.05 then return false end
    local c = Nums(r, "GetTextColor")
    if c and #c >= 3 then
        if (c[4] or 1) <= 0.05 then return false end
        if math.max(c[1], c[2], c[3]) < 0.15 then return false end
    end
    return true
end

-- Every text you can see on a window: { r, f, text, x, y, h, maker }.
local function Texts(win)
    local out, queue, head, tail, n = {}, { win }, 1, 1, 0
    while head <= tail and n < MAX_NODES do
        local f = queue[head]
        queue[head] = nil
        head = head + 1
        n = n + 1
        for _, r in ipairs(List(f, "GetRegions")) do
            n = n + 1
            if Safe(r, "GetObjectType") == "FontString" and Seen(r, f) then
                local text = Plain((Safe(r, "GetText")))
                local x, y, h
                if text then x, y, h = Spot(r, f) end
                if x then
                    out[#out + 1] = { r = r, f = f, text = text, x = x, y = y, h = h, maker = Maker(r, f) }
                end
            end
        end
        for _, c in ipairs(List(f, "GetChildren")) do
            if Safe(c, "IsVisible") and not Safe(c, "IsForbidden") then
                tail = tail + 1
                queue[tail] = c
            end
        end
    end
    return out
end

-- the addons that dressed a part of a window: made a texture or text on it you can see, or a frame in it
local function Dressers(f, out)
    for _, r in ipairs(List(f, "GetRegions")) do
        if Safe(r, "IsVisible") and (Safe(r, "GetAlpha") or 1) > 0.05 then
            local o = ns.MadeBy(r)
            if type(o) == "string" then out[o] = true end
        end
    end
    for _, c in ipairs(List(f, "GetChildren")) do
        if Safe(c, "IsVisible") then
            local o = ns.MadeBy(c)
            if type(o) == "string" then out[o] = true end
        end
    end
end

------------------------------------------------------------------------------------------------ twice
-- The texts drawn twice on a window: { text, a, b, owners = { addon, ... }, dressed = { addon = true } }.
local function Twice(win)
    local byText = {}
    for _, t in ipairs(Texts(win)) do
        byText[t.text] = byText[t.text] or {}
        table.insert(byText[t.text], t)
    end
    local out = {}
    for text, list in pairs(byText) do
        for i = 1, #list - 1 do
            for j = i + 1, #list do
                local a, b = list[i], list[j]
                local h = math.max(a.h, b.h, 8)
                if a.r ~= b.r and math.abs(a.x - b.x) <= h * NEAR_X and math.abs(a.y - b.y) <= h * NEAR_Y
                    and a.maker ~= nil and b.maker ~= nil and (a.maker or b.maker) then
                    local same = type(a.maker) == "string" and type(b.maker) == "string" and ns.Related(a.maker, b.maker)
                    if not same then
                        -- an addon's copy is its own; for the game's own copy, whoever dressed the part it is on
                        local set, dressed = {}, {}
                        for _, t in ipairs({ a, b }) do
                            if type(t.maker) == "string" then set[t.maker] = true
                            else Dressers(t.f, dressed) end
                        end
                        for o in pairs(dressed) do set[o] = true end
                        local owners = {}
                        for o in pairs(set) do owners[#owners + 1] = o end
                        table.sort(owners)
                        out[#out + 1] = { text = text, a = a, b = b, owners = owners, dressed = dressed }
                    end
                end
            end
        end
    end
    table.sort(out, function(x, y) return x.text < y.text end)
    return out
end
S.Twice = Twice -- (tests)

------------------------------------------------------------------------------------------------ looking
local first = {}      -- key (window + text + addons) -> when it was first seen
local keyWin = {}     -- key -> its window
local openBefore = setmetatable({}, { __mode = "k" }) -- the windows open at the last look
local again = setmetatable({}, { __mode = "k" })      -- windows with a text seen once: looked at once more

-- A window is read when it opens, after a click (`all`: a tab can switch), and once more for a text seen twice at
-- the last look; one left open is not read again.
function S.Look(all)
    if InCombatLockdown() or not ns.db or ns.db.opts.screen == false or not ns.inventory or not ns.RecordSighting
        or not (ns.catByKey and ns.catByKey[CAT]) then
        return
    end
    local now, openNow, read, seenNow = GetTime(), setmetatable({}, { __mode = "k" }), {}, {}
    for _, win in ipairs(Windows()) do
        openNow[win] = true
        if all or not openBefore[win] or again[win] then
            again[win], read[win] = nil, true
            local label = Label(win)
            for _, d in ipairs(Twice(win)) do
                -- two addons at least: one addon's own text over the game's it didn't hide is no second skin
                if #ns.DistinctAddons(d.owners) >= 2 then
                    local key = "skin:" .. label .. ":" .. d.text .. ":" .. table.concat(d.owners, "+")
                    seenNow[key], keyWin[key] = true, win
                    first[key] = first[key] or now
                    if now - first[key] >= STEADY then
                        local samples = {}
                        for _, o in ipairs(d.owners) do samples[o] = ('"%s" drawn twice'):format(d.text) end
                        ns.RecordSighting(CAT, d.owners, samples, label, key, label)
                    else
                        again[win] = true
                    end
                end
            end
        end
    end
    openBefore = openNow
    -- gone from a window read now, or its window closed: it starts over
    for key in pairs(first) do
        local win = keyWin[key]
        if (read[win] and not seenNow[key]) or not openNow[win] then first[key], keyWin[key] = nil, nil end
    end
end

do
    local function Tick()
        pcall(S.Look)
        C_Timer.After(TICK, Tick)
    end
    local pending
    local ev = CreateFrame("Frame")
    pcall(ev.RegisterEvent, ev, "PLAYER_LOGIN")
    pcall(ev.RegisterEvent, ev, "GLOBAL_MOUSE_UP")
    ev:SetScript("OnEvent", function(_, e)
        if e == "PLAYER_LOGIN" then
            C_Timer.After(15, Tick) -- after the first scan
        elseif not pending and not InCombatLockdown() then
            pending = true
            C_Timer.After(AFTER_CLICK, function()
                pending = nil
                pcall(S.Look, true)
            end)
        end
    end)
end

------------------------------------------------------------------------------------------------ /overlap skins
-- The texts drawn twice on the open windows now, and whose each copy is: to check by eye what is counted.
function S.Inspect()
    local wins, any = Windows(), false
    if #wins == 0 then
        ns.Print("no game window is open. Open one (the mailbox, the character window) and type "
            .. "|cffffffff/overlap skins|r again.")
        return
    end
    for _, win in ipairs(wins) do
        for _, d in ipairs(Twice(win)) do
            if not any then ns.Print("texts drawn twice on the open game windows:") end
            any = true
            local function who(t) return type(t.maker) == "string" and t.maker or "the game's own" end
            local dressed = {}
            for o in pairs(d.dressed) do dressed[#dressed + 1] = o end
            table.sort(dressed)
            ns.Print(('  |cffffd200%s|r: "%s" from %s and %s%s%s'):format(Label(win), d.text, who(d.a), who(d.b),
                #dressed > 0 and (" (the game's dressed by " .. table.concat(dressed, ", ") .. ")") or "",
                #ns.DistinctAddons(d.owners) < 2 and " |cff8c8c8c- one addon only: not counted|r" or ""))
        end
    end
    if not any then
        ns.Print(("no text drawn twice on the open game %s (%d)."):format(ns.Plural(#wins, "window", "windows"),
            #wins))
    end
end
