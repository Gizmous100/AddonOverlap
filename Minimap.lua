-- Addon Overlap: the button on the edge of the minimap. Left-click opens the window, right-click scans again,
-- drag moves it around the map. /overlap minimap hides or shows it. Minimap addons that gather buttons into a
-- drawer (EllesmereUI Minimap and others) pick it up like any other: it is a named Button on the Minimap.
local _, ns = ...

local MB = {}
ns.MinimapButton = MB

local ICON = "Interface\\Icons\\INV_Misc_Spyglass_03"
local RADIUS_PAD = 5 -- how far outside the map's edge the button's center sits
local button

-- for each quarter of the map (right-top, left-top, right-bottom, left-bottom): round there, or a square corner
local SHAPES = {
    ["ROUND"] = { true, true, true, true },
    ["SQUARE"] = { false, false, false, false },
    ["CORNER-TOPLEFT"] = { false, false, false, true },
    ["CORNER-TOPRIGHT"] = { false, false, true, false },
    ["CORNER-BOTTOMLEFT"] = { false, true, false, false },
    ["CORNER-BOTTOMRIGHT"] = { true, false, false, false },
    ["SIDE-LEFT"] = { false, true, false, true },
    ["SIDE-RIGHT"] = { true, false, true, false },
    ["SIDE-TOP"] = { false, false, true, true },
    ["SIDE-BOTTOM"] = { true, true, false, false },
    ["TRICORNER-TOPLEFT"] = { false, true, true, true },
    ["TRICORNER-TOPRIGHT"] = { true, false, true, true },
    ["TRICORNER-BOTTOMLEFT"] = { true, true, false, true },
    ["TRICORNER-BOTTOMRIGHT"] = { true, true, true, false },
}

local function Opts()
    local o = ns.db.opts
    if type(o.minimapAngle) ~= "number" then o.minimapAngle = 200 end
    return o
end

local function Place(angle)
    if not button or button:GetParent() ~= Minimap then return end -- a drawer addon owns it now
    local a = math.rad(angle)
    local x, y = math.cos(a), math.sin(a)
    local q = 1
    if x < 0 then q = q + 1 end
    if y > 0 then q = q + 2 end
    local shape = "ROUND"
    if GetMinimapShape then
        local ok, s = pcall(GetMinimapShape)
        if ok and type(s) == "string" then shape = s end
    end
    local quads = SHAPES[shape] or SHAPES.ROUND
    local w = Minimap:GetWidth() / 2 + RADIUS_PAD
    local h = Minimap:GetHeight() / 2 + RADIUS_PAD
    if quads[q] then
        x, y = x * w, y * h
    else -- a square corner: follow the edge
        local dw, dh = math.sqrt(2 * w * w) - 10, math.sqrt(2 * h * h) - 10
        x = math.max(-w, math.min(x * dw, w))
        y = math.max(-h, math.min(y * dh, h))
    end
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function FollowCursor()
    local mx, my = Minimap:GetCenter()
    if not mx then return end
    local px, py = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    px, py = px / scale, py / scale
    local angle = math.deg(math.atan2(py - my, px - mx)) % 360
    Opts().minimapAngle = angle
    Place(angle)
end

local function ShowTooltip(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Addon Overlap")
    GameTooltip:AddLine("Addons doing the same job (auto sell, auto accept...)", 0.8, 0.8, 0.8, true)
    local s = ns.summary
    if ns.scanCo then
        GameTooltip:AddLine(("Scanning addon settings… %d/%d"):format(ns.scanProgress.done, ns.scanProgress.total),
            1, 0.82, 0)
    elseif s then
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine("Conflicts", tostring(s.conflict), 1, 0.33, 0.33, 1, 1, 1)
        GameTooltip:AddDoubleLine("Possible", tostring(s.maybe), 1, 0.64, 0.12, 1, 1, 1)
        GameTooltip:AddDoubleLine("Similar modules", tostring(s.similar), 1, 0.82, 0.3, 1, 1, 1)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Left-click: open the list", 0.6, 0.6, 0.6)
    GameTooltip:AddLine("Right-click: scan again", 0.6, 0.6, 0.6)
    GameTooltip:AddLine("Drag: move the button   ·   /overlap minimap: hide it", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function Create()
    local b = CreateFrame("Button", "AddonOverlapMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    if b.SetFixedFrameStrata then b:SetFixedFrameStrata(true) end
    if b.SetFixedFrameLevel then b:SetFixedFrameLevel(true) end
    b:RegisterForClicks("AnyUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(24, 24)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetPoint("CENTER")

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetTexture(ICON)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    icon:SetPoint("CENTER")
    b.icon = icon

    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetSize(50, 50)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")

    b:SetScript("OnClick", function(self, mouse)
        if mouse == "RightButton" then
            ns.Scan()
            ns.UI.Show()
        else
            ns.UI.Toggle()
        end
        if GameTooltip and GameTooltip:IsOwned(self) then ShowTooltip(self) end
    end)
    b:SetScript("OnMouseDown", function() icon:SetPoint("CENTER", 1, -1) end)
    b:SetScript("OnMouseUp", function() icon:SetPoint("CENTER") end)
    b:SetScript("OnEnter", ShowTooltip)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    b:SetScript("OnDragStart", function(self)
        if self:GetParent() ~= Minimap then return end -- inside a drawer: the drawer decides where it goes
        if GameTooltip then GameTooltip:Hide() end
        self:SetScript("OnUpdate", FollowCursor)
    end)
    b:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        icon:SetPoint("CENTER")
    end)
    return b
end

function MB.Init()
    if button or not Minimap or not ns.db then return end
    local o = Opts()
    button = Create()
    Place(o.minimapAngle)
    if o.minimapHide then button:Hide() end
end

-- /overlap minimap
function MB.Toggle()
    local o = Opts()
    o.minimapHide = not o.minimapHide
    if not button then MB.Init() end
    if button then
        if o.minimapHide then button:Hide() else button:Show() end
    end
    ns.Print(o.minimapHide and "minimap button hidden. |cffffffff/overlap minimap|r shows it again."
        or "minimap button shown.")
end
