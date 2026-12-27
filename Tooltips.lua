-- Addon Overlap: the same thing twice on the tooltip of a herb or ore node. Several addons add the skill a node
-- needs: Mastercraft "Requires 245 (you have 207)", SkillUpForever "Mining 245", EllesmereUI "Mining (245)".
-- On the game's tooltip of a thing in the world it notes which addon wrote each line: the code that called AddLine /
-- AddDoubleLine, or SetText on a line it changed. Once the tooltip is up, one number (two digits or more) written by
-- two addons is recorded like the nameplate marks (AddonOverlapDB.seen) and listed in the window.
-- /overlap tips lists who wrote what on the last such tooltip.
-- On an item's tooltip it looks only at lines of a few kinds (ITEM_LINES): an auction price ("Min Buyout", "GoldScout
-- AH"), a vendor price, what you paid, how many you have, who makes it, best in slot, kept from selling, an ID. Two
-- addons that each write a line of one kind there are recorded the same way, in that kind's category. Those are noted
-- as the line is added: the tooltip of an item in the bags is filled again several times a second. On the tooltip of a
-- spell, an aura or a macro only ID lines ("SpellID 1234") are looked at, the same way. /overlap tips also lists those
-- lines on the last item or spell tooltip that had one.
local _, ns = ...

local T = {}
ns.Tooltips = T

local issecret = issecretvalue or function() return false end
local MAX_LINES = 40
local RECOUNT = 300 -- the same node counts again after 5 minutes (or at once when more addons wrote on it)
local CHECK_AT = { 0.25, 1.5 } -- seconds after the tooltip is up: a line can come late
local tip = GameTooltip
local countedTip = {} -- node name (or "item:" .. item name) -> { n = addons counted, at = time }
local refills = 0 -- times the game filled the tooltip again while it was up

-- the tooltip on screen: { node = true when it is a thing in the world, item = true when it is an item,
-- data = the game's TooltipData, by = { L3 = "Mastercraft", R3 = ... } who wrote each line's left / right text,
-- changed = { L2 = true }, lines = { ahTips = { Mastercraft = "Auction house  12 30" } } on an item: each kind's line
-- from each addon }
local session
local last -- what the last node tooltip showed, for /overlap tips
local lastItem -- the last item with a known kind of line from an addon on its tooltip, for /overlap tips:
-- { title, at, lines = { ahTips = { GoldScout = "GoldScout AH (1h ago)  11g 74s" } } }

local function Plain(s)
    if type(s) ~= "string" or issecret(s) then return nil end
    return ns.strip(s)
end

-- "node": a thing in the world (a herb, a vein, a chest); "item": an item; "spell": a spell, an aura or a macro (only
-- its ID lines count); nil: a unit, an addon's own text.
local function Kind()
    local TYPE = Enum and Enum.TooltipDataType
    local ok, data = pcall(tip.GetTooltipData, tip)
    if ok and type(data) == "table" and not issecret(data.type) and data.type ~= nil then
        if TYPE and data.type == TYPE.Object then return "node", data end
        if TYPE and data.type == TYPE.Item then return "item", data end
        if TYPE and (data.type == TYPE.Spell or data.type == TYPE.UnitAura or data.type == TYPE.Macro) then
            return "spell", data
        end
        return nil, data
    end
    -- no tooltip data in this client: an item when the tooltip has one, else the game's own tooltip of what is under
    -- the mouse, not a unit
    local okI, _, link = pcall(tip.GetItem, tip)
    if okI and type(link) == "string" and not issecret(link) then return "item", nil end
    local okO, owner = pcall(tip.GetOwner, tip)
    if not okO or (owner ~= UIParent and owner ~= WorldFrame) then return nil end
    local okU, unit = pcall(UnitExists, "mouseover")
    if not okU or unit then return nil end
    return "node", nil
end

-- The addon whose code wrote it, or nil: the game filling its tooltip (also when an addon asked it to), no addon.
-- Code in a library folder that wrote the line counts as the addon that holds it, not as the addon further down that
-- showed the tooltip (TradeSkillMaster writes its lines from TradeSkillMaster/LibTSMUI, called by a bag addon's button).
-- Second value when nil: the nearest file on the stack ("SharedXML/Tooltip/TooltipDataRules.lua:20"), for /overlap tips.
local function Writer()
    local stack = debugstack(2, 30, 0)
    if type(stack) ~= "string" then return nil end
    local via, inLib
    for line in stack:gmatch("[^\n]+") do
        if not via then
            local loc = line:match("([%w_%-%./!]+%.lua:%d+)")
            if loc and not loc:find("!AddonOverlap", 1, true) then
                via = (loc:gsub("^Interface/AddOns/", ""):gsub("^Interface/", ""))
            end
        end
        local low = line:lower()
        if low:find("tooltipdata", 1, true) or low:find("tooltipinfo", 1, true) then
            if inLib then return inLib end
            return nil, via
        end
        local who = ns.OwnerOfLocation(line)
        if type(who) == "string" then return inLib or who end
        if who == nil and not inLib then inLib = ns.CallerFromStack(line) end
    end
    if inLib then return inLib end
    return nil, via
end

local function Session()
    if session then return session end
    if InCombatLockdown() or not ns.db or ns.db.opts.tips == false then return nil end
    local kind, data = Kind()
    session = { node = kind == "node", item = kind == "item", spell = kind == "spell", data = data, by = {},
        changed = {}, via = {} }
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

------------------------------------------------------------------------------------------------ item tooltips
-- The kinds of lines addons write under an item, each with its category. A line is of a kind when its label (the left
-- text) has one of `label`, or the whole line one of `text` (lowercase) or of `raw` (as written), and its label none
-- of `nots`, its right text none of `nright`; `digit`: it must have a number. The first kind that fits counts.
local ITEM_LINES = {
    -- "Auction house 12g", "GoldScout AH (1h ago)", "Min Buyout", "Market value:", "Lowest AH price". Not a sum
    -- weighed against it (Mastercraft's "Pays 1 more than the auction house" on a writ).
    { cat = "ahTips", digit = true,
      label = { "auction", "%f[%a]ah%f[%A]", "buyout", "market", "%f[%a]auc%f[%A]", "regional estimate" },
      nots = { "disenchant", "vendor", "craft", "cost", "profit", "deposit", "milling", "prospect", "sell price",
               "purchase", "paid", "bought", " than " } },
    -- "Vendor 1g 17s", "Vendor Sell Price" (the game writes its own "Sell Price" too). Not what a vendor asks for it,
    -- nor who sells it (Mastercraft's "Vendor  Daniel Bartlett - Undercity, 9"), nor a sum weighed against it
    -- (Mastercraft's advice "Pays 7s 46c more than vendoring"), nor the price of the gear an upgrade replaces
    -- (QuestTrackerPro's "A vendor pays 3g 97s for what you replace. Real cost: 35g").
    -- The game's own "Sell Price: 1g 14s" is left out also when an addon draws it as text in its place (OnItemLine).
    { cat = "vendorTips", digit = true, label = { "vendor", "sell price", "sells? for" },
      nots = { "vendor buy", "buy price", "buy from", " than ", "replace", "real cost" }, nright = { "%a %- %a" } },
    -- "Purchased 1 (12g 50s ...)", "Last Purchased 2 Days ago", "Last paid 12g 50s each". Not a profit counted from
    -- it (Mastercraft's "With what you paid  -1g 20s").
    { cat = "paidTips", digit = true, label = { "purchase", "%f[%a]paid%f[%A]", "%f[%a]bought%f[%A]", "avg buy" },
      nots = { "vendor", "with what" } },
    -- "Inventory  Total: 1", "Alt  1 (Equipped: 1)", "Total owned: 1", "Equipped: 1", "Bags: 3"
    { cat = "ownedTips", digit = true,
      text = { "total owned", "^inventory", "total: ?%d", "equipped: ?%d", "%f[%a]bags?: ?%d", "%f[%a]bank: ?%d",
               "%f[%a]mail: ?%d", "warbank: ?%d", "%f[%a]owned: ?%d" } },
    -- "Crafted  Leatherworking", "Made by Leatherworking" (the game's "<Made by Name>" is not an addon's)
    { cat = "craftTips", label = { "^crafted", "crafted by", "made by", "can craft", "craftable by" },
      nots = { "cost", "profit", "price" } },
    -- OneForAll "BiS · Pre Raid", "Beast Mastery Hunter  BiS", GearQuest "Marksmanship: Rank #6 for your level"
    -- ("BiS" as written: "bis" is a word in German)
    { cat = "rankTips", raw = { "%f[%a]BiS%f[%A]", "%f[%a]BIS%f[%A]" }, text = { "best in slot", "rank #%d" } },
    -- an item kept from selling: EllesmereUIBags "Protected: never sold or destroyed", ItemTree's "Keep" tag
    { cat = "protect",
      label = { "never sold", "never sell", "won't be sold", "will not be sold", "%f[%a]protected%f[%A]", "^keep$" } },
    -- an ID: EllesmereUI "SpellID 1234", "ItemID 6948", "IconID 134400"; Naowh Forever "Spell ID: 1234"; idTip. On the
    -- tooltip of a spell or an aura only these lines are looked at.
    { cat = "idTips", digit = true,
      label = { "^spell ?id%f[%A]", "^item ?id%f[%A]", "^icon ?id%f[%A]", "^aura ?id%f[%A]", "^npc ?id%f[%A]",
                "^quest ?id%f[%A]", "^id%f[%A]" } },
}

local function Has(s, list, plain)
    for i = 1, #(list or {}) do
        if s:find(list[i], 1, plain) then return true end
    end
    return false
end

-- the kind of an item line, or nil. `right`: the line's right text, if it has one.
local function KindOf(label, text, right)
    local hasDigit = text:find("%d") ~= nil
    local raw = text
    label, text = label:match("^%s*(.-)%s*$"):lower(), text:lower() -- (an icon before a label leaves a space)
    for _, k in ipairs(ITEM_LINES) do
        if (hasDigit or not k.digit)
            and ((k.label and Has(label, k.label)) or (k.text and Has(text, k.text)) or (k.raw and Has(raw, k.raw)))
            and not Has(label, k.nots, true) and not (right and Has(right, k.nright)) then
            return k.cat
        end
    end
end
T.KindOf = KindOf -- (tests)

-- A line as it is kept and shown (`text`, "<label>  <right text>"), with no one's name in it: a report is pasted where
-- all can read it. Who can craft it ("Crafted by  Main, Alt (Cooking)") keeps only the profession; a count for one
-- character ("Alt  1 (Equipped: 1)", "Alt: 3 (Bags: 3)") keeps the count.
local CRAFTERS_BY = { "crafted by", "can craft", "craftable by" }
local COUNT_WORDS = { "total", "inventory", "owned", "equipped", "bag", "bank", "mail", "reagent", "guild",
    "account", "count", "auction", "%f[%a]ah%f[%A]", "void", "have", "you" }
local function NoNames(cat, l, r, text)
    local right = r and r ~= "" and r or nil
    if cat == "craftTips" then
        local low = l:lower()
        for _, w in ipairs(CRAFTERS_BY) do
            local _, e = low:find(w, 1, true)
            if e then
                local rest = l:sub(e + 1) .. (right and (" " .. right) or "")
                local profs = {}
                for p in rest:gmatch("%b()") do profs[#profs + 1] = p end
                local names = "<characters>" .. (#profs > 0 and (" " .. table.concat(profs, " ")) or "")
                if right then return l .. "  " .. names end
                return l:sub(1, e) .. " " .. names
            end
        end
    elseif cat == "ownedTips" then
        -- the label (or, all in one text, what comes before its first number) is a name when it has no word of a count
        local lead = right and l or (l:match("^(.-)%d") or l)
        local name = lead:match("^(.-)[%s:%-]*$") or lead
        if name:find("%a") and not Has(name:lower(), COUNT_WORDS) then
            return "<character>" .. (right and ("  " .. right) or l:sub(#name + 1))
        end
    end
    return text
end
T.NoNames = NoNames -- (tests)

-- What was recorded under older rules, checked under today's (once a session, after the first scan): an item line
-- that is no longer of its kind (Mastercraft's "Pays 1 more than the auction house") goes. A record keeps
-- "<item>: <line>", the line "<label>  <right text>"; an item's name can have ": " too, so every way of reading it is
-- tried. Returns the addons dropped, as "category|addon".
function T.Recheck()
    local gone, cats = {}, {}
    for _, k in ipairs(ITEM_LINES) do cats[k.cat] = true end
    local function Fits(catKey, api)
        local from = 1
        while true do
            local s, e = api:find(": ", from, true)
            if not s then return false end
            local line = api:sub(e + 1):match("^%s*(.-)%s*$")
            -- a line with no right text is all label
            if not line:find("  ", 1, true) and KindOf(line, line) == catKey then return true end
            local at = 1
            while true do
                local a, b = line:find("  ", at, true)
                if not a then break end
                local right = line:sub(b + 1):match("^%s*(.-)$")
                if KindOf(line:sub(1, a - 1), line, right) == catKey then return true end
                at = b + 1
            end
            from = e + 1
        end
    end
    for catKey in pairs(cats) do
        local s = ns.db.seen[catKey]
        for name, rec in pairs(s and s.addons or {}) do
            if type(rec.api) == "string" and not Fits(catKey, rec.api) then
                s.addons[name] = nil
                gone[#gone + 1] = catKey .. "|" .. name
            end
        end
    end
    return gone
end

local function ItemTitle()
    local ok, name = pcall(tip.GetItem, tip)
    if ok and type(name) == "string" and not issecret(name) and name ~= "" then return name end
    local first = _G.GameTooltipTextLeft1
    return first and Plain(first:GetText()) or nil
end

-- The lines one fill of the tooltip got: two addons or more with a line of one kind, recorded (an item once in
-- 5 minutes, again at once when more addons wrote on it than were counted).
local function CheckItem(s)
    if not s.title then return end
    for cat, byWho in pairs(s.lines) do
        local owners = {}
        for o in pairs(byWho) do owners[#owners + 1] = o end
        local d = #ns.DistinctAddons(owners)
        if d >= 2 and ns.catByKey[cat] then
            local now, key, ck = time(), "itip:" .. s.title, "item:" .. cat .. ":" .. s.title
            local prev = countedTip[ck]
            if not (prev and now - prev.at < RECOUNT and d <= prev.n) then
                if prev and now - prev.at < RECOUNT then key = key .. "#" .. d end
                countedTip[ck] = { n = d, at = now }
                ns.RecordSighting(cat, owners, byWho, s.title, key, "the tooltip of " .. s.title)
            end
        end
    end
end

-- One line added to an item's tooltip: a line of a known kind is noted with the addon that wrote it. The check waits
-- a moment, until the other addons wrote theirs.
-- the game's own label ("Sell Price"), lowercase: with or without a colon after it
local GAME_SELL = (type(SELL_PRICE) == "string" and not issecret(SELL_PRICE) and SELL_PRICE or "Sell Price")
    :gsub(":%s*$", ""):lower()
local LAST_MERGE = 10 -- s: the fills of one item's tooltip in this time show together in /overlap tips

-- Who opened the tooltip: the addon whose code called SetOwner (nil: the game). A line an addon writes on a tooltip
-- it opened itself, over a row of its own window, is that window's text: PetSkillScout's "Sources: crafted:
-- Leatherworking" in its gear list is no line it adds to items. Such a line counts once the addon was seen writing
-- that kind of line on a tooltip it didn't open (a bag addon writes its counts on every item, its own buttons too).
local openedBy
local everywhere = {} -- [category][addon] = true: seen writing that kind of line on a tooltip it didn't open

local function OnItemLine(s, left, right)
    local l, r = Plain(left), Plain(right)
    if not l then return end
    -- the game's sell price line, drawn as text by an addon instead of the game's coins (MonraBagSystem's
    -- antiMoneyTaint): the game's line, not one more
    if l:lower():sub(1, #GAME_SELL) == GAME_SELL then return end
    local text = r and r ~= "" and (l .. "  " .. r) or l
    local cat = KindOf(l, text, r)
    if not cat or (s.spell and cat ~= "idTips") then return end
    local who = Writer()
    if not who then return end
    text = NoNames(cat, l, r, text)
    if who == openedBy then
        if not (everywhere[cat] and everywhere[cat][who]) then return end
    else
        everywhere[cat] = everywhere[cat] or {}
        everywhere[cat][who] = true
    end
    s.lines = s.lines or {}
    local byWho = s.lines[cat] or {}
    s.lines[cat] = byWho
    if byWho[who] then return end
    byWho[who] = text
    s.title = s.title or ItemTitle()
    -- /overlap tips: the lines of every fill of this item's tooltip (not every addon writes on every fill)
    local now = time()
    if not (lastItem and lastItem.title == s.title and now - lastItem.at <= LAST_MERGE) then
        lastItem = { title = s.title, lines = {} }
    end
    lastItem.at = now
    local seen = lastItem.lines[cat] or {}
    lastItem.lines[cat] = seen
    seen[who] = seen[who] or text
    if s.checking then return end
    s.checking = true
    C_Timer.After(0.1, function() pcall(CheckItem, s) end)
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

local function OnAdd(self, left, right)
    if self ~= tip then return end
    local s = Session()
    if not s then return end
    if s.item or s.spell then
        OnItemLine(s, left, right)
        return
    end
    if not s.node then return end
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
    hooksecurefunc(tip, "SetOwner", function(self)
        if self ~= tip then return end
        openedBy = nil
        if InCombatLockdown() or not ns.db or ns.db.opts.tips == false then return end
        local stack = debugstack(1, 16, 0)
        if type(stack) == "string" then openedBy = ns.CallerFromStack(stack) end
    end)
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
-- The lines of known kinds addons wrote on the last item or spell tooltip that had one, kind by kind.
local function InspectItem()
    if not lastItem then return end
    ns.Print(("the last item or spell tooltip, |cffffffff%s|r: the lines addons wrote that Addon Overlap compares")
        :format(lastItem.title or "?"))
    for _, k in ipairs(ITEM_LINES) do
        local byWho = lastItem.lines[k.cat]
        if byWho then
            local cat = ns.catByKey[k.cat]
            local names = {}
            for who in pairs(byWho) do names[#names + 1] = who end
            table.sort(names)
            local twice = #ns.DistinctAddons(names) >= 2
            ns.Print(("  %s%s|r:"):format(twice and "|cffff5555" or "|cffffffff", cat and cat.name or k.cat))
            for _, who in ipairs(names) do
                ns.Print(("    |cffffd200%s|r: %s"):format(who, byWho[who]))
            end
        end
    end
end

-- Who wrote each line of the last herb or ore tooltip: to check by eye what is counted.
function T.Inspect()
    InspectItem()
    if not last then
        if not lastItem then
            ns.Print("hover a herb or ore node, an item or a spell first (out of combat), then type "
                .. "|cffffffff/overlap tips|r.")
        end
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
