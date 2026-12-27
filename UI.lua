-- Addon Overlap: the window.
local ADDON_NAME, ns = ...

local UI = {}
ns.UI = UI

local W, H = 860, 670
local WHITE = "Interface\\Buttons\\WHITE8x8"
local frame, content, scroll, infoFS, reloadBtn, helpBtn, foldBtn
local chips = {}
-- where a click on a count goes: [status] = the y of the section heading over its first card (UI.Render)
local jumps = {}
local fsPool, texPool, btnPool = {}, {}, {}
local nFs, nTex, nBtn = 0, 0, 0
local dimCard = false -- drawing a dismissed card: its text and fields grayed
local copyFrame, copyBox

------------------------------------------------------------------------------------------------ colors
-- One place for every color: the same meaning always has the same color, and always comes with a word too.
local ACCENT = { 0.2, 0.8, 1 }
local GRAY = { 0.55, 0.55, 0.55 }
local STATUS = {
    conflict = { label = "CONFLICT", hex = "ff5c5c", rgb = { 1, 0.36, 0.36 } },
    maybe = { label = "POSSIBLE", hex = "ffa31f", rgb = { 1, 0.64, 0.12 } },
    similar = { label = "SIMILAR", hex = "ffd24d", rgb = { 1, 0.82, 0.3 } },
    single = { label = "OK", hex = "5ad75a", rgb = { 0.35, 0.84, 0.35 } },
    off = { label = "TURNED OFF", hex = "8c8c8c", rgb = GRAY },
    none = { label = "WEAK HINT", hex = "8c8c8c", rgb = GRAY },
}
local ICON = {
    conflict = "|TInterface\\COMMON\\Indicator-Red:14:14|t",
    maybe = "|TInterface\\COMMON\\Indicator-Yellow:14:14|t",
    similar = "|TInterface\\COMMON\\Indicator-Yellow:14:14|t",
    single = "|TInterface\\COMMON\\Indicator-Green:14:14|t",
    off = "|TInterface\\COMMON\\Indicator-Gray:14:14|t",
    none = "|TInterface\\COMMON\\Indicator-Gray:14:14|t",
}

-- code (setting paths, functions, events) sits in its own dark field with a thin edge
local CODE_BG = { 0.02, 0.025, 0.035 }
local CODE_EDGE = { 1, 1, 1 }
local CODE_PAD, CODE_H = 5, 18

------------------------------------------------------------------------------------------------ fonts
-- The chat font: it has the widest set of characters (accents in addon names, —, …, ×).
-- Code uses JetBrains Mono (media/, SIL Open Font License: media/JetBrainsMono-OFL.txt).
-- One size scale for the whole window: 12 code, 13 details, 14 names, 15 category, 16 section, 20 title.
local MONO = "Interface\\AddOns\\" .. ADDON_NAME .. "\\media\\JetBrainsMono-Regular.ttf"
local fonts = {}
local function FontFile()
    local file = ChatFontNormal and ChatFontNormal:GetFont()
    return file or "Fonts\\ARIALN.TTF"
end

local function Font(name, size, r, g, b, file)
    local fo = fonts[name]
    if fo then return fo end
    fo = CreateFont("AddonOverlapFont" .. name)
    if fo:SetFont(file or FontFile(), size, "") == false and file then
        fo:SetFont(FontFile(), size, "") -- the file is missing: the chat font still shows the text
    end
    fo:SetTextColor(r or 1, g or 1, b or 1)
    fo:SetShadowColor(0, 0, 0, 1)
    fo:SetShadowOffset(1, -1)
    fonts[name] = fo
    return fo
end

local FONT = {
    Title = function() return Font("Title", 20, ACCENT[1], ACCENT[2], ACCENT[3]) end,
    Section = function() return Font("Section", 16, ACCENT[1], ACCENT[2], ACCENT[3]) end,
    Head = function() return Font("Head", 15, 1, 1, 1) end,
    Name = function() return Font("Name", 14, 1, 1, 1) end,
    Body = function() return Font("Body", 14, 0.92, 0.92, 0.92) end,
    Detail = function() return Font("Detail", 13, 0.85, 0.85, 0.85) end,
    Small = function() return Font("Small", 13, 0.72, 0.72, 0.72) end,
    Chip = function() return Font("Chip", 22, 1, 1, 1) end,
    Code = function() return Font("Code", 12, 0.86, 0.9, 0.97, MONO) end,
    CodeDim = function() return Font("CodeDim", 12, 0.6, 0.62, 0.66, MONO) end,
}

local BTN_FONT = {
    primary = function() return Font("Act", 13, 1, 0.82, 0) end,
    danger = function() return Font("ActDanger", 13, 1, 0.45, 0.45) end,
    good = function() return Font("ActGood", 13, 0.45, 1, 0.45) end,
}

------------------------------------------------------------------------------------------------ text
-- Shown only after "Help": the list itself stays short.
local LEGEND = table.concat({
    "|cffffffffStatus|r",
    "    |cffff5c5cCONFLICT|r — at least two different addons really do this: turn the feature off in one of them.",
    "    |cffffa31fPOSSIBLE|r / |cffffd24dSIMILAR|r — several addons have this feature or module: check their settings.",
    "    |cff5ad75aOK|r / |cff8c8c8cTURNED OFF|r — one addon or none does it now; listed because Addon Overlap turned it "
        .. "off in one of them, for Undo.",
    "    |cff8c8c8cWEAK HINT|r — no addon does it now; at most one listens to its game events (only with \"Weak hints\").",
    "",
    "|cffffffffThe lines under an addon|r",
    "    |cff5ad75adid it on its own|r — the addon acted without your click (recorded while you play).",
    "    |cff5ad75aseen on nameplates / node or item tooltips / the map / on screen|r — what the addon was seen drawing or writing there, or a window, tab or button of it whose heading names the feature.",
    "    |cff8c8c8cwith …|r — the addons it was seen with there, and how often: the pairs of a card that lists many.",
    "    |cffffd200setting|r — an option turned on in the addon's saved settings.",
    "    |cff7fb8ffdescription|r — what the addon says about itself.",
    "    |cffc0a0ffchosen in …|r — another addon decides whether this one does it.",
    "    |cff5ad75aleaves it to …|r — its switch is on, but it skips the job while that addon's own is on.",
    "    |cff5ad75aneeds …, which isn't loaded|r — its switch is on, but what it shows comes from that addon alone.",
    "    |cff8c8c8clistens to|r — weak hint (only with \"Weak hints\").",
    "",
    "|cffffffffButtons|r",
    "    |cffffd200Conflicts|r / |cffffd200Possible|r / |cffffd200Similar|r — the counts at the top: a click goes to "
        .. "those cards in the list.",
    "    |cffffd200Turn off|r — switch only this feature off in that addon's settings (you see what changes first).",
    "    |cffffd200Options|r — this addon decides it for the others too: open its window.",
    "    |cffffd200Choose…|r — another addon decides it for this one: open that one.",
    "    |cffff7373Disable|r — turn the whole addon off (after /reload).   Everything can be undone here.",
    "    |cffffd200Mute chat|r — on a conflict you keep on purpose: no chat messages about it, it stays listed here.",
    "    |cffffd200Dismiss|r — a conflict you checked and don't need in the list: it moves to the bottom, grayed, out "
        .. "of the counts and the chat. |cffffd200Restore|r puts it back; it also comes back by itself when another "
        .. "addon starts doing it too.",
    "    |cffffd200Copy report|r — every conflict with all its evidence and the addons' versions, as text to paste "
        .. "into a bug report.",
    "    |cffffd200Collapse all|r / |cffffd200Expand all|r — fold every card to its heading. A click on a heading "
        .. "folds or unfolds that card alone.",
    "",
    "|cffa6a6a6Modules of one package (e.g. ControllerForever and ControllerForever_Bags) count as one addon.|r",
}, "\n")

-- Conflicts of both kinds come first, in a section of their own; the two sections below hold the rest.
local CONFLICTS = { title = "CONFLICTS",
    sub = "Two or more addons really do the same thing: keep it on in one of them.",
    empty = "No conflicts: no two addons were seen doing the same thing, or have it switched on." }

local SECTIONS = {
    { key = "auto", title = "AUTOMATIC ACTIONS",
      sub = "Things addons do on their own: selling, repairing, accepting quests and invites…",
      empty = "No automatic action has been done by two addons yet. This part fills up while you play: visit a "
          .. "vendor, take and turn in a quest, open your mail, accept an invite. Addon Overlap records which addon "
          .. "did it on its own." },
    { key = "feature", title = "SIMILAR MODULES AND WINDOWS",
      sub = "Features more than one addon has: bags, quest trackers, journals, nameplate marks, tooltip lines…",
      empty = "No similar modules." },
}

-- at the bottom of the list: the conflicts you dismissed
local DISMISSED = { title = "DISMISSED",
    sub = "Conflicts you put aside, grayed. Each comes back by itself when another addon starts doing it too." }

local CHIPS = {
    { key = "conflict", status = "conflict", label = "Conflicts",
      tip = "At least two different addons really do the same thing. Turn the feature off in one of them." },
    { key = "maybe", status = "maybe", label = "Possible",
      tip = "Several addons can do this on their own. Check their settings." },
    { key = "similar", status = "similar", label = "Similar",
      tip = "Several addons have the same kind of module or window (bags, quest tracker…). Keep the one you like." },
}

local Date = ns.When

------------------------------------------------------------------------------------------------ actions on a line
local confirmFrame

-- A question over the window, then up to three buttons { label, width, onClick }; the last one sits on the right.
-- `text` is a string, or a list of blocks: a string (a paragraph), { code = "..." } (a code field) or
-- { note = "..." } (a small line pushed in, under the code above it).
local CONFIRM_W = 480
function UI.Confirm(text, buttons, border)
    local f = confirmFrame
    if not f then
        f = CreateFrame("Frame", "AddonOverlapConfirm", UIParent, "BackdropTemplate")
        f:SetSize(CONFIRM_W, 200)
        f:SetPoint("CENTER", 0, 80)
        f:SetFrameStrata("DIALOG")
        f:SetToplevel(true)
        f:EnableMouse(true)
        f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        f:SetBackdropColor(0.04, 0.05, 0.07, 0.98)
        tinsert(UISpecialFrames, "AddonOverlapConfirm")
        f.fs, f.tex = {}, {}
        f.btn = {}
        for i = 1, 3 do
            local b = UI.MakeButton(f, "", 120, function(self)
                f:Hide()
                if self.fn then self.fn() end
                UI.Refresh()
            end)
            f.btn[i] = b
        end
        confirmFrame = f
    end
    f:SetBackdropBorderColor(unpack(border or { 1, 0.5, 0.2, 0.9 }))

    local cw = CONFIRM_W - 36
    local nf, nt, y, plain = 0, 0, 18, {}
    local function put(font, x, top, w, s, nonSpace)
        nf = nf + 1
        local fs = f.fs[nf]
        if not fs then
            fs = f:CreateFontString(nil, "OVERLAY")
            fs:SetJustifyH("LEFT")
            fs:SetJustifyV("TOP")
            fs:SetWordWrap(true)
            f.fs[nf] = fs
        end
        fs:SetFontObject(FONT[font]())
        fs:SetSpacing(4)
        fs:SetNonSpaceWrap(nonSpace and true or false)
        fs:SetWidth(w)
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", f, "TOPLEFT", x, -top)
        fs:SetText(s)
        fs:Show()
        return fs:GetStringHeight()
    end
    local function box(x, top, w, h)
        for i = 1, 2 do
            nt = nt + 1
            local t = f.tex[nt]
            if not t then
                t = f:CreateTexture(nil, "ARTWORK")
                f.tex[nt] = t
            end
            local inset = i - 1
            local rgb = i == 1 and CODE_EDGE or CODE_BG
            t:SetDrawLayer("ARTWORK", i)
            t:SetColorTexture(rgb[1], rgb[2], rgb[3], i == 1 and 0.16 or 0.95)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", f, "TOPLEFT", x + inset, -(top + inset))
            t:SetSize(w - 2 * inset, h - 2 * inset)
            t:Show()
        end
    end
    for _, b in ipairs(type(text) == "table" and text or { text }) do
        if type(b) == "string" then
            y = y + put("Body", 18, y, cw, b) + 10
            plain[#plain + 1] = b
        elseif b.code then
            local h = put("Code", 18 + CODE_PAD + 2, y + 5, cw - 2 * CODE_PAD - 4, b.code, true)
            box(18, y, cw, h + 10)
            y = y + h + 10 + 5
            plain[#plain + 1] = "`" .. b.code .. "`"
        elseif b.note then
            y = y + put("Small", 30, y, cw - 12, b.note) + 10
            plain[#plain + 1] = b.note
        end
    end
    for i = nf + 1, #f.fs do f.fs[i]:Hide() end
    for i = nt + 1, #f.tex do f.tex[i]:Hide() end
    f.plain = table.concat(plain, "\n")

    local n = #buttons
    for i = 1, 3 do
        local b, def = f.btn[i], buttons[i]
        b:ClearAllPoints()
        if def then
            b:SetText(def[1])
            b:SetWidth(def[2] or 120)
            b.fn = def[3]
            if i == n then
                b:SetPoint("BOTTOMRIGHT", -18, 16)
            elseif i == 1 then
                b:SetPoint("BOTTOMLEFT", 18, 16)
            else
                b:SetPoint("LEFT", f.btn[i - 1], "RIGHT", 8, 0)
            end
            b:Show()
        else
            b:Hide()
        end
    end
    f:SetHeight(y + 46)
    f:Show()
end

-- "Disable": asks first, for this character or all of them
local function ConfirmDisable(a, cat)
    local s = ("Turn off the whole addon |cffffffff%s|r?\n\n|cffbbbbbbBecause of: %s|r\n\nIt keeps running until you "
        .. "type |cffffffff/reload|r. You can turn it back on here or in the game's addon list."):format(a.name, cat.name)
    local deps = ns.Dependents(a.name)
    if #deps > 0 then
        s = s .. ("\n\n|cffff7070These need it and stop too (%d):|r %s"):format(#deps, table.concat(deps, ", "))
    end
    local function pick(all)
        if ns.SetAddonEnabled(a.name, false, all) then
            ns.Print(("|cffffffff%s|r is off %s. It stops after |cffffffff/reload|r.")
                :format(a.name, all and "for all characters" or "for this character"))
        else
            ns.Print("could not turn " .. a.name .. " off.")
        end
    end
    UI.Confirm(s, {
        { "This character", 130, function() pick(false) end },
        { "All characters", 130, function() pick(true) end },
        { "Cancel", 100 },
    })
end

-- "Turn off": shows what changes and who it reaches before it writes anything
local function ConfirmTurnOff(a, cat, list)
    local blocks = {
        ("Turn off |cffffffff%s|r in |cffffffff%s|r?"):format(cat.name, a.name),
        ("This changes %s's own %s:"):format(a.name, ns.Plural(#list, "setting", "settings")),
    }
    local shared = false
    for i, st in ipairs(list) do
        if i > 6 then break end
        local who, many = ns.ShareInfo(st.ref)
        if many then shared = true end
        blocks[#blocks + 1] = { code = st.path }
        blocks[#blocks + 1] = { note = ("now |cffffffffon|r, becomes |cffff7070off|r   ·   for: %s"):format(who) }
    end
    blocks[#blocks + 1] = ("Only this feature: %s keeps running. Some addons notice it only after "
        .. "|cffffffff/reload|r. You can undo it here."):format(a.name)
    if shared then
        blocks[#blocks + 1] = "|cffffa21fOther characters get this change too.|r"
    end
    UI.Confirm(blocks, {
        { "Turn off", 120, function()
            local n = ns.TurnOff(a.name, cat.key)
            if n > 0 then
                ns.session.reloadNeeded = true
                ns.Print(("%s: turned off in |cffffffff%s|r (%d %s). If it still happens, type /reload.")
                    :format(cat.name, a.name, n, ns.Plural(n, "setting", "settings")))
            else
                ns.Print("could not change " .. a.name .. "'s settings (they moved). Scan again.")
            end
        end },
        { "Cancel", 100 },
    }, { 1, 0.82, 0, 0.9 })
end

-- "Clear history": it forgets recorded data, so it asks first
local function ConfirmClear()
    UI.Confirm("Clear the action history?\n\n|cffbbbbbbAddon Overlap forgets which addon did what on its own (sold, "
        .. "repaired, accepted…) and starts recording again. Addon settings and the addon list are not touched.|r", {
        { "Clear", 100, function()
            wipe(ns.db.seen)
            ns.db.since = time()
            ns.Print("action history cleared.")
        end },
        { "Cancel", 100 },
    })
end

local function PathsTip(list)
    local out = {}
    for i, s in ipairs(list) do
        if i > 6 then break end
        out[#out + 1] = "  " .. (s.path or "?")
    end
    return table.concat(out, "\n")
end

-- How to switch it off when there is no Turn off here (Hints.lua): the addon's own option, "none", or "generic" for
-- an addon seen doing it whose switch wasn't found. nil when the row has a switch here, is already off in its
-- settings, or another addon decides for it (Choose…).
local function HintOf(e, cat)
    local a = e.a
    if not a.enabled or a.pendingOff then return nil end
    if e.manager and not ns.Related(e.manager, a.name) then return nil end
    if #ns.SwitchableSettings(a.name, cat.key) > 0 then return nil end
    if e.setOff and not e.setOn then return nil end
    local h = ns.HINTS and ns.HINTS[a.name] and ns.HINTS[a.name][cat.key]
    if h then return h end
    local act = e.action
    -- seen doing it on its own (not a window it opened: that window is the addon itself)
    if act and (act.auto or 0) > 0 and act.kind ~= "window" and not e.stale and not e.change then
        return { generic = true }
    end
end

-- the buttons for one addon on one line: { label, tooltip, onClick, style }
-- style: nil = the feature button (gold), "danger" = the whole addon off (red), "good" = turn back on (green)
local function Actions(e, cat)
    local a = e.a
    if a.name == ADDON_NAME then return nil end
    local out = {}
    local manager = e.manager
    if e.change then
        out[#out + 1] = { "Undo", ("Turn it back on in %s's settings:\n%s"):format(a.name, PathsTip(e.change.list)),
            function()
                local n = ns.TurnBackOn(a.name, cat.key)
                ns.session.reloadNeeded = true
                ns.Print(("%s: turned back on in |cffffffff%s|r (%d %s)."):format(cat.name, a.name, n,
                    ns.Plural(n, "setting", "settings")))
            end }
    elseif manager then
        -- an addon decides who does it: change it there, not behind its back.
        -- "Options" = this row's own addon; "Choose…" = the other addon that decides for it (named on the row).
        local own = manager == a.name or ns.Related(manager, a.name)
        local label, tip
        if own then
            label = "Options"
            tip = ("%s picks which addon does this (it changes the other addons' settings itself). Choose in its "
                .. "options.\n\nOpens %s's options."):format(manager, manager)
        elseif e.setOff and not e.setOn then
            -- already off: nothing to warn about, only where to change it
            label = "Choose…"
            tip = ("%s decides whether %s does this. It is off now. To change that, choose in %s, so the two "
                .. "addons stay in step.\n\nOpens |cffffffff%s|r's options, not %s's.")
                :format(manager, a.name, manager, manager, a.name)
        else
            label = "Choose…"
            tip = ("%s decides whether %s does this, and changes %s's setting itself. Switching it off here could "
                .. "be undone by %s, or leave no addon doing it.\n\nOpens |cffffffff%s|r's options, not %s's.")
                :format(manager, a.name, a.name, manager, manager, a.name)
        end
        if ns.FindOptions(manager) then
            out[#out + 1] = { label, tip, function()
                if ns.OpenOptions(manager) and frame then frame:Hide() end
            end }
        end
    elseif a.enabled and not a.pendingOff then
        local list = ns.SwitchableSettings(a.name, cat.key)
        if #list > 0 then
            out[#out + 1] = { "Turn off", ("Turn this off in %s's own settings:\n%s\n\nYou will see what changes "
                .. "and for which characters before anything is written."):format(a.name, PathsTip(list)),
                function() ConfirmTurnOff(a, cat, list) end }
        elseif e.hint and (e.hint.path or e.hint.generic) and ns.FindOptions(a.name) then
            -- no switch this window can flip: open the addon's own options, where the switch is
            local where = ns.HintPath(e.hint)
            local tip = where and ("This window can't switch it off: %s has it in its own options.\n\n|cffffffff%s|r"
                .. "\n\nOpens %s's options."):format(a.name, where, a.name)
                or ("No switch for this was found in %s's saved settings (a setting still at its default isn't "
                .. "saved there).\n\nOpens %s's options."):format(a.name, a.name)
            out[#out + 1] = { "Options", tip, function()
                if ns.OpenOptions(a.name) and frame then frame:Hide() end
            end }
        end
    end
    if a.pendingOff then
        out[#out + 1] = { "Enable again", ("Undo: turn %s back on in the addon list."):format(a.name),
            function()
                ns.SetAddonEnabled(a.name, true, a.pendingOff == "all")
                ns.Print(("|cffffffff%s|r is on again."):format(a.name))
            end, "good" }
    elseif a.enabled then
        out[#out + 1] = { "Disable", ("Turn the whole %s addon off in the addon list. It stops after /reload; "
            .. "you will be asked first."):format(a.name),
            function() ConfirmDisable(a, cat) end, "danger" }
    elseif not a.depOff then -- (on, but the addon it needs is off: Enable here would change nothing)
        out[#out + 1] = { "Enable", ("Turn %s on for this character. It starts after /reload."):format(a.name),
            function()
                ns.SetAddonEnabled(a.name, true, false)
                ns.Print(("|cffffffff%s|r is on for this character. It starts after |cffffffff/reload|r."):format(a.name))
            end, "good" }
    end
    return out
end

-- The addons caught at it together ("QuestTrackerPro + Questie"): what was seen is the account's, so one that is off
-- for this character (seen on another) says so.
local function ClashNames(s)
    if type(s) ~= "string" or s == "" then return "?" end
    local inv, out = ns.inventory, {}
    for n in (s .. " + "):gmatch("(.-) %+ ") do
        local a = inv and inv.byName[n]
        if a and not a.enabled then n = n .. " (disabled)"
        elseif inv and not a then n = n .. " (not installed)" end
        out[#out + 1] = n
    end
    return table.concat(out, " + ")
end

-- Each pair caught at it together, most often first ("QuestTrackerPro + RareScanner 3×, QuestTrackerPro + Questie
-- 2×"), from the records' `with` (Plates.lua, Record): the count on the card's head is for all of them. At most `max`
-- pairs, then "+2 more". nil when there was only one pair (ClashNames says who) or nothing tells.
local function ClashPairs(seen, max)
    local count, list = {}, {}
    for n, rec in pairs(type(seen) == "table" and type(seen.addons) == "table" and seen.addons or {}) do
        for m, c in pairs(type(rec) == "table" and type(rec.with) == "table" and rec.with or {}) do
            if type(m) == "string" and type(c) == "number" and c > 0 then
                local k = n < m and (n .. " + " .. m) or (m .. " + " .. n)
                if not count[k] then list[#list + 1] = k end
                count[k] = math.max(count[k] or 0, c)
            end
        end
    end
    if #list < 2 then return nil end
    table.sort(list, function(x, y)
        if count[x] ~= count[y] then return count[x] > count[y] end
        return x < y
    end)
    max = max or 3
    local out = {}
    for i = 1, math.min(#list, max) do out[i] = ("%s %d×"):format(ClashNames(list[i]), count[list[i]]) end
    if #list > max then out[#out + 1] = ("+%d more"):format(#list - max) end
    return table.concat(out, ", ")
end

-- Who one addon was seen with, most often first ("RareScanner 3×, PetSkillScout 1×"), from its record's `with`
-- (Plates.lua, Record). At most `max` names, then "+2 more". nil when it was seen alone.
local function WithText(with, max)
    if type(with) ~= "table" then return nil end
    local names = {}
    for n, c in pairs(with) do
        if type(c) == "number" then names[#names + 1] = n end
    end
    if #names == 0 then return nil end
    table.sort(names, function(x, y)
        if with[x] ~= with[y] then return with[x] > with[y] end
        return x < y
    end)
    local inv, out = ns.inventory, {}
    for i, n in ipairs(names) do
        if max and i > max then
            out[#out + 1] = ("+%d more"):format(#names - max)
            break
        end
        local a = inv and inv.byName[n]
        local note = a and not a.enabled and " (disabled)" or (inv and not a) and " (not installed)" or ""
        out[#out + 1] = ("%s%s %d×"):format(n, note, with[n])
    end
    return table.concat(out, ", ")
end

-- One evidence line: { text = "..." }, or words around a piece of code: { label, code, tail, dim }.
-- As plain text (Copy as text) the code goes between backticks, so it stays code when pasted to a chat.
local function PartText(p)
    if not p.code then return p.text end
    return (p.label and (p.label .. " ") or "") .. "`" .. p.code .. "`" .. (p.tail and ("  " .. p.tail) or "")
end

-- What one addon row says: its name, and one line per piece of evidence. nil when there is nothing to show.
local function EntryParts(e, opts, cat)
    local parts = {}
    local act = e.action
    -- seen over units / on tooltips, not an action
    local onScreen = act and act.kind == "window" -- a window, tab or button of it was seen (Windows.lua)
    local plates = cat.watch == "plates" or cat.watch == "tips" or cat.watch == "map" or cat.watch == "screen"
        or onScreen
    local where = onScreen and "on screen" or cat.watch == "screen" and (cat.seenOn or "on screen")
        or cat.watch == "tips" and (cat.seenOn or "on node tooltips")
        or cat.watch == "map" and "on the map" or "on nameplates"
    if e.change then
        parts[#parts + 1] = { text = ("|cff5ad75aturned off here (%s)|r"):format(Date(e.change.when)) }
        if e.changeStray then
            parts[#parts + 1] = { text = "|cffffa21fnot its switch for this: Undo puts it back|r" }
        end
    elseif e.leftTo then
        -- its switch is on, but it skips the job while the other's own is on (Categories.lua, leaves)
        parts[#parts + 1] = { text = ("|cff5ad75aleaves it to %s, whose own is on (found %s)|r"):format(
            e.leftTo, Date(e.offSince)) }
    elseif e.lacks then
        -- its switch is on, but what it shows comes from an addon that isn't loaded (Categories.lua, needs)
        parts[#parts + 1] = { text = ("|cff5ad75aneeds %s, which isn't loaded: its switch shows nothing|r"):format(
            e.lacks) }
    elseif e.offSince and (e.stale or e.once) then
        -- offVia: the switch is in another module of its package (EllesmereUIQoL goes by EllesmereUI's)
        parts[#parts + 1] = { text = ("|cff5ad75aturned off in %s options (found off %s)|r"):format(
            e.offVia and (e.offVia .. "'s") or "its own", Date(e.offSince)) }
    end
    if act and (act.auto or 0) > 0 and e.stale then
        -- (turned off here, no /reload since: what it does until then is old)
        local before = (e.change and not e.change.live) and "before the /reload" or "before that"
        parts[#parts + 1] = { text = (plates and "|cff8c8c8cseen %d× %s|r"
            or "|cff8c8c8cdid it on its own %d× %s|r"):format(act.auto, before) }
    elseif act and (act.auto or 0) > 0 then
        local s = plates and ("|cff5ad75aseen " .. where .. " %d×|r"):format(act.auto)
            or ("|cff5ad75adid it on its own %d×|r"):format(act.auto)
        if e.once then
            -- (Core.lua, Analyze: once since its switch was off, with clicks of yours too, doesn't count yet)
            s = "|cffffa21fon its own once since then: maybe a key of yours it answered late. It counts the next "
                .. "time|r"
        elseif e.change or e.offSince then
            s = plates and "|cffff7070still shows it|r" or "|cffff7070still does it on its own|r"
        end
        if (act.manual or 0) > 0 then
            s = s .. (" |cffa0a0a0(+%d× on your click)|r"):format(act.manual)
        end
        -- the date of the last time it did it on its own (a click of yours later is not that)
        local when = Date(ns.LastAuto(act) or act.last)
        if plates or not act.api then
            -- over nameplates / on tooltips the sample is what was seen ("Angerclaw Mauler: 7/8"), not code
            parts[#parts + 1] = { text = s .. ("  |cff8c8c8c%s · %s|r"):format(act.api or "?", when) }
        else
            parts[#parts + 1] = { label = s, code = act.api, tail = "|cff8c8c8c" .. when .. "|r" }
        end
    elseif act and (act.manual or 0) > 0 and opts.weak then
        parts[#parts + 1] = { text = ("|cffa0a0a0only on your click / key: %d×|r"):format(act.manual) }
    end
    -- who it was seen with: a card can list many addons, and these are its pairs
    local with = plates and act and (act.auto or 0) > 0 and WithText(act.with, 3)
    if with then parts[#parts + 1] = { text = "|cff8c8c8cwith " .. with .. "|r" } end
    if e.settings then
        for i, s in ipairs(e.settings) do
            if i > 3 then break end
            if s.on then
                parts[#parts + 1] = { label = "|cffffd200setting|r", code = s.path .. " = " .. s.v }
            else
                parts[#parts + 1] = { label = "|cff8c8c8cturned off in settings|r", code = s.path .. " = " .. s.v,
                    dim = true }
            end
        end
    end
    if e.meta then parts[#parts + 1] = { text = "|cff7fb8ffdescription: \"" .. e.meta .. "\"|r" } end
    local h = e.hint
    if h then
        local where = ns.HintPath(h)
        if where then
            parts[#parts + 1] = { text = "|cffffd200switch in " .. e.a.name .. ":|r |cffffffff" .. where .. "|r" }
        elseif h.none then
            parts[#parts + 1] = { text = "|cffff9050no switch for this in " .. e.a.name .. "|r: only Disable stops it"
                .. (type(h.none) == "string" and (" |cff8c8c8c(" .. h.none .. ")|r") or "") }
        elseif h.page then
            parts[#parts + 1] = { text = "|cff8c8c8ca page of " .. e.a.name .. "'s own window: it shows only when you "
                .. "open it|r" }
        elseif h.generic then
            parts[#parts + 1] = { text = "|cff8c8c8cno switch for this found in its saved settings: look in its "
                .. "options|r" }
        end
    end
    if e.manager and not ns.Related(e.manager, e.a.name) then
        parts[#parts + 1] = { text = "|cffc0a0ffchosen in " .. e.manager .. "|r" }
    end
    if opts.weak and e.events then
        parts[#parts + 1] = { label = "|cff8c8c8clistens to|r", code = table.concat(e.events, ", "), dim = true }
    end
    local visible = e.level >= 1 or e.setOff or e.leftTo or e.lacks or e.change or e.a.pendingOff or opts.weak
    if not visible or #parts == 0 then return nil end

    local name = (e.a.enabled and not e.a.pendingOff and "|cffffffff" or "|cff8c8c8c") .. e.a.name .. "|r"
    if e.a.pendingOff then
        name = name .. "  |cffffa21f(turned off: stops after /reload)|r"
    elseif e.a.depOff then
        name = name .. ("  |cff8c8c8c(needs %s, which is off)|r"):format(e.a.depOff)
    elseif not e.a.enabled then
        name = name .. "  |cff8c8c8c(disabled)|r"
    elseif not e.a.loaded then
        name = name .. (e.a.reason == "DEMAND_LOADED" and "  |cff8c8c8c(load on demand)|r"
            or "  |cff8c8c8c(loads after /reload)|r")
    end
    return name, parts
end

-- the sign before a card's heading: click it (the heading) to fold or unfold the card
local FOLD_ICON = { [true] = "|TInterface\\Buttons\\UI-PlusButton-Up:16:16|t", [false] = "|TInterface\\Buttons\\UI-MinusButton-Up:16:16|t" }

-- One category: its heading, then one row per addon (rows can carry buttons). The window draws them as one card.
-- A card folded in the window (AddonOverlapDB.collapsed) keeps only its heading; `full` (Copy as text) shows it all.
local function CatBlock(r, opts, full)
    local cat = r.cat
    local folded = not full and ns.db.collapsed[cat.key] == true
    local label = r.status
    if label == "maybe" and cat.kind == "feature" then label = "similar" end
    -- listed because Addon Overlap turned something off in it (for Undo), also with "Only duplicates": one addon or
    -- none left doing it. With none left it is no weak hint either.
    local undoNote
    if r.touched and not r.dismissed then
        if label == "none" then
            label = "off"
            undoNote = "No addon does it now. It stays listed for Undo: Addon Overlap turned it off here."
        elseif label == "single" then
            undoNote = "Only one addon does it now. It stays listed for Undo: Addon Overlap turned it off in another."
        end
    end
    local st = STATUS[label] or STATUS.none
    local hex, icon, nameHex = st.hex, ICON[label], "ffffff"
    if r.dismissed then hex, icon, nameHex = STATUS.none.hex, ICON.none, "a0a0a0" end
    local head = icon .. "  |cff" .. hex .. st.label .. "|r    |cff" .. nameHex .. cat.name .. "|r"
    local count = r.n >= 2 and ("%d %s"):format(r.n, ns.Plural(r.n, "addon", "addons")) or nil
    -- when two addons were caught at it together: who (red), then when and where (gray), on two short lines
    local clash, clashWhen
    local seen = r.seen
    if seen and (seen.clash or 0) > 0 then
        local seenOn = cat.watch == "plates" or cat.watch == "tips" or cat.watch == "map" or cat.watch == "screen"
        clash = (cat.clashText or (cat.watch == "plates" and "Over the same unit %d×: %s")
            or (cat.watch == "tips" and "On the same tooltip %d×: %s")
            or (cat.watch == "map" and "On the same spots %d×: %s")
            or (cat.watch == "screen" and "On screen at once %d×: %s") or "At the same moment %d×: %s")
            :format(seen.clash, ClashPairs(seen) or ClashNames(seen.clashWith))
        clashWhen = seenOn and ("last: %s, %s"):format(seen.clashSample or "?", Date(seen.clashAt))
            or ("last: %s"):format(Date(seen.clashAt))
    end
    -- a conflict kept on purpose: no chat messages about it (Core.lua, muted conflicts)
    local mute, muteNote
    if r.mute == "all" then
        muteNote = ("|cff8c8c8cChat muted (%s): no messages about it. An addon that starts doing it too is still "
            .. "reported.|r"):format(Date(ns.MutedSince(cat.key)))
        mute = { "Unmute chat", "Addon Overlap writes about this in chat again.", function()
            ns.Unmute(cat.key)
            ns.Print(("%s: chat messages on again."):format(cat.name))
        end }
    elseif r.status == "conflict" or r.mute then
        if r.mute == "part" then
            muteNote = ("|cffffa21fChat muted (%s), but %s joined since: messages are on again.|r")
                :format(Date(ns.MutedSince(cat.key)), table.concat(r.muteNew, ", "))
        end
        mute = { "Mute chat", "You keep these addons on purpose? Addon Overlap stops writing about this in chat: "
            .. "not when they do it, not in the summary at login. It stays listed here.\n\nAn addon that starts doing "
            .. "it later is still reported.\n\n|cff8c8c8cAll chat messages off: /overlap quiet|r", function()
            ns.Mute(cat.key, r.addons)
            ns.Print(("%s: chat muted for |cffffffff%s|r. It stays listed in /overlap.")
                :format(cat.name, table.concat(r.who, " + ")))
        end }
    end
    -- (no conflict left: a chat mute on it doesn't matter, the Unmute chat button stays)
    if undoNote then muteNote = "|cff8c8c8c" .. undoNote .. "|r" end
    -- put aside (AddonOverlapDB.dismissed): no Mute chat, it is quiet anyway; Restore instead of Dismiss
    local dismiss
    if r.dismissed then
        mute = nil
        muteNote = ("|cff8c8c8cDismissed (%s). It comes back when another addon starts doing it too.|r")
            :format(Date(ns.DismissedSince(cat.key)))
        dismiss = { "Restore", "Put it back in the list, with the counts and the chat messages.", function()
            ns.Restore(cat.key)
            ns.Print(("%s: back in the list."):format(cat.name))
        end }
    elseif r.status == "conflict" or r.status == "maybe" then
        dismiss = { "Dismiss", "You checked it and don't need it in the list (you keep it on purpose, or it is a "
            .. "mistake)? It moves to the bottom of the list, grayed, out of the counts and the chat.\n\nIt comes back "
            .. "by itself when another addon starts doing it too. Restore puts it back at once.\n\n|cff8c8c8cA mistake? "
            .. "Copy report, at the top, gives the text for a bug report.|r", function()
            ns.Dismiss(cat.key, r.addons)
            ns.Print(("%s: dismissed. It is at the bottom of /overlap."):format(cat.name))
        end }
    end
    local rows = { {
        kind = "head", status = r.dismissed and "none" or label, head = FOLD_ICON[folded] .. " " .. head,
        count = count, catKey = cat.key, folded = folded, dim = r.dismissed,
        clash = clash and ("|cffff7070" .. clash .. "|r\n|cff9a9a9a" .. clashWhen .. "|r"),
        mute = mute, muteNote = muteNote, dismiss = dismiss,
        text = head .. (count and ("  |cff8c8c8c(" .. count .. ")|r") or "")
            .. (clash and ("\n         |cffff7070" .. clash .. " — " .. clashWhen .. "|r") or "")
            .. (muteNote and ("\n         " .. muteNote) or ""),
    } }
    local any = false
    for _, g in ipairs(r.groups) do
        local first, headRow, folded = true, nil, 0
        -- another module of the same package holds the switch (EllesmereUI for EllesmereUIForeverEssentials): it
        -- has the Turn off, or the switch is already off there. Then no hint on this row.
        local function OtherHasSwitch(e)
            for _, x in ipairs(g) do
                if x ~= e and x.a.enabled and (#ns.SwitchableSettings(x.a.name, cat.key) > 0 or x.change
                    or (x.setOff and not x.setOn)) then return true end
            end
        end
        for _, e in ipairs(g) do
            -- more modules of the same package with only their description: one note on the first line
            if not first and e.level <= 1 and not e.action and not e.settings and not e.change
                and not e.a.pendingOff and not (opts.weak and e.events) then
                folded = folded + 1
            else
                e.manager = e.a.enabled and not e.a.pendingOff and ns.ManagerOf(e.a.name, cat.key) or nil
                e.hint = not OtherHasSwitch(e) and HintOf(e, cat) or nil
                local name, parts = EntryParts(e, opts, cat)
                if name then
                    local row = { kind = "entry", entry = true, first = first, name = name, parts = parts,
                        actions = not r.dismissed and Actions(e, cat) or nil }
                    rows[#rows + 1] = row
                    if first then headRow = row end
                    first = false
                    any = true
                end
            end
        end
        if headRow and folded > 0 then
            headRow.name = headRow.name .. ("  |cff8c8c8c(+%d more %s of this package)|r")
                :format(folded, ns.Plural(folded, "module", "modules"))
        end
    end
    if not any then return nil end
    if folded then
        -- the heading alone, one line: how many addon rows it hides, the Mute chat button stays
        local h, n = rows[1], 0
        for _, row in ipairs(rows) do
            if row.first then n = n + 1 end -- (one per package)
        end
        h.count = h.count or ("%d %s"):format(n, ns.Plural(n, "addon", "addons"))
        h.clash, h.muteNote = nil, nil
        return { h }
    end
    for _, row in ipairs(rows) do
        if row.entry then
            local plain = {}
            for i, p in ipairs(row.parts) do plain[i] = PartText(p) end
            row.text = (row.first and "     • " or "         + ") .. row.name .. "  —  " .. table.concat(plain, "  ·  ")
        end
    end
    return rows
end

-- `full`: every card unfolded (Copy as text)
function UI.BuildBlocks(full)
    local opts = ns.db.opts
    local blocks = {}
    if opts.help then blocks[1] = { kind = "legend", text = LEGEND } end
    local res = ns.results
    if not res then
        blocks[#blocks + 1] = { kind = "empty", text = "First scan in progress…" }
        return blocks
    end
    -- one section: the results `take` picks, or its empty text
    -- (no emptyText: the section is left out when nothing is in it)
    local function Section(sec, take, emptyText)
        local secBlock = { kind = "section", sub = sec.sub }
        blocks[#blocks + 1] = secBlock
        local shown = 0
        for _, key in ipairs({ "auto", "feature" }) do
            for _, r in ipairs(res[key] or {}) do
                if take(r, key) then
                    local rows = CatBlock(r, opts, full)
                    if rows then
                        for _, row in ipairs(rows) do blocks[#blocks + 1] = row end
                        shown = shown + 1
                    end
                end
            end
        end
        secBlock.text = sec.title .. (shown > 0 and ("  |cff8c8c8c(%d)|r"):format(shown) or "")
        if shown == 0 then
            if emptyText then blocks[#blocks + 1] = { kind = "empty", text = emptyText } else blocks[#blocks] = nil end
        end
    end

    local conflicts = {}
    Section(CONFLICTS, function(r, key)
        if r.status ~= "conflict" or r.dismissed then return false end
        conflicts[key] = true
        return true
    end, CONFLICTS.empty)
    for _, sec in ipairs(SECTIONS) do
        Section(sec, function(r, key)
            if key ~= sec.key or r.status == "conflict" or r.dismissed then return false end
            local show = r.status == "maybe" or r.touched or not opts.onlyDup
            if show and r.status == "none" and not opts.weak and not r.touched then show = false end
            return show
        end, conflicts[sec.key] and "Nothing else here: its conflicts are at the top." or sec.empty)
    end
    Section(DISMISSED, function(r) return r.dismissed end, nil)
    return blocks
end

function UI.PlainText()
    local s = ns.summary
    local out = { "Addon Overlap — " .. ns.Day(time()) .. date(" %H:%M") }
    if s then
        out[#out + 1] = ("Addons: %d installed, %d enabled · Conflicts: %d · Possible: %d · Similar modules: %d")
            :format(s.installed, s.enabled, s.conflict, s.maybe, s.similar)
            .. ((s.dismissed or 0) > 0 and (" · Dismissed: %d"):format(s.dismissed) or "")
    end
    for _, b in ipairs(UI.BuildBlocks(true)) do
        if b.kind == "section" or b.kind == "head" then
            out[#out + 1] = ""
            out[#out + 1] = ns.strip(b.text)
        elseif b.kind == "entry" or b.kind == "empty" then
            out[#out + 1] = ns.strip(b.text)
        end
    end
    return table.concat(out, "\n")
end

------------------------------------------------------------------------------------------------ report
-- Every conflict with all its evidence, as text for a bug report: the addons' versions, what each was seen doing (how
-- often, on its own or on your click, when), its settings, what was turned off and since when. In a code block, so it
-- keeps its lines when pasted into a chat or an issue. No one's names: the lines kept from tooltips and nameplates
-- have none (Tooltips.lua, NoNames; Plates.lua, UnitLabel), and this character's name is taken out of the rest (a
-- setting path of its own profile) too.
local function Stamp(ts)
    return type(ts) == "number" and date("%Y-%m-%d %H:%M", ts) or "-"
end

-- `text` with this character's name, as the game gives it or with a space for its dash, put as "<you>"
local function NoOwnName(text)
    local ok, me = pcall(UnitName, "player")
    if not ok or type(me) ~= "string" or (issecretvalue and issecretvalue(me)) or #me < 3 then return text end
    local done = {}
    for _, n in ipairs({ me, (me:gsub("%-", " ")), (me:gsub(" ", "-")) }) do
        if not done[n] then
            done[n] = true
            local p = n:gsub("%p", "%%%0")
            if n:find("^%w") then p = "%f[%w]" .. p end
            if n:find("%w$") then p = p .. "%f[%W]" end
            text = text:gsub(p, "<you>")
        end
    end
    return text
end
UI.NoOwnName = NoOwnName -- (tests)

function UI.ReportText()
    if ns.inventory then ns.Analyze() end
    local out = { "```" }
    local function add(line) out[#out + 1] = line end
    local build = rawget(_G, "GetBuildInfo")
    local gameVer, gameBuild, toc
    if build then
        local v, b, _, t = build()
        gameVer, gameBuild, toc = v, b, t
    end
    local locale = rawget(_G, "GetLocale")
    add(("Addon Overlap %s report · %s"):format(ns.Version(ADDON_NAME) or "?", Stamp(time())))
    add(("Game %s (build %s, interface %s) · locale %s"):format(tostring(gameVer or "?"), tostring(gameBuild or "?"),
        tostring(toc or "?"), locale and tostring(locale()) or "?"))
    local s = ns.summary
    if s then
        add(("Addons: %d installed, %d enabled · Conflicts: %d · Possible: %d · Similar: %d · Dismissed: %d")
            :format(s.installed, s.enabled, s.conflict, s.maybe, s.similar, s.dismissed or 0))
    end
    add(("Actions recorded since %s · last scan %s"):format(Stamp(ns.db.since), Stamp(ns.lastScan)))
    -- the window's filters: "Disabled addons" adds their rows below, "Weak hints" the events they listen to
    local o = ns.db.opts
    add(("Shown: only duplicates %s · weak hints %s · disabled addons %s"):format(o.onlyDup and "on" or "off",
        o.weak and "on" or "off", o.disabled and "on" or "off"))
    local res = ns.results
    local list = {}
    for _, key in ipairs({ "auto", "feature" }) do
        for _, r in ipairs(res and res[key] or {}) do
            if r.status == "conflict" or r.status == "maybe" then list[#list + 1] = r end
        end
    end
    -- conflicts, then possible / similar, then the dismissed ones
    local function rank(r) return r.dismissed and 3 or r.status == "conflict" and 1 or 2 end
    table.sort(list, function(x, y)
        if rank(x) ~= rank(y) then return rank(x) < rank(y) end
        return x.cat.order < y.cat.order
    end)
    if #list == 0 then
        add("")
        add(res and "No conflicts." or "No results yet: the first scan is still running.")
    end
    for _, r in ipairs(list) do
        local cat = r.cat
        local label = r.status == "conflict" and "CONFLICT" or cat.kind == "auto" and "POSSIBLE" or "SIMILAR"
        add("")
        add(("=== %s%s · %s [%s] ==="):format(label,
            r.dismissed and (" (dismissed " .. Stamp(ns.DismissedSince(cat.key)) .. ")") or "", cat.name, cat.key))
        if r.mute then add(("chat muted %s (%s)"):format(Stamp(ns.MutedSince(cat.key)), r.mute)) end
        local seen = r.seen
        if seen and (seen.clash or 0) > 0 then
            add(("together %d×: %s · last %s%s"):format(seen.clash, ClashPairs(seen, 8) or ClashNames(seen.clashWith),
                Stamp(seen.clashAt),
                seen.clashSample and (" · " .. seen.clashSample) or ""))
        end
        for _, g in ipairs(r.groups) do
            for i, e in ipairs(g) do
                local a = e.a
                local head = { (i == 1 and "- " or "  + ") .. a.name .. " " .. (ns.Version(a.name) or "?"),
                    "level " .. e.level }
                if a.depOff then head[#head + 1] = "needs " .. a.depOff .. ", which is off"
                elseif not a.enabled then head[#head + 1] = "disabled" end
                if a.pendingOff then head[#head + 1] = "off after a reload" end
                if e.stale then
                    head[#head + 1] = (e.change and not e.change.live) and "what it did is from before the /reload"
                        or e.leftTo and ("what it did is from before it left it to " .. e.leftTo)
                        or "what it did is from before it was turned off"
                end
                if e.once then head[#head + 1] = "on its own only once since it was off: counts from the second time" end
                if e.change then
                    head[#head + 1] = "turned off here " .. Stamp(e.change.when)
                        .. (e.changeStray and " (not its switch for this: Undo puts it back)" or "")
                end
                if e.leftTo then
                    head[#head + 1] = ("leaves it to %s, whose own is on, found %s"):format(e.leftTo, Stamp(e.offSince))
                elseif e.lacks then
                    head[#head + 1] = ("needs %s for it, which isn't loaded: its switch doesn't count"):format(e.lacks)
                elseif e.offSince then
                    head[#head + 1] = ("found off in %s options %s"):format(e.offVia and (e.offVia .. "'s") or "its own",
                        Stamp(e.offSince))
                end
                local manager = a.enabled and not a.pendingOff and ns.ManagerOf(a.name, cat.key)
                if manager then head[#head + 1] = "chosen in " .. manager end
                add(table.concat(head, " · "))
                local act = e.action
                if act then
                    add(("    %s %s · on its own %d× (last %s) · on your click %d× · last of all %s"):format(
                        act.kind == "window" and "seen:" or "action:", tostring(act.api or "?"), act.auto or 0,
                        Stamp(ns.LastAuto(act)), act.manual or 0, Stamp(act.last)))
                    local with = WithText(act.with)
                    if with then add("    with: " .. with) end
                end
                for _, st in ipairs(e.settings or {}) do
                    -- a choice or a number ("none", "full", 15): how it counts
                    local how = (st.v ~= "on" and st.v ~= "off") and (st.on and " (on)" or " (off)") or ""
                    add(("    setting: %s = %s%s"):format(st.path, st.v, how))
                end
                for _, c in ipairs(e.change and e.change.list or {}) do
                    add("    turned off here: " .. tostring(c.path))
                end
                if e.meta then add("    description: " .. tostring(e.meta)) end
                if e.events then add("    listens to: " .. table.concat(e.events, ", ")) end
            end
        end
    end
    add("```")
    return NoOwnName(table.concat(out, "\n"))
end

------------------------------------------------------------------------------------------------ window
local function MakeButton(parent, text, width, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 24)
    b:SetNormalFontObject(Font("Btn", 13, 1, 0.82, 0))
    b:SetHighlightFontObject(Font("BtnHi", 13, 1, 1, 1))
    b:SetDisabledFontObject(Font("BtnDis", 13, 0.5, 0.5, 0.5))
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
end
UI.MakeButton = MakeButton

local function Tip(owner, title, text)
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    GameTooltip:SetText(title, 1, 1, 1)
    if text then GameTooltip:AddLine(text, 0.85, 0.85, 0.85, true) end
    GameTooltip:Show()
end

-- a check box right of `prev`; returns its label, for the next one to sit after
local function MakeCheck(parent, prev, gap, label, key, tip)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("LEFT", prev, "RIGHT", gap, 0)
    local fs = cb.Text or cb.text
    if not fs then fs = cb:CreateFontString(nil, "OVERLAY") end
    fs:SetFontObject(FONT.Body())
    fs:ClearAllPoints()
    fs:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    fs:SetText(label)
    cb:SetChecked(ns.db.opts[key] and true or false)
    cb:SetScript("OnClick", function(self)
        ns.db.opts[key] = self:GetChecked() and true or false
        UI.Refresh()
    end)
    if tip then
        cb:SetScript("OnEnter", function(self) Tip(self, label, tip) end)
        cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    return fs
end

-- a count at the top: big number, a word, the status color (gray when there are none)
local function MakeChip(parent, def)
    local c = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    c:SetSize(124, 40)
    c:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    c.num = c:CreateFontString(nil, "OVERLAY")
    c.num:SetFontObject(FONT.Chip())
    c.num:SetPoint("LEFT", 12, 0)
    c.word = c:CreateFontString(nil, "OVERLAY")
    c.word:SetFontObject(FONT.Name())
    c.word:SetPoint("LEFT", c.num, "RIGHT", 8, 0)
    c.word:SetText(def.label)
    c.def = def
    c:EnableMouse(true)
    c:SetScript("OnEnter", function(self)
        Tip(self, def.label, def.tip .. (jumps[def.status] and "\n\n|cffffd200Click: go to them in the list.|r" or ""))
    end)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- a click scrolls the list to them (the heading of their section, right above the first one)
    c:SetScript("OnMouseUp", function(_, button)
        local y = button == "LeftButton" and jumps[def.status]
        if not (y and scroll) then return end
        local range = scroll:GetVerticalScrollRange() or 0
        scroll:SetVerticalScroll(math.max(0, math.min(y, range)))
    end)
    return c
end

local function Create()
    if frame then return frame end
    local f = CreateFrame("Frame", "AddonOverlapFrame", UIParent, "BackdropTemplate")
    f:SetSize(W, H)
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    f:SetBackdropColor(0.047, 0.055, 0.075, 0.97)
    f:SetBackdropBorderColor(ACCENT[1], ACCENT[2], ACCENT[3], 0.8)
    tinsert(UISpecialFrames, "AddonOverlapFrame")

    -- title
    local title = f:CreateFontString(nil, "OVERLAY")
    title:SetFontObject(FONT.Title())
    title:SetPoint("TOPLEFT", 16, -14)
    title:SetText("Addon Overlap")
    local sub = f:CreateFontString(nil, "OVERLAY")
    sub:SetFontObject(FONT.Small())
    sub:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 10, 2)
    sub:SetText("addons that do the same job")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)

    -- the counts, then the scan state next to them (two short lines: they never wrap)
    local prev
    for i, def in ipairs(CHIPS) do
        local c = MakeChip(f, def)
        if prev then c:SetPoint("LEFT", prev, "RIGHT", 8, 0) else c:SetPoint("TOPLEFT", 16, -46) end
        chips[i], prev = c, c
    end
    infoFS = f:CreateFontString(nil, "OVERLAY")
    infoFS:SetFontObject(FONT.Small())
    -- one anchor only: a second one on the window's right edge would also pull it to the window's middle
    infoFS:SetPoint("LEFT", prev, "RIGHT", 18, 0)
    infoFS:SetWidth(W - 16 - (#CHIPS * 124 + (#CHIPS - 1) * 8 + 16) - 18)
    infoFS:SetJustifyH("LEFT")
    infoFS:SetSpacing(4)

    -- buttons: everyday ones on the left, the one that forgets data alone on the right
    local scanBtn = MakeButton(f, "Scan again", 110, function() ns.Scan() UI.UpdateSummary() end)
    scanBtn:SetPoint("TOPLEFT", 14, -98)
    local copyBtn = MakeButton(f, "Copy as text", 120, function() UI.ShowCopy() end)
    copyBtn:SetPoint("LEFT", scanBtn, "RIGHT", 8, 0)
    local reportBtn = MakeButton(f, "Copy report", 110, function() UI.ShowCopy(UI.ReportText()) end)
    reportBtn:SetPoint("LEFT", copyBtn, "RIGHT", 8, 0)
    reportBtn:SetScript("OnEnter", function(self)
        Tip(self, "Copy report", "Every conflict with all its evidence: the addons' versions, what each was seen doing "
            .. "and when, its settings, what was turned off. Paste it into a bug report when a conflict is wrong.")
    end)
    reportBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    helpBtn = MakeButton(f, "Help", 100, function()
        ns.db.opts.help = not ns.db.opts.help
        UI.Refresh()
        if ns.db.opts.help and scroll then scroll:SetVerticalScroll(0) end
    end)
    helpBtn:SetPoint("LEFT", reportBtn, "RIGHT", 8, 0)
    -- every card folded to its heading, or (when one is folded) all unfolded again
    foldBtn = MakeButton(f, "Collapse all", 110, function()
        local c = ns.db.collapsed
        if UI.anyFolded then
            wipe(c)
        else
            for _, cat in ipairs(ns.CATEGORIES) do c[cat.key] = true end
        end
        UI.Refresh()
        if scroll then scroll:SetVerticalScroll(0) end
    end)
    foldBtn:SetPoint("LEFT", helpBtn, "RIGHT", 8, 0)
    foldBtn:SetScript("OnEnter", function(self)
        Tip(self, self:GetText(), "Fold every card to its heading line, or unfold them all again. A click on one "
            .. "card's heading folds or unfolds only that card.")
    end)
    foldBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- always there; green once something was turned off here: most changes need a reload
    reloadBtn = MakeButton(f, "Reload UI", 110, function() ReloadUI() end)
    reloadBtn:SetPoint("LEFT", foldBtn, "RIGHT", 20, 0)
    reloadBtn:SetScript("OnEnter", function(self)
        Tip(self, "Reload UI", ns.session.reloadNeeded
            and "You turned something off here: most changes take effect after a reload."
            or "Reloads the interface (/reload).")
    end)
    reloadBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local clearBtn = MakeButton(f, "Clear history", 120, function() ConfirmClear() end)
    clearBtn:SetPoint("TOPRIGHT", -16, -98)

    -- filters
    local showFS = f:CreateFontString(nil, "OVERLAY")
    showFS:SetFontObject(FONT.Small())
    showFS:SetPoint("TOPLEFT", 18, -138)
    showFS:SetText("Show:")
    local last = MakeCheck(f, showFS, 8, "Only duplicates", "onlyDup",
        "Show only features that more than one addon has.")
    last = MakeCheck(f, last, 18, "Weak hints", "weak",
        "Also show addons that only listen to the event, or that did it only when you clicked.")
    MakeCheck(f, last, 18, "Disabled addons", "disabled",
        "Also show addons turned off in the addon list (they don't count as a duplicate).")

    local line = f:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.3)
    line:SetPoint("TOPLEFT", 12, -162)
    line:SetPoint("TOPRIGHT", -12, -162)
    line:SetHeight(1)

    local sf = CreateFrame("ScrollFrame", "AddonOverlapScroll", f, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 14, -170)
    sf:SetPoint("BOTTOMRIGHT", -36, 14)
    content = CreateFrame("Frame", nil, sf)
    content:SetSize(W - 54, 10)
    sf:SetScrollChild(content)
    scroll = sf

    f:SetScript("OnShow", function() UI.Refresh() end)
    f:Hide()
    frame = f
    return f
end

------------------------------------------------------------------------------------------------ drawing the list
local PAD_X, PAD_R = 14, 12 -- inside a card: left (after the color stripe) and right
local CARD_GAP = 10
local ACT_W, ACT_H, ACT_GAP = 96, 22, 4
local ACTIONS_W = 2 * ACT_W + 10 + 8 -- room kept on the right of every addon row

-- a text at x, y (from the list's top left); w = 0: one line as wide as the text. Returns its height and the text.
local function NextFS(font, x, y, w, text, justify, spacing)
    nFs = nFs + 1
    local fs = fsPool[nFs]
    if not fs then
        fs = content:CreateFontString(nil, "OVERLAY")
        fs:SetJustifyV("TOP")
        fs:SetWordWrap(true)
        fsPool[nFs] = fs
    end
    fs:SetFontObject(FONT[font]())
    fs:SetAlpha(dimCard and 0.5 or 1)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetSpacing(spacing or 3)
    fs:SetNonSpaceWrap(false)
    fs:SetWidth(w)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
    fs:SetText(text)
    fs:Show()
    return fs:GetStringHeight(), fs
end

local function TextWidth(fs)
    local w = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()
    if type(w) ~= "number" or w <= 0 then w = fs:GetStringWidth() end
    return math.ceil(w or 0) + 1
end

local function NextTex(layer, x, y, w, h, rgb, a, sub)
    nTex = nTex + 1
    local t = texPool[nTex]
    if not t then
        t = content:CreateTexture(nil, "BACKGROUND")
        texPool[nTex] = t
    end
    t:SetDrawLayer(layer, sub or 0)
    t:SetColorTexture(rgb[1], rgb[2], rgb[3], dimCard and a * 0.5 or a)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
    t:SetSize(w, h)
    t:Show()
end

-- A row button's tooltip goes beside the window, level with the button, so it never covers the rows it explains:
-- right of the window, or left of it when the screen ends there. Call it after GameTooltip:Show(), which sizes it.
local function TipBesideWindow(owner)
    local s, ts = owner:GetEffectiveScale(), GameTooltip:GetEffectiveScale()
    local k = s / ts -- the window's units in the tooltip's
    local fl, fr, ol, oright = frame:GetLeft(), frame:GetRight(), owner:GetLeft(), owner:GetRight()
    local screenRight = UIParent:GetRight() * UIParent:GetEffectiveScale()
    GameTooltip:ClearAllPoints()
    if fr * s + 8 * ts + GameTooltip:GetWidth() * ts <= screenRight then
        GameTooltip:SetPoint("TOPLEFT", owner, "TOPRIGHT", (fr - oright) * k + 8, 0)
    else
        GameTooltip:SetPoint("TOPRIGHT", owner, "TOPLEFT", -((ol - fl) * k + 8), 0)
    end
end

local function ActionButton(i)
    local b = btnPool[i]
    if b then return b end
    b = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    b:SetSize(ACT_W, ACT_H)
    b:SetHighlightFontObject(Font("ActHi", 13, 1, 1, 1))
    b:SetScript("OnClick", function(self)
        if GameTooltip then GameTooltip:Hide() end
        if self.fn then self.fn() end
        UI.Refresh()
    end)
    b:SetScript("OnEnter", function(self)
        if not self.tip then return end
        local beside = frame and frame:GetRight() and self:GetRight()
        GameTooltip:SetOwner(self, beside and "ANCHOR_NONE" or "ANCHOR_LEFT")
        GameTooltip:SetText(self.label or "", 1, 1, 1)
        GameTooltip:AddLine(self.tip, 0.85, 0.85, 0.85, true)
        GameTooltip:Show()
        if beside then TipBesideWindow(self) end
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    btnPool[i] = b
    return b
end

-- the next row button, its top right corner `right` from the list's right edge and `top` down from its top
-- act = { label, tooltip, onClick, style }
local function PlaceButton(act, right, top)
    nBtn = nBtn + 1
    local btn = ActionButton(nBtn)
    btn:ClearAllPoints()
    btn:SetPoint("TOPRIGHT", content, "TOPRIGHT", right, -top)
    btn:SetNormalFontObject(BTN_FONT[act[4] or "primary"]())
    btn:SetText(act[1])
    btn.label, btn.tip, btn.fn = act[1], act[2], act[3]
    btn:Show()
end

-- A card's heading is a button: a click folds the card to its heading, or unfolds it (AddonOverlapDB.collapsed).
local foldPool, nFold = {}, 0
local function FoldArea(catKey, top, w, h)
    nFold = nFold + 1
    local b = foldPool[nFold]
    if not b then
        b = CreateFrame("Button", nil, content)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.05)
        b:SetScript("OnClick", function(self)
            local c = ns.db.collapsed
            c[self.catKey] = not c[self.catKey] or nil
            UI.Refresh()
        end)
        foldPool[nFold] = b
    end
    b.catKey = catKey
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -top)
    b:SetSize(w, h)
    b:Show()
end

local WHITE_RGB = { 1, 1, 1 }

-- Code split where it can break: after each "." of a path and each ", " of a list. "= off" stays with its key.
local function CodeTokens(code)
    local out, start = {}, 1
    while start <= #code do
        local e = code:find("[.,]", start)
        if not e then
            out[#out + 1] = code:sub(start)
            break
        end
        e = select(2, code:find("^%s*", e + 1)) -- the spaces after a comma go with it
        out[#out + 1] = code:sub(start, e)
        start = e + 1
    end
    return out
end

-- Puts code longer than maxW on several lines, breaking between keys, not inside them.
local function WrapCode(fs, code, maxW)
    local lines, cur = {}, ""
    for _, t in ipairs(CodeTokens(code)) do
        if cur == "" then
            cur = t
        else
            fs:SetText(cur .. t)
            if TextWidth(fs) > maxW then
                lines[#lines + 1] = (cur:gsub("%s+$", ""))
                cur = t
            else
                cur = cur .. t
            end
        end
    end
    lines[#lines + 1] = cur
    fs:SetText(table.concat(lines, "\n"))
end

-- One evidence line at x, y, at most w wide: words, and code in its own dark field. What doesn't fit on the
-- line goes to the next one; code longer than a whole line breaks inside its field. Returns the height used.
local function PartLine(p, x, y, w)
    if not p.code then
        return (NextFS("Detail", x, y, w, p.text, nil, 4))
    end
    local items = {}
    if p.label then items[#items + 1] = { text = p.label } end
    items[#items + 1] = { code = p.code, dim = p.dim }
    if p.tail then items[#items + 1] = { text = p.tail } end
    local cx, top, lineH = x, y, CODE_H
    for _, it in ipairs(items) do
        if it.text then
            local h, fs = NextFS("Detail", cx, top, 0, it.text)
            local tw = TextWidth(fs)
            if cx > x and cx + tw > x + w then
                top, cx, lineH = top + lineH + 4, x, CODE_H
            end
            if tw > w then
                fs:SetWidth(w)
                tw, h = w, fs:GetStringHeight()
            end
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", content, "TOPLEFT", cx, -(top + 2))
            lineH = math.max(lineH, h + 2)
            cx = cx + tw + 6
        else
            local h, fs = NextFS(it.dim and "CodeDim" or "Code", cx, top, 0, it.code)
            local tw = TextWidth(fs)
            local boxW = tw + 2 * CODE_PAD
            if cx > x and cx + boxW > x + w then
                top, cx, lineH = top + lineH + 4, x, CODE_H
            end
            if boxW > w then
                boxW, tw = w, w - 2 * CODE_PAD
                WrapCode(fs, it.code, tw)
                fs:SetNonSpaceWrap(true) -- a single key longer than the line still breaks
                fs:SetWidth(tw)
                h = fs:GetStringHeight()
            end
            local boxH = math.max(CODE_H, h + 6)
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", content, "TOPLEFT", cx + CODE_PAD, -(top + math.floor((boxH - h) / 2)))
            NextTex("ARTWORK", cx, top, boxW, boxH, CODE_EDGE, 0.16, 1)
            NextTex("ARTWORK", cx + 1, top + 1, boxW - 2, boxH - 2, CODE_BG, 0.92, 2)
            lineH = math.max(lineH, boxH)
            cx = cx + boxW + 6
        end
    end
    return top + lineH - y
end

function UI.Render(blocks)
    nFs, nTex, nBtn, nFold = 0, 0, 0, 0
    dimCard = false
    UI.anyFolded = false -- (the Collapse all / Expand all button)
    wipe(jumps)
    local width = content:GetWidth() - 2
    local y = 4
    local card -- the open card: { top, rgb }
    local sectionY -- the top of the section being drawn (a count's click goes there)

    local function closeCard()
        if not card then return end
        local h = y - card.top
        NextTex("BACKGROUND", 0, card.top, width, h, WHITE_RGB, 0.045)
        NextTex("BORDER", 0, card.top, 3, h, card.rgb, 0.9)
        y = y + CARD_GAP
        card = nil
        dimCard = false
    end

    for i, b in ipairs(blocks) do
        if b.kind ~= "entry" then closeCard() end
        if b.kind == "legend" or b.kind == "empty" then
            card = { top = y, rgb = b.kind == "legend" and ACCENT or GRAY }
            y = y + 12
            y = y + NextFS(b.kind == "legend" and "Detail" or "Small", PAD_X, y, width - PAD_X - PAD_R, b.text, nil, 4)
            y = y + 12
            closeCard()
        elseif b.kind == "section" then
            if i > 1 then y = y + 10 end
            sectionY = y
            y = y + NextFS("Section", 2, y, width - 4, b.text) + 2
            if b.sub then y = y + NextFS("Small", 2, y, width - 4, b.sub) end
            y = y + 6
            NextTex("BORDER", 2, y, width - 4, 1, ACCENT, 0.35)
            y = y + 12
        elseif b.kind == "head" then
            -- (a dismissed card's status is "none": the counts leave it out too)
            if not jumps[b.status] then jumps[b.status] = math.max(0, (sectionY or y) - 4) end
            card = { top = y, rgb = (STATUS[b.status] or STATUS.none).rgb }
            dimCard = b.dim and true or false
            y = y + 12
            -- the count on the right; the Mute chat button, when there is one, at the edge right of it, and
            -- Dismiss / Restore left of that
            local right = 110
            local bx = -(content:GetWidth() - width) - PAD_R
            local nHead = 0
            for _, act in ipairs({ b.mute or false, b.dismiss or false }) do
                if act then
                    PlaceButton(act, bx, y - 3)
                    bx = bx - ACT_W - ACT_GAP
                    right = right + ACT_W + (nHead == 0 and 8 or ACT_GAP)
                    nHead = nHead + 1
                end
            end
            local h = NextFS("Head", PAD_X, y, width - PAD_X - PAD_R - right, b.head)
            NextFS("Small", width - PAD_R - right, y + 2, 110, b.count or "", "RIGHT")
            y = y + math.max(h, nHead > 0 and ACT_H - 3 or 0)
            -- the heading line folds and unfolds the card (not over its buttons)
            FoldArea(b.catKey, card.top, width - (nHead > 0 and PAD_R + nHead * (ACT_W + ACT_GAP) or 0),
                y + 6 - card.top)
            if b.folded then UI.anyFolded = true end
            if b.clash then
                y = y + 4
                y = y + NextFS("Detail", PAD_X, y, width - PAD_X - PAD_R, b.clash)
            end
            if b.muteNote then
                y = y + 4
                y = y + NextFS("Small", PAD_X, y, width - PAD_X - PAD_R, b.muteNote)
            end
            y = y + 10
        elseif b.kind == "entry" then
            local x
            if b.first then
                -- a thin line between addons (the first one also closes the heading)
                NextTex("BORDER", PAD_X, y, width - PAD_X - PAD_R, 1, WHITE_RGB, 0.08)
                y = y + 10
                x = PAD_X
            else
                -- another module of the same package: right under it, pushed in
                y = y - 4
                x = PAD_X + 18
            end
            local textW = width - x - PAD_R - ACTIONS_W
            local name = b.first and b.name or ("|cff8c8c8c+|r  " .. b.name)
            local h = NextFS("Name", x, y, textW, name)
            local py = y + h + 4
            for _, p in ipairs(b.parts or {}) do
                py = py + PartLine(p, x + 12, py, textW - 12) + 4
            end
            local rowH = py - 4 - y
            local acts = b.actions
            if acts and #acts > 0 then
                -- the buttons sit on the right, the last one (the whole addon) at the edge and a bit apart
                local bx = -(content:GetWidth() - width) - PAD_R
                for j = #acts, 1, -1 do
                    local act = acts[j]
                    PlaceButton(act, bx, y - 3)
                    bx = bx - ACT_W - (act[4] == "danger" and 10 or ACT_GAP)
                end
                if rowH < ACT_H - 3 then rowH = ACT_H - 3 end
            end
            y = y + rowH + 10
        end
    end
    closeCard()

    for i = nFs + 1, #fsPool do fsPool[i]:Hide() end
    for i = nTex + 1, #texPool do texPool[i]:Hide() end
    for i = nBtn + 1, #btnPool do btnPool[i]:Hide() end
    for i = nFold + 1, #foldPool do foldPool[i]:Hide() end
    content:SetHeight(y + 8)
end

function UI.UpdateSummary()
    if not infoFS then return end
    if reloadBtn then
        reloadBtn:SetNormalFontObject(ns.session.reloadNeeded and Font("BtnReload", 13, 0.4, 1, 0.4)
            or Font("Btn", 13, 1, 0.82, 0))
    end
    if helpBtn then helpBtn:SetText(ns.db.opts.help and "Hide help" or "Help") end
    if foldBtn then foldBtn:SetText(UI.anyFolded and "Expand all" or "Collapse all") end
    local s = ns.summary
    for _, c in ipairs(chips) do
        local n = s and s[c.def.key]
        local on = (n or 0) > 0
        local rgb = on and STATUS[c.def.status].rgb or GRAY
        c.num:SetText(n and tostring(n) or "…")
        c.num:SetTextColor(rgb[1], rgb[2], rgb[3])
        c:SetBackdropColor(rgb[1], rgb[2], rgb[3], on and 0.14 or 0.05)
        c:SetBackdropBorderColor(rgb[1], rgb[2], rgb[3], on and 0.75 or 0.3)
    end
    local line1 = s and ("|cffffffff%d|r addons installed  ·  |cffffffff%d|r enabled"):format(s.installed, s.enabled)
        or "Counting addons…"
    local line2
    if ns.scanCo then
        line2 = ("|cffffd200Scanning addon settings… %d/%d|r"):format(ns.scanProgress.done, ns.scanProgress.total)
    else
        line2 = ("Last scan %s  ·  actions recorded since %s")
            :format(ns.lastScan and date("%H:%M", ns.lastScan) or "—", ns.Day(ns.db.since))
    end
    infoFS:SetText(line1 .. "\n" .. line2)
end

function UI.Refresh()
    if not frame or not frame:IsShown() then return end
    if ns.inventory then ns.Analyze() end
    UI.Render(UI.BuildBlocks())
    UI.UpdateSummary()
end

local refreshPending
function UI.OnData(now)
    if not frame or not frame:IsShown() then return end
    if now then UI.Refresh() return end
    if refreshPending then return end
    refreshPending = true
    C_Timer.After(0.5, function()
        refreshPending = false
        UI.Refresh()
    end)
end

function UI.OnProgress()
    if frame and frame:IsShown() then UI.UpdateSummary() end
end

function UI.Show()
    if not ns.db then ns.InitDB() end
    Create()
    frame:Show()
    if not ns.scanCo and (not ns.lastScan or time() - ns.lastScan > 60) then ns.Scan() end
    UI.Refresh()
end

function UI.Toggle()
    if frame and frame:IsShown() then frame:Hide() else UI.Show() end
end

------------------------------------------------------------------------------------------------ copy window
-- `text`: what to show, else the list as plain text (Copy as text)
function UI.ShowCopy(text)
    if not copyFrame then
        local f = CreateFrame("Frame", "AddonOverlapCopyFrame", UIParent, "BackdropTemplate")
        f:SetSize(760, 520)
        f:SetPoint("CENTER", 0, 20)
        f:SetFrameStrata("DIALOG")
        f:SetToplevel(true)
        f:EnableMouse(true)
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        f:SetBackdropColor(0.03, 0.03, 0.04, 0.98)
        f:SetBackdropBorderColor(ACCENT[1], ACCENT[2], ACCENT[3], 0.8)
        tinsert(UISpecialFrames, "AddonOverlapCopyFrame")

        local hint = f:CreateFontString(nil, "OVERLAY")
        hint:SetFontObject(FONT.Small())
        hint:SetPoint("TOPLEFT", 14, -12)
        hint:SetText("The text is selected: press Ctrl+C to copy it. Esc closes this window.")

        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -2, -2)

        local sf = CreateFrame("ScrollFrame", "AddonOverlapCopyScroll", f, "UIPanelScrollFrameTemplate")
        sf:SetPoint("TOPLEFT", 12, -36)
        sf:SetPoint("BOTTOMRIGHT", -34, 12)
        local eb = CreateFrame("EditBox", nil, sf)
        eb:SetMultiLine(true)
        eb:SetAutoFocus(false)
        eb:SetMaxLetters(0)
        eb:SetFontObject(FONT.Body())
        eb:SetWidth(700)
        eb:SetScript("OnEscapePressed", function() f:Hide() end)
        sf:SetScrollChild(eb)
        copyFrame, copyBox = f, eb
    end
    copyBox:SetText(text or UI.PlainText())
    copyFrame:Show()
    copyBox:SetFocus()
    copyBox:HighlightText()
end
