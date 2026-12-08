-- Addon Overlap: the same thing twice on the tooltip of a herb or ore node. Several addons add the skill a node
-- needs: Mastercraft "Requires 245 (you have 207)", SkillUpForever "Mining 245", EllesmereUI "Mining (245)".
-- On the game's tooltip of a thing in the world it notes which addon wrote each line: the code that called AddLine /
-- AddDoubleLine, or SetText on a line it changed. Once the tooltip is up, one number (two digits or more) written by
-- two addons is recorded like the nameplate marks (AddonOverlapDB.seen) and listed in the window.
-- /overlap tips lists who wrote what on the last such tooltip.
local _, ns = ...

local T = {}
ns.Tooltips = T

local issecret = issecretvalue or function() return false end
local MAX_LINES = 40
local RECOUNT = 300 -- the same node counts again after 5 minutes (or at once when more addons wrote on it)
local CHECK_AT = { 0.25, 1.5 } -- seconds after the tooltip is up: a line can come late
local tip = GameTooltip
local countedTip = {} -- node name -> { n = addons counted, at = time }
local refills = 0 -- times the game filled the tooltip again while it was up

-- the tooltip on screen: { node = true when it is a thing in the world, data = the game's TooltipData,
-- by = { L3 = "Mastercraft", R3 = ... } who wrote each line's left / right text, changed = { L2 = true } }
local session
local last -- what the last node tooltip showed, for /overlap tips

local function Plain(s)
    if type(s) ~= "string" or issecret(s) then return nil end
    return ns.strip(s)
end

-- A thing in the world (a herb, a vein, a chest): not a unit, an item or an addon's own tooltip.
local function IsNode()
    local ok, data = pcall(tip.GetTooltipData, tip)
    if ok and type(data) == "table" and not issecret(data.type) and data.type ~= nil then
        local TYPE = Enum and Enum.TooltipDataType
        return (TYPE and data.type == TYPE.Object) and true or false, data
    end
    -- no tooltip data in this client: the game's own tooltip of what is under the mouse, not a unit
    local okO, owner = pcall(tip.GetOwner, tip)
    if not okO or (owner ~= UIParent and owner ~= WorldFrame) then return false end
    local okU, unit = pcall(UnitExists, "mouseover")
    if not okU or unit then return false end
    return true, nil
end

-- The addon whose code wrote it, or nil: the game filling its tooltip (also when an addon asked it to), no addon.
-- Second value when nil: the nearest file on the stack ("SharedXML/Tooltip/TooltipDataRules.lua:20"), for /overlap tips.
local function Writer()
    local stack = debugstack(2, 30, 0)
    if type(stack) ~= "string" then return nil end
    local via
    for line in stack:gmatch("[^\n]+") do
        if not via then
            local loc = line:match("([%w_%-%./!]+%.lua:%d+)")
            if loc and not loc:find("!AddonOverlap", 1, true) then
                via = (loc:gsub("^Interface/AddOns/", ""):gsub("^Interface/", ""))
            end
        end
        local low = line:lower()
        if low:find("tooltipdata", 1, true) or low:find("tooltipinfo", 1, true) then return nil, via end
        local who = ns.OwnerOfLocation(line)
        if type(who) == "string" then return who end
    end
    return nil, via
end

local function Session()
    if session then return session end
    if InCombatLockdown() or not ns.db or ns.db.opts.tips == false then return nil end
    local node, data = IsNode()
    session = { node = node, data = data, by = {}, changed = {}, via = {} }
    return session
end

------------------------------------------------------------------------------------------------ looking
local function Numbers(text, into, minus)
    for n in text:gmatch("%d+") do
        if #n >= 2 and #n <= 6 and not (minus and minus[n]) then into[n] = true end
    end
end

-- One tooltip: which number two addons both wrote, and what each wrote with it.
function T.Check(s)
    local n = math.min(tip:NumLines(), MAX_LINES)
    local first = _G.GameTooltipTextLeft1
    local title = first and Plain(first:GetText())
    if not title or title == "" then return end
    local byNum, report = {}, {}
    for i = 1, n do
        for _, side in ipairs({ "L", "R" }) do
            local fs = _G[(side == "L" and "GameTooltipTextLeft" or "GameTooltipTextRight") .. i]
            local text = fs and fs:IsShown() and Plain(fs:GetText())
            if text and text ~= "" then
                local key = side .. i
                local who = s.by[key]
                report[#report + 1] = { who = who, changed = s.changed[key], text = text, via = not who and s.via[key] or nil }
                if who and i > 1 then
                    -- a line the game wrote and an addon changed: only the numbers the addon added
                    local before
                    local d = s.changed[key] and s.data and type(s.data.lines) == "table" and s.data.lines[i]
                    local orig = type(d) == "table" and Plain(side == "L" and d.leftText or d.rightText)
                    if orig then
                        before = {}
                        Numbers(orig, before)
                    end
                    local nums = {}
                    Numbers(text, nums, before)
                    for num in pairs(nums) do
                        byNum[num] = byNum[num] or {}
                        byNum[num][who] = byNum[num][who] or text
                    end
                end
            end
        end
    end
    last = { title = title, lines = report, at = time(), refills = refills }
    -- the number most addons wrote
    local best, bestOwners, bestN = nil, nil, 0
    for num, map in pairs(byNum) do
        local owners = {}
        for o in pairs(map) do owners[#owners + 1] = o end
        local d = #ns.DistinctAddons(owners)
        if d >= 2 and d > bestN then best, bestOwners, bestN = num, owners, d end
    end
    if not best then return end
    last.shared = best
    -- the tooltip counts once in 5 minutes; again at once when more addons wrote on it than were counted (a line
    -- that came late, or the game filling the tooltip again without one addon's line)
    local now, key = time(), "tip:" .. title
    local prev = countedTip[title]
    if prev and now - prev.at < RECOUNT then
        if bestN <= prev.n then return end
        key = key .. "#" .. bestN
    end
    countedTip[title] = { n = bestN, at = now }
    ns.RecordSighting("nodeTips", bestOwners, byNum[best], title, key, "the tooltip of " .. title)
end

local function Schedule(s)
    if s.scheduled then return end
    s.scheduled = true
    for _, delay in ipairs(CHECK_AT) do
        C_Timer.After(delay, function()
            if session == s and tip:IsShown() then pcall(T.Check, s) end
        end)
    end
end

------------------------------------------------------------------------------------------------ hooks
local hooked = {} -- a line's font string -> "L3" (left text of line 3)

local function OnSetText(fs)
    local s = Session()
    if not s or not s.node then return end
    local key = hooked[fs]
    local who = Writer()
    if key and who and s.by[key] ~= who then -- an addon changed a line it didn't write
        s.by[key] = who
        s.changed[key] = true
        Schedule(s)
    end
end

local function HookLines(n)
    for i = 1, math.min(n + 1, MAX_LINES) do
        for _, side in ipairs({ "Left", "Right" }) do
            local fs = _G["GameTooltipText" .. side .. i]
            if fs and not hooked[fs] and type(fs.SetText) == "function" then
                hooked[fs] = side:sub(1, 1) .. i
                hooksecurefunc(fs, "SetText", OnSetText)
            end
        end
    end
end

local function OnAdd(self)
    if self ~= tip then return end
    local s = Session()
    if not s or not s.node then return end
    local n = self:NumLines()
    if type(n) ~= "number" or n < 1 or n > MAX_LINES then return end
    local who, via = Writer()
    if who then
        s.by["L" .. n], s.by["R" .. n] = who, who
        Schedule(s)
    else
        s.via["L" .. n], s.via["R" .. n] = via, via
    end
    HookLines(n)
end

if tip and type(tip.AddLine) == "function" then
    hooksecurefunc(tip, "AddLine", OnAdd)
    hooksecurefunc(tip, "AddDoubleLine", OnAdd)
    tip:HookScript("OnTooltipCleared", function(self)
        if self:IsShown() then refills = refills + 1 end
        session = nil
    end)
    tip:HookScript("OnHide", function() session = nil end)
    tip:HookScript("OnShow", function(self)
        refills = 0
        -- the tooltip makes its lines when it first needs them: hook them on any tooltip, so they are ready when
        -- an addon changes a line of a node's tooltip before adding its own
        local n = self:NumLines()
        if type(n) == "number" then HookLines(n) end
        local s = Session()
        if s and s.node then Schedule(s) end
    end)
    HookLines(8)
end

------------------------------------------------------------------------------------------------ /overlap tips
-- Who wrote each line of the last herb or ore tooltip: to check by eye what is counted.
function T.Inspect()
    if not last then
        ns.Print("hover a herb or ore node first (out of combat), then type |cffffffff/overlap tips|r.")
        return
    end
    ns.Print(("the last node tooltip, |cffffffff%s|r:"):format(last.title))
    for _, l in ipairs(last.lines) do
        local who = l.who and ((l.changed and "changed by " or "") .. l.who) or "game"
        local via = l.via and (" |cff8c8c8c(via " .. l.via .. ")|r") or ""
        ns.Print(("  |cffffd200%s|r%s: %s"):format(who, via, l.text))
    end
    if last.shared then
        ns.Print(("  |cffff5555%s|r is written by more than one addon."):format(last.shared))
    end
    if (last.refills or 0) > 0 then
        ns.Print(("  the game filled this tooltip again %d× while it was up: an addon that writes only when the "
            .. "tooltip opens loses its line then."):format(last.refills))
    end
end
