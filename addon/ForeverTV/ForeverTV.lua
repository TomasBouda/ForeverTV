-- Gazzik's TV (the ForeverTV addon; ADR 0011 keeps the folder, ForeverTVDB and /ftv). Draws a frame with four corner markers; the desktop app finds them on the screen and lays its
-- click-through video window over the black area, so clicks on the video land here, also in combat. The only thing
-- the app reads besides the position are the play state, volume, protocol, subtitle and skip cells right of the top-left
-- marker. No game data
-- is read or shown to the app.

local TITLE_HEIGHT = 26
local FOOTER_HEIGHT = 22
local CELL = 6
local BAND = CELL
local MARKER_WIDTH = CELL * 3
-- The minimum height lets the casing's control column (124 + 64 fixed pixels) fit between rails that cover the title and
-- footer (ADR 0014): 183 + 2 * 6 + 26 + 22 = 243, column 195.
local MIN_VIDEO_WIDTH, MIN_VIDEO_HEIGHT = 240, 183
local DEFAULT_VIDEO_WIDTH, DEFAULT_VIDEO_HEIGHT = 640, 360

-- The colours and their order per corner must match MarkerDetector.cs.
local MAGENTA, GREEN, CYAN = { 1, 0, 1 }, { 0, 1, 0 }, { 0, 1, 1 }

local PLAY_BUTTON_WIDTH = 64
local VOLUME_BUTTON_WIDTH = 64
local GEAR_BUTTON_WIDTH = 24
-- The skip keys (ADR 0018): label, seconds, tooltip.
local SKIPS = {
    { "-1m", -60, "Back 1 minute" }, { "-10s", -10, "Back 10 seconds" },
    { "+10s", 10, "Forward 10 seconds" }, { "+1m", 60, "Forward 1 minute" },
}
-- Picture sizes of the SIZE jumper and the plain frame's settings: name, video width, video height.
local SIZES = { { "S", 480, 270 }, { "M", 640, 360 }, { "L", 960, 540 } }

-- Gazzik's line (ADR 0011): the TV is a Gazzik Telecom device. Its name sits on the model plate of the casing.
local TITLE = "Gazzik's TV"
local MAKER = "GAZZIK INDUSTRIES UNLIMITED \194\183 TELECOM"
-- The CRT phosphor green of Gazzik's devices (design/gazziks/style.md), dimmed text on the empty screen.
local PHOSPHOR = { 0.22, 1, 0.48 }

local frame = CreateFrame("Frame", "ForeverTVFrame", UIParent)
frame:Hide()
frame:SetFrameStrata("MEDIUM")
frame:SetMovable(true)
frame:SetResizable(true)
frame:SetClampedToScreen(true)
frame:EnableMouse(true)

local background = frame:CreateTexture(nil, "BACKGROUND")
background:SetAllPoints(frame)
background:SetColorTexture(0.08, 0.08, 0.1, 1)

local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
title:SetPoint("LEFT", frame, "TOPLEFT", 8, -TITLE_HEIGHT / 2)
title:SetPoint("RIGHT", frame, "TOPRIGHT", -(TITLE_HEIGHT + PLAY_BUTTON_WIDTH + VOLUME_BUTTON_WIDTH + GEAR_BUTTON_WIDTH + 16),
    -TITLE_HEIGHT / 2)
title:SetJustifyH("LEFT")

local closeButton = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
closeButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
closeButton:SetSize(TITLE_HEIGHT, TITLE_HEIGHT)

-- Play/pause. The app reads the state from a colour cell, so it works in combat too.
local playButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
playButton:SetSize(PLAY_BUTTON_WIDTH, TITLE_HEIGHT - 6)
playButton:SetPoint("RIGHT", closeButton, "LEFT", -4, 0)

-- Volume in the plain frame (ADR 0013); the casing has its speaker instead.
local volumeButton = CreateFrame("Button", "ForeverTVPlainVolume", frame, "UIPanelButtonTemplate")
volumeButton:SetSize(VOLUME_BUTTON_WIDTH, TITLE_HEIGHT - 6)
volumeButton:SetPoint("RIGHT", playButton, "LEFT", -4, 0)
volumeButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
volumeButton:EnableMouseWheel(true)

-- The gear opens the plain frame's settings (the casing has its settings drawer instead).
local gearButton = CreateFrame("Button", "ForeverTVGear", frame, "UIPanelButtonTemplate")
gearButton:SetSize(GEAR_BUTTON_WIDTH, TITLE_HEIGHT - 6)
gearButton:SetPoint("RIGHT", volumeButton, "LEFT", -4, 0)
local gearIcon = gearButton:CreateTexture(nil, "OVERLAY")
gearIcon:SetTexture("Interface\\Buttons\\UI-OptionsButton")
gearIcon:SetSize(14, 14)
gearIcon:SetPoint("CENTER", gearButton, "CENTER", 0, 0)
local settingsPanel

local footer = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
footer:SetPoint("LEFT", frame, "BOTTOMLEFT", 8, FOOTER_HEIGHT / 2)
footer:SetText("Drag to move, corner to resize. /ftv hides it, /ftv tv for the casing.")

-- One UI unit = one physical pixel, as on the PixelBridge strip, so that a marker cell is exactly 6 px.
local function ApplyScale()
    local _, height = GetPhysicalScreenSize()
    if height and height > 0 then
        frame:SetScale((768 / height) / UIParent:GetEffectiveScale())
    end
end

local function Round(value)
    return math.floor(value + 0.5)
end

local function Refresh()
    title:SetText(TITLE)
end

local function SavePlace()
    local left, top = frame:GetLeft(), frame:GetTop()
    if not left or not top then return end
    left, top = Round(left), Round(top)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    local width, height = Round(frame:GetWidth()), Round(frame:GetHeight())
    frame:SetSize(width, height)
    ForeverTVDB.left, ForeverTVDB.top = left, top
    ForeverTVDB.width, ForeverTVDB.height = width, height
end

local function DefaultSize()
    return DEFAULT_VIDEO_WIDTH + 2 * BAND, DEFAULT_VIDEO_HEIGHT + TITLE_HEIGHT + FOOTER_HEIGHT + 2 * BAND
end

-- The frame never grows past the screen: one UI unit is one physical pixel, and the casing, the antenna and the drawer
-- need room around it. A saved size from before this limit is cut down on login, so the crank is always reachable.
local SCREEN_ROOM_X, SCREEN_ROOM_Y = 120, 160

local function MaxSize()
    local width, height = GetPhysicalScreenSize()
    if not width or width <= 0 or not height or height <= 0 then return nil end
    return width - SCREEN_ROOM_X, height - SCREEN_ROOM_Y
end

-- Default size in the middle of the screen: the RESET pad and /ftv reset.
local function ResetPlace()
    frame.moving, frame.sizing = false, false
    frame:StopMovingOrSizing()
    frame:SetSize(DefaultSize())
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    SavePlace()
end

local function StopMoving()
    if frame.moving then
        frame.moving = false
        frame:StopMovingOrSizing()
        SavePlace()
        Refresh()
    end
end

local function StopSizing()
    if frame.sizing then
        frame.sizing = false
        frame:StopMovingOrSizing()
        SavePlace()
    end
end

-- The LOCK switch on the TV's settings board keeps it where it is.
local function Locked()
    return ForeverTVDB and ForeverTVDB.locked
end

-- Tooltips must never cover a corner marker: the app would lose the TV and pause the video (reported on CurseForge,
-- 2026-12-14: at the screen's right edge the game pushes a tooltip back over the TV). So the addon places its own
-- tooltips: beside the control where that is on the screen and clear of the frame, else beside the whole frame, and
-- none when no side has room. One frame unit is one physical pixel (ApplyScale); the rest is converted to it.
local function Measure(value, fallback)
    if issecretvalue and issecretvalue(value) then return fallback end
    if type(value) ~= "number" or value <= 0 then return fallback end
    return value
end

local function Edges(region)
    local left, right, top, bottom = region:GetLeft(), region:GetRight(), region:GetTop(), region:GetBottom()
    if not left or not right or not top or not bottom then return nil end
    local scale = region:GetEffectiveScale() / frame:GetEffectiveScale()
    return { left = left * scale, right = right * scale, top = top * scale, bottom = bottom * scale }
end

local TIP_GAP = 4
local TIP_SIDES = { "right", "above", "below", "left" }

local function PlaceTip(owner)
    local screenWidth, screenHeight = GetPhysicalScreenSize()
    local control = Edges(owner)
    if not control or not screenWidth or screenWidth <= 0 then
        GameTooltip:Hide()
        return
    end
    -- A hidden TV has no markers to keep clear of.
    local tv = frame:IsShown() and Edges(frame) or nil
    local scale = GameTooltip:GetEffectiveScale() / frame:GetEffectiveScale()
    local width, height = Measure(GameTooltip:GetWidth(), 260) * scale, Measure(GameTooltip:GetHeight(), 80) * scale

    local function Try(side, box)
        local x = math.max(0, math.min((control.left + control.right - width) / 2, screenWidth - width))
        local y = math.min(control.top + height, screenHeight)
        if side == "right" then
            x = box.right + TIP_GAP
        elseif side == "left" then
            x = box.left - TIP_GAP - width
        elseif side == "above" then
            y = box.top + TIP_GAP + height
        else
            y = box.bottom - TIP_GAP
        end
        if x < 0 or x + width > screenWidth or y > screenHeight or y - height < 0 then return false end
        if tv and x < tv.right and x + width > tv.left and y > tv.bottom and y - height < tv.top then return false end
        GameTooltip:ClearAllPoints()
        GameTooltip:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
        return true
    end

    for _, side in ipairs(TIP_SIDES) do
        if Try(side, control) then return end
    end
    if tv then
        local both = {
            left = math.min(tv.left, control.left), right = math.max(tv.right, control.right),
            top = math.max(tv.top, control.top), bottom = math.min(tv.bottom, control.bottom),
        }
        -- A control inside the frame: the nearer of above and below first.
        local near, far = "below", "above"
        if control.top + control.bottom > tv.top + tv.bottom then near, far = "above", "below" end
        if Try(near, both) or Try(far, both) or Try("right", both) or Try("left", both) then return end
    end
    GameTooltip:Hide()
end

-- A tooltip of this addon: the heading, then lines { text, red, green, blue }.
local function ShowTip(owner, heading, lines)
    if ForeverTVDB.noTips then return end
    GameTooltip:SetOwner(owner, "ANCHOR_NONE")
    GameTooltip:SetText(heading)
    for _, line in ipairs(lines or {}) do GameTooltip:AddLine(line[1], line[2], line[3], line[4]) end
    GameTooltip:Show()
    PlaceTip(owner)
end

-- The TV moves or grows under a tooltip that stays where it was.
local function HideTip()
    GameTooltip:Hide()
end

local function StartSizing()
    if Locked() then return end
    HideTip()
    frame.sizing = true
    frame:StartSizing("BOTTOMRIGHT")
end

local function StartMoving()
    if Locked() then return end
    HideTip()
    frame.moving = true
    frame:StartMoving()
end

-- The area under the video window. It takes the clicks that pass through.
local video = CreateFrame("Button", nil, frame)
video:SetPoint("TOPLEFT", frame, "TOPLEFT", BAND, -(TITLE_HEIGHT + BAND))
video:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -BAND, FOOTER_HEIGHT + BAND)
video:RegisterForClicks("LeftButtonUp", "RightButtonUp")
video:RegisterForDrag("LeftButton")
video:EnableMouseWheel(true)

local videoBackground = video:CreateTexture(nil, "BACKGROUND")
videoBackground:SetAllPoints(video)
videoBackground:SetColorTexture(0, 0, 0, 1)

local waiting = video:CreateFontString(nil, "OVERLAY", "GameFontNormal")
waiting:SetPoint("CENTER", video, "CENTER", 0, 0)
waiting:SetText("Start the Gazzik's TV app (ForeverTV). Its picture appears here.")

-- Swallow clicks and the wheel on the video so they do not fall through to the world under the frame.
video:SetScript("OnClick", function() end)
video:SetScript("OnMouseWheel", function() end)
video:SetScript("OnDragStart", StartMoving)
video:SetScript("OnDragStop", StopMoving)

frame:RegisterForDrag("LeftButton")
frame:SetScript("OnDragStart", StartMoving)
frame:SetScript("OnDragStop", StopMoving)

local grip = CreateFrame("Button", nil, frame)
grip:SetSize(FOOTER_HEIGHT, FOOTER_HEIGHT)
grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
local gripTexture = grip:CreateTexture(nil, "OVERLAY")
gripTexture:SetAllPoints(grip)
gripTexture:SetColorTexture(0.6, 0.6, 0.65, 1)
grip:SetScript("OnMouseDown", StartSizing)
grip:SetScript("OnMouseUp", StopSizing)
grip:SetScript("OnHide", StopSizing)

-- Above the video and flush with its corners, in a band the video window never covers.
local function Marker(point, x, y, first, second, third)
    local holder = CreateFrame("Frame", nil, frame)
    holder:SetFrameLevel(frame:GetFrameLevel() + 10)
    holder:SetSize(MARKER_WIDTH, CELL)
    holder:SetPoint(point, frame, point, x, y)
    local colours = { first, second, third }
    local index = 1
    while index <= 3 do
        local colour = colours[index]
        local cell = holder:CreateTexture(nil, "OVERLAY")
        cell:SetSize(CELL, CELL)
        cell:SetPoint("TOPLEFT", holder, "TOPLEFT", (index - 1) * CELL, 0)
        cell:SetColorTexture(colour[1], colour[2], colour[3], 1)
        index = index + 1
    end
end

Marker("TOPLEFT", BAND, -TITLE_HEIGHT, MAGENTA, GREEN, CYAN)

-- Right of the top-left marker: green plays, cyan pauses. Must match MarkerDetector.ReadPlaying.
local stateHolder = CreateFrame("Frame", nil, frame)
stateHolder:SetFrameLevel(frame:GetFrameLevel() + 10)
stateHolder:SetSize(CELL, CELL)
stateHolder:SetPoint("TOPLEFT", frame, "TOPLEFT", BAND + MARKER_WIDTH, -TITLE_HEIGHT)
local stateCell = stateHolder:CreateTexture(nil, "OVERLAY")
stateCell:SetAllPoints(stateHolder)

local tvTuneTexture
local function ShowPlayState()
    local paused = ForeverTVDB and ForeverTVDB.paused
    if paused then
        stateCell:SetColorTexture(CYAN[1], CYAN[2], CYAN[3], 1)
        playButton:SetText("Play")
    else
        stateCell:SetColorTexture(GREEN[1], GREEN[2], GREEN[3], 1)
        playButton:SetText("Pause")
    end
    if tvTuneTexture then
        if paused then
            tvTuneTexture:SetTexCoord(0.5, 1, 0, 0.5)
        else
            tvTuneTexture:SetTexCoord(0, 0.5, 0, 0.5)
        end
    end
end

local function SetPaused(paused)
    ForeverTVDB.paused = paused
    ShowPlayState()
end

-- The second cell right of the top-left marker carries the volume step (ADR 0013): red 55 + 20 per step, no green or
-- blue, so it is never a marker colour. Must match MarkerDetector.ReadVolume. Without a saved volume the cell stays
-- hidden and the app leaves YouTube's own volume alone.
local VOLUME_STEPS = 10
local volumeHolder = CreateFrame("Frame", nil, frame)
volumeHolder:SetFrameLevel(frame:GetFrameLevel() + 10)
volumeHolder:SetSize(CELL, CELL)
volumeHolder:SetPoint("TOPLEFT", frame, "TOPLEFT", BAND + MARKER_WIDTH + CELL, -TITLE_HEIGHT)
local volumeCell = volumeHolder:CreateTexture(nil, "OVERLAY")
volumeCell:SetAllPoints(volumeHolder)
volumeHolder:Hide()

-- The third cell right of the top-left marker carries the protocol number (ADR 0016): blue 55 + 20 per number, no red
-- or green, so it is never a marker colour. Must match MarkerDetector.ReadProtocol and Compatibility.AppProtocol: raise it
-- whenever what the addon draws for the app changes, so an old app or addon warns instead of misreading.
local PROTOCOL = 3
-- The first app version that reads this protocol; the NO SIGNAL screen names it.
local MIN_APP_VERSION = "0.4.0"
local protocolHolder = CreateFrame("Frame", nil, frame)
protocolHolder:SetFrameLevel(frame:GetFrameLevel() + 10)
protocolHolder:SetSize(CELL, CELL)
protocolHolder:SetPoint("TOPLEFT", frame, "TOPLEFT", BAND + MARKER_WIDTH + 2 * CELL, -TITLE_HEIGHT)
local protocolCell = protocolHolder:CreateTexture(nil, "OVERLAY")
protocolCell:SetAllPoints(protocolHolder)
protocolCell:SetColorTexture(0, 0, (55 + 20 * PROTOCOL) / 255, 1)

-- The fourth cell carries the subtitles (CC) switch (ADR 0017): yellow on, olive off, never a marker colour. Must match
-- MarkerDetector.ReadSubtitles. Until the player uses the switch the cell stays hidden and the app's tray setting rules.
local subtitlesHolder = CreateFrame("Frame", nil, frame)
subtitlesHolder:SetFrameLevel(frame:GetFrameLevel() + 10)
subtitlesHolder:SetSize(CELL, CELL)
subtitlesHolder:SetPoint("TOPLEFT", frame, "TOPLEFT", BAND + MARKER_WIDTH + 3 * CELL, -TITLE_HEIGHT)
local subtitlesCell = subtitlesHolder:CreateTexture(nil, "OVERLAY")
subtitlesCell:SetAllPoints(subtitlesHolder)
subtitlesHolder:Hide()
-- The board's switches and the plain settings refresh here when /ftv cc changes the setting.
local subtitlesListeners = {}

local function ShowSubtitles()
    local cc = ForeverTVDB and ForeverTVDB.cc
    if cc == nil then
        subtitlesHolder:Hide()
    else
        if cc then
            subtitlesCell:SetColorTexture(1, 1, 0, 1)
        else
            subtitlesCell:SetColorTexture(0.5, 0.5, 0, 1)
        end
        subtitlesHolder:Show()
    end
    for _, listener in ipairs(subtitlesListeners) do listener() end
end

local function SetSubtitles(on)
    ForeverTVDB.cc = on and true or false
    ShowSubtitles()
end

-- The fifth cell carries the skips (ADR 0018): a running total of 10-second steps, modulo 64, as two octal digits, red
-- and green 80 + 25 per digit, no blue, so it is never a marker colour. Must match MarkerDetector.ReadSkip. The app skips
-- by the change of the total, so quick presses add up; it starts at 0 in every session and is always shown.
local SKIP_STEP, SKIP_TOTALS = 10, 64
local skipTotal = 0
local skipHolder = CreateFrame("Frame", nil, frame)
skipHolder:SetFrameLevel(frame:GetFrameLevel() + 10)
skipHolder:SetSize(CELL, CELL)
skipHolder:SetPoint("TOPLEFT", frame, "TOPLEFT", BAND + MARKER_WIDTH + 4 * CELL, -TITLE_HEIGHT)
local skipCell = skipHolder:CreateTexture(nil, "OVERLAY")
skipCell:SetAllPoints(skipHolder)

local function Skip(seconds)
    local total = skipTotal + math.floor(seconds / SKIP_STEP + 0.5)
    skipTotal = total - SKIP_TOTALS * math.floor(total / SKIP_TOTALS)
    local high = math.floor(skipTotal / 8)
    skipCell:SetColorTexture((80 + 25 * high) / 255, (80 + 25 * (skipTotal - 8 * high)) / 255, 0, 1)
end
Skip(0)

-- The casing listens here to refresh the speaker; announce says the change came from the player, not a reload.
local volumeListeners = {}

local function CurrentVolume()
    return (ForeverTVDB and ForeverTVDB.volume) or VOLUME_STEPS
end

local function ShowVolume(announce)
    local step = ForeverTVDB and ForeverTVDB.volume
    if step then
        volumeCell:SetColorTexture((55 + 20 * step) / 255, 0, 0, 1)
        volumeHolder:Show()
    else
        volumeHolder:Hide()
    end
    for _, listener in ipairs(volumeListeners) do listener(CurrentVolume(), announce) end
end

local function SetVolume(step)
    if step < 0 then step = 0 elseif step > VOLUME_STEPS then step = VOLUME_STEPS end
    ForeverTVDB.volume = step
    ShowVolume(true)
end

local function VolumeTip(self)
    ShowTip(self, "Volume " .. CurrentVolume() .. " / " .. VOLUME_STEPS, {
        { "Left click or wheel up: louder", 1, 1, 1 },
        { "Right click or wheel down: quieter", 1, 1, 1 },
    })
end

local function VolumeClick(_, button)
    if button == "RightButton" then
        SetVolume(CurrentVolume() - 1)
    else
        SetVolume(CurrentVolume() + 1)
    end
end

local function VolumeWheel(_, delta)
    if delta > 0 then
        SetVolume(CurrentVolume() + 1)
    else
        SetVolume(CurrentVolume() - 1)
    end
end

volumeButton:SetScript("OnClick", VolumeClick)
volumeButton:SetScript("OnMouseWheel", VolumeWheel)
volumeButton:SetScript("OnEnter", VolumeTip)
volumeButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
table.insert(volumeListeners, function(step)
    volumeButton:SetText("Vol " .. step)
    if GameTooltip:GetOwner() == volumeButton then VolumeTip(volumeButton) end
end)

playButton:SetScript("OnClick", function()
    SetPaused(not ForeverTVDB.paused)
end)

-- The plain frame's skip buttons, in the footer left of the grip; the casing has its keys on the bottom rail.
local SKIP_BUTTON_WIDTH = 38
local skipButtons = {}
for index, skip in ipairs(SKIPS) do
    local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    button:SetSize(SKIP_BUTTON_WIDTH, FOOTER_HEIGHT - 4)
    button:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -(FOOTER_HEIGHT + 4 + (4 - index) * (SKIP_BUTTON_WIDTH + 2)), 2)
    button:SetText(skip[1])
    button:SetScript("OnClick", function() Skip(skip[2]) end)
    button:SetScript("OnEnter", function(self) ShowTip(self, skip[3]) end)
    button:SetScript("OnLeave", HideTip)
    skipButtons[index] = button
end
footer:SetPoint("RIGHT", frame, "BOTTOMRIGHT", -(FOOTER_HEIGHT + 4 + 4 * (SKIP_BUTTON_WIDTH + 2) + 4), FOOTER_HEIGHT / 2)
footer:SetJustifyH("LEFT")
footer:SetWordWrap(false)

Marker("TOPRIGHT", -BAND, -TITLE_HEIGHT, GREEN, CYAN, MAGENTA)
Marker("BOTTOMLEFT", BAND, FOOTER_HEIGHT, CYAN, MAGENTA, GREEN)
Marker("BOTTOMRIGHT", -BAND, FOOTER_HEIGHT, MAGENTA, CYAN, GREEN)

-- The Gazzik's TV casing is the narrow brass casing of 0.1.0 (ADR 0014): rails of 28, 22 and 22 pixels and a 60-pixel
-- control column. The top and bottom rails lie over the plain frame's title and footer, so the brass meets the marker
-- bands (Tomáš, 2026-12-08: no thick strips inside the TV); the video, the marker bands and the state cells keep their
-- original anchors, sizes and colours.
local RAIL_TOP, RAIL_BOTTOM, RAIL_LEFT, COLUMN_WIDTH = 28, 22, 22, 60
local ART = "Interface\\AddOns\\ForeverTV\\art\\"
-- The settings drawer's atlas rectangles { atlas, left, top, right, bottom } in pixels; tools/TVArt/README.md has the
-- slice contract. The casing's own atlases are addressed directly in CreateTVSkin, as in 0.1.0.
local ATLAS = {
    hatch = { 512, 256 }, bits = { 256, 256 },
    board = { "hatch", 0, 0, 102, 222 }, bay = { "hatch", 104, 0, 206, 222 }, boardBack = { "hatch", 324, 0, 426, 222 },
    wheel = { "bits", 0, 0, 88, 88 },
    rat1 = { "bits", 90, 0, 146, 56 }, rat2 = { "bits", 146, 0, 202, 56 }, rat3 = { "bits", 200, 0, 256, 56 },
    rat4 = { "bits", 90, 58, 146, 114 }, ratIdle = { "bits", 146, 58, 202, 114 },
    ratSleep = { "bits", 200, 58, 256, 114 },
    dipUp = { "bits", 0, 120, 12, 144 }, dipDown = { "bits", 14, 120, 26, 144 },
    pins = { "bits", 28, 120, 64, 148 }, jumper = { "bits", 66, 120, 78, 134 },
    pad = { "bits", 80, 120, 102, 142 }, padDown = { "bits", 104, 120, 126, 142 },
    ring = { "bits", 128, 120, 148, 140 },
    latch = { "bits", 150, 120, 168, 148 }, latchOpen = { "bits", 170, 120, 188, 148 },
}

-- A Gazzik's line serial number (the GazzikKit format, kept here: ADR 0011), made once per account.
local function Serial()
    if not ForeverTVDB.serial then
        local serial = string.format("GZK-TV-%04X-%03X7", math.random(0, 65535), math.random(0, 4095))
        if math.random(1, 8) == 1 then serial = serial .. "-REFURB" end
        ForeverTVDB.serial = serial
    end
    return ForeverTVDB.serial
end

local ApplySkin

local function ToggleTV()
    if frame:IsShown() then frame:Hide() else frame:Show() end
end

-- The minimap button (ADR 0019): a click turns the TV on or off, a right click plays or pauses, dragging moves the
-- button round the minimap's edge. `/ftv minimap` hides it. A plain button without a library, like Forever Gather's.
local minimapButton

local function PlaceMinimapButton()
    if not minimapButton then return end
    if ForeverTVDB.noMinimap then
        minimapButton:Hide()
        return
    end
    local angle = math.rad(ForeverTVDB.minimapAngle or 215)
    local radius = Minimap:GetWidth() / 2 + 5
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
    minimapButton:Show()
end

local function SetMinimapButton(on)
    ForeverTVDB.noMinimap = (not on) or nil
    PlaceMinimapButton()
end

local function CreateMinimapButton()
    if minimapButton or not Minimap then return end
    local button = CreateFrame("Button", "ForeverTVMinimapButton", Minimap)
    minimapButton = button
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    local icon = button:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture(ART .. "icon")
    icon:SetSize(20, 20)
    -- The ring is not in the middle of its texture or of the button.
    icon:SetPoint("CENTER", border, "TOPLEFT", 18, -16)
    if icon.SetMask then
        icon:SetSize(24, 24)
        icon:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    end
    if button.SetHighlightTexture then
        button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    end
    button:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then SetPaused(not ForeverTVDB.paused) else ToggleTV() end
    end)
    local function Follow()
        local centreX, centreY = Minimap:GetCenter()
        local cursorX, cursorY = GetCursorPosition()
        if not centreX or not cursorX then return end
        local scale = Minimap:GetEffectiveScale()
        local x, y = cursorX / scale - centreX, cursorY / scale - centreY
        local atan2 = math.atan2 or math.atan
        ForeverTVDB.minimapAngle = math.deg(atan2(y, x))
        PlaceMinimapButton()
    end
    button:SetScript("OnDragStart", function(self)
        HideTip()
        self:SetScript("OnUpdate", Follow)
    end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    button:SetScript("OnEnter", function(self)
        ShowTip(self, TITLE, {
            { "Click: turn the TV on or off", 1, 1, 1 },
            { "Right click: play or pause", 1, 1, 1 },
            { "Drag: move this button. /ftv minimap hides it.", 0.8, 0.8, 0.8 },
        })
    end)
    button:SetScript("OnLeave", HideTip)
    PlaceMinimapButton()
end

-- Keys (Bindings.xml); none is bound until the player picks one.
BINDING_HEADER_FOREVERTV = TITLE
BINDING_NAME_FOREVERTV_TOGGLE = "Turn the TV on or off"
BINDING_NAME_FOREVERTV_PLAY = "Play or pause"
BINDING_NAME_FOREVERTV_BACK60 = SKIPS[1][3]
BINDING_NAME_FOREVERTV_BACK10 = SKIPS[2][3]
BINDING_NAME_FOREVERTV_FORWARD10 = SKIPS[3][3]
BINDING_NAME_FOREVERTV_FORWARD60 = SKIPS[4][3]
function ForeverTV_Toggle() ToggleTV() end
function ForeverTV_PlayPause() SetPaused(not ForeverTVDB.paused) end
function ForeverTV_Skip(seconds) Skip(seconds) end

local function CreateTVSkin()
    local skin = CreateFrame("Frame", "ForeverTVSkin", frame)
    skin:SetAllPoints(frame)
    skin:EnableMouse(false)
    skin:Hide()
    skin:SetScript("OnHide", function()
        StopMoving()
        StopSizing()
    end)

    -- Painted masters, crop coordinates and the deterministic build live in tools/TVArt. UV rectangles exclude unused
    -- atlas pixels; fixed caps never stretch with the frame.
    local function Art(parent, name, u1, u2, v1, v2)
        local texture = parent:CreateTexture(nil, "ARTWORK")
        texture:SetTexture(ART .. name)
        texture:SetTexCoord(u1, u2, v1, v2)
        return texture
    end

    -- A piece of the drawer's atlases at its own pixel size.
    local function Shape(texture, name)
        local piece = ATLAS[name]
        local size = ATLAS[piece[1]]
        texture:SetTexCoord(piece[2] / size[1], piece[4] / size[1], piece[3] / size[2], piece[5] / size[2])
        texture:SetSize(piece[4] - piece[2], piece[5] - piece[3])
    end

    local function Piece(parent, name)
        local texture = parent:CreateTexture(nil, "ARTWORK")
        texture:SetTexture(ART .. ATLAS[name][1])
        Shape(texture, name)
        return texture
    end

    local function Draggable(panel)
        panel:EnableMouse(true)
        panel:RegisterForDrag("LeftButton")
        panel:SetScript("OnDragStart", frame:GetScript("OnDragStart"))
        panel:SetScript("OnDragStop", StopMoving)
        return panel
    end

    local function Panel()
        return Draggable(CreateFrame("Frame", nil, skin))
    end

    local top = Panel()
    top:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", -RAIL_LEFT, -TITLE_HEIGHT)
    top:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", COLUMN_WIDTH, -TITLE_HEIGHT)
    top:SetHeight(RAIL_TOP)
    local bottom = Panel()
    bottom:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", -RAIL_LEFT, FOOTER_HEIGHT)
    bottom:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", COLUMN_WIDTH, FOOTER_HEIGHT)
    bottom:SetHeight(RAIL_BOTTOM)
    local left = Panel()
    left:SetPoint("TOPRIGHT", frame, "TOPLEFT", 0, -TITLE_HEIGHT)
    left:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", 0, FOOTER_HEIGHT)
    left:SetWidth(RAIL_LEFT)
    local column = Panel()
    column:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, -TITLE_HEIGHT)
    column:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", 0, FOOTER_HEIGHT)
    column:SetWidth(COLUMN_WIDTH)

    local function Horizontal(rail, y, height)
        local first = Art(rail, "rails", 0, 22 / 256, y / 128, (y + height) / 128)
        first:SetPoint("TOPLEFT", rail, "TOPLEFT", 0, 0)
        first:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", 0, 0)
        first:SetWidth(RAIL_LEFT)
        local last = Art(rail, "rails", 196 / 256, 1, y / 128, (y + height) / 128)
        last:SetPoint("TOPRIGHT", rail, "TOPRIGHT", 0, 0)
        last:SetPoint("BOTTOMRIGHT", rail, "BOTTOMRIGHT", 0, 0)
        last:SetWidth(COLUMN_WIDTH)
        local middle = Art(rail, "rails", 22 / 256, 196 / 256, y / 128, (y + height) / 128)
        middle:SetPoint("TOPLEFT", first, "TOPRIGHT", 0, 0)
        middle:SetPoint("BOTTOMRIGHT", last, "BOTTOMLEFT", 0, 0)
    end
    Horizontal(top, 0, RAIL_TOP)
    Horizontal(bottom, 32, RAIL_BOTTOM)

    local side = Art(left, "rails", 0, 22 / 256, 64 / 128, 1)
    side:SetAllPoints(left)

    -- At the minimum frame height (243, column 195), 124 + 64 fixed pixels leave a 7-pixel middle.
    -- Controls and speaker keep their dimensions; only a pixel-identical brass row stretches.
    local controls = Art(column, "controls", 0, 60 / 64, 0, 124 / 256)
    controls:SetPoint("TOPLEFT", column, "TOPLEFT", 0, 0)
    controls:SetPoint("TOPRIGHT", column, "TOPRIGHT", 0, 0)
    controls:SetHeight(124)
    local grille = Art(column, "controls", 0, 60 / 64, 160 / 256, 224 / 256)
    grille:SetPoint("BOTTOMLEFT", column, "BOTTOMLEFT", 0, 0)
    grille:SetPoint("BOTTOMRIGHT", column, "BOTTOMRIGHT", 0, 0)
    grille:SetHeight(64)
    local middle = Art(column, "controls", 0, 60 / 64, 128 / 256, 132 / 256)
    middle:SetPoint("TOPLEFT", controls, "BOTTOMLEFT", 0, 0)
    middle:SetPoint("BOTTOMRIGHT", grille, "TOPRIGHT", 0, 0)

    local function Tooltip(control, text)
        control:SetScript("OnEnter", function(self)
            ShowTip(self, text)
        end)
        control:SetScript("OnLeave", function() GameTooltip:Hide() end)
        control:SetScript("OnHide", function(self)
            if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
        end)
    end

    -- Copper rabbit ears are a separate transparent sprite, wholly above the top rail.
    local antenna = Art(top, "antenna", 0, 1, 0, 1)
    antenna:SetSize(104, 104)
    -- Sunk into the rail: the painted dome ends 3 px above the texture bottom and the rail art starts below its top.
    antenna:SetPoint("BOTTOMLEFT", top, "TOPLEFT", 10, -8)

    -- The model plate carries the name; its tooltip the maker plate text and the serial number.
    local badge = Draggable(CreateFrame("Frame", nil, top))
    badge:SetSize(146, 24)
    badge:SetPoint("CENTER", top, "CENTER", 0, 0)
    Art(badge, "badge", 0, 146 / 256, 0, 24 / 32):SetAllPoints(badge)
    local brand = badge:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    brand:SetPoint("CENTER", badge, "CENTER", 0, 0)
    brand:SetTextColor(0.25, 0.12, 0.025, 1)
    brand:SetShadowColor(1, 0.82, 0.35, 1)
    brand:SetShadowOffset(0, -1)
    brand:SetText(TITLE)
    badge:SetScript("OnEnter", function(self)
        ShowTip(self, TITLE, {
            { MAKER, 0.8, 0.8, 0.8 },
            { "S/N " .. Serial(), 0.8, 0.8, 0.8 },
            { "Price: free. Gazzik is still upset about that.", PHOSPHOR[1], PHOSPHOR[2], PHOSPHOR[3] },
        })
    end)
    badge:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- The screen without a picture, in dim phosphor so that it stays far from the marker green.
    local noSignal = skin:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    noSignal:SetPoint("CENTER", frame, "CENTER", 0, 0)
    noSignal:SetTextColor(PHOSPHOR[1], PHOSPHOR[2], PHOSPHOR[3], 0.55)
    noSignal:SetText("NO SIGNAL\nStart the Gazzik's TV app (ForeverTV)\n" .. MIN_APP_VERSION .. " or newer.")

    -- TUNE, the volume knob and the power switch stand one under another in the column's top 124 pixels, so that
    -- they stay clear of the speaker grille even at the minimum frame height.
    local KNOB_SIZE = 42
    -- Two painted pointer states avoid relying on texture rotation support in Interface 16001.
    local tune = CreateFrame("Button", "ForeverTVTune", column)
    tune:SetPoint("TOPLEFT", column, "TOPLEFT", 9, -4)
    tune:SetSize(KNOB_SIZE, KNOB_SIZE)
    tvTuneTexture = Art(tune, "switches", 0, 0.5, 0, 0.5)
    tvTuneTexture:SetAllPoints(tune)
    tune:SetScript("OnClick", function() SetPaused(not ForeverTVDB.paused) end)
    Tooltip(tune, "Play/Pause")

    local power = CreateFrame("Button", "ForeverTVPower", column)
    power:SetPoint("TOPLEFT", column, "TOPLEFT", 8, -84)
    power:SetSize(44, 44)
    Art(power, "switches", 0, 0.5, 0.5, 1):SetAllPoints(power)
    power:SetScript("OnClick", function() frame:Hide() end)
    Tooltip(power, "Power off (/ftv to turn on)")

    -- The crank is Codex's painting (ADR 0012), on the bottom right corner.
    local crank = CreateFrame("Button", "ForeverTVResize", bottom)
    crank:SetPoint("BOTTOMRIGHT", bottom, "BOTTOMRIGHT", 4, -6)
    crank:SetSize(36, 36)
    Art(crank, "switches", 0.5, 1, 0.5, 1):SetAllPoints(crank)
    crank:SetScript("OnMouseDown", StartSizing)
    crank:SetScript("OnMouseUp", StopSizing)
    Tooltip(crank, "Drag to resize")
    crank:SetScript("OnHide", function(self)
        StopSizing()
        if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
    end)

    -- The skip keys (ADR 0018): four small brass keys in a slot inside the bottom rail, under the middle of the picture.
    -- keys.tga (tools/TVArt/make-keys.ps1) holds the slot and each key up and pressed; the tooltip names the time.
    local KEY_WIDTH, KEY_HEIGHT = 24, 12
    local tray = Draggable(CreateFrame("Frame", "ForeverTVSkipTray", bottom))
    tray:SetSize(106, 16)
    tray:SetPoint("TOP", bottom, "TOP", -(COLUMN_WIDTH - RAIL_LEFT) / 2, -3)
    Art(tray, "keys", 0, 106 / 256, 0, 16 / 128):SetAllPoints(tray)
    for index, skip in ipairs(SKIPS) do
        local key = CreateFrame("Button", "ForeverTVSkip" .. index, tray)
        key:SetSize(KEY_WIDTH, KEY_HEIGHT)
        key:SetPoint("TOPLEFT", tray, "TOPLEFT", 2 + (index - 1) * (KEY_WIDTH + 2), -2)
        local u = (index - 1) * 32
        local face = Art(key, "keys", u / 256, (u + KEY_WIDTH) / 256, 32 / 128, (32 + KEY_HEIGHT) / 128)
        face:SetAllPoints(key)
        -- The same key added on top as a faint glow under the mouse, like the volume knob's.
        local glow = key:CreateTexture(nil, "HIGHLIGHT")
        glow:SetTexture(ART .. "keys")
        glow:SetAllPoints(key)
        glow:SetBlendMode("ADD")
        glow:SetAlpha(0.25)
        local function Press(down)
            local v = down and 56 or 32
            face:SetTexCoord(u / 256, (u + KEY_WIDTH) / 256, v / 128, (v + KEY_HEIGHT) / 128)
            glow:SetTexCoord(u / 256, (u + KEY_WIDTH) / 256, v / 128, (v + KEY_HEIGHT) / 128)
        end
        Press(false)
        key:SetScript("OnMouseDown", function() Press(true) end)
        key:SetScript("OnMouseUp", function() Press(false) end)
        key:SetScript("OnClick", function() Skip(skip[2]) end)
        Tooltip(key, skip[3])
        key:SetScript("OnHide", function(self)
            Press(false)
            if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
        end)
    end

    -- The volume knob under TUNE (ADR 0013): left click or wheel up is louder, right click or wheel down quieter;
    -- its painted pointer shows the step and the app shows it over the video.
    local speaker = CreateFrame("Button", "ForeverTVVolume", column)
    speaker:SetSize(KNOB_SIZE, KNOB_SIZE)
    speaker:SetPoint("TOPLEFT", column, "TOPLEFT", 9, -46)
    -- The knob, and the same knob added on top as a faint glow under the mouse.
    local knob = Art(speaker, "volume", 0, 1, 0, 1)
    knob:SetAllPoints(speaker)
    local knobGlow = speaker:CreateTexture(nil, "HIGHLIGHT")
    knobGlow:SetTexture(ART .. "volume")
    knobGlow:SetAllPoints(speaker)
    knobGlow:SetBlendMode("ADD")
    knobGlow:SetAlpha(0.25)
    -- The atlas holds the 11 pointer positions in a 4 x 3 grid of 64 px cells, each knob 60 px with a 2 px margin.
    local function ShowKnob(step)
        local row = math.floor(step / 4)
        local cell = step - 4 * row
        local u1, u2, v1, v2 = (cell * 64 + 2) / 256, (cell * 64 + 62) / 256, (row * 64 + 2) / 256, (row * 64 + 62) / 256
        knob:SetTexCoord(u1, u2, v1, v2)
        knobGlow:SetTexCoord(u1, u2, v1, v2)
    end
    ShowKnob(CurrentVolume())
    speaker:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    speaker:EnableMouseWheel(true)

    speaker:SetScript("OnEnter", VolumeTip)
    speaker:SetScript("OnLeave", function() GameTooltip:Hide() end)
    speaker:SetScript("OnHide", function(self)
        if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
    end)
    speaker:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            SetVolume(CurrentVolume() - 1)
        else
            SetVolume(CurrentVolume() + 1)
        end
    end)
    speaker:SetScript("OnMouseWheel", function(_, delta)
        if delta > 0 then
            SetVolume(CurrentVolume() + 1)
        else
            SetVolume(CurrentVolume() - 1)
        end
    end)

    -- The app shows the VOL bar in the video (ADR 0013); the casing turns the knob and keeps its tooltip current.
    table.insert(volumeListeners, function(step)
        ShowKnob(step)
        if GameTooltip:GetOwner() == speaker then VolumeTip(speaker) end
    end)
    ShowVolume(false)

    -- The settings drawer (ADR 0014, with the board and the rat of ADR 0012). The latch on the column's outer rim slides
    -- a drawer out of the column to the right; the settings board lies in it. The board's pull ring swings it open on
    -- its right hinges, and under it a rat runs in a wheel whose axle drives the TV's dynamo. Nothing of it is saved,
    -- and it never covers the frame: it lives wholly right of the casing.
    local SLIDE_TIME = 0.3
    local BOARD_WIDTH, BOARD_HEIGHT = 102, 222
    local DRAWER_TOP, DRAWER_TUCK = 8, 3
    local TURN = 6.2831853

    local function Button(parent, name, x, y)
        local piece = ATLAS[name]
        local button = CreateFrame("Button", nil, parent)
        button:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
        button:SetSize(piece[4] - piece[2], piece[5] - piece[3])
        button.texture = Piece(button, name)
        button.texture:SetAllPoints(button)
        return button
    end

    local function Sprite(texture, name)
        Shape(texture, name)
    end

    local function Click()
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then
            pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        end
    end

    -- The drawer moves inside a slot on the casing's right edge that clips it, so that it seems to come out of the
    -- column. The slot is two boards wide: the open board's back lies right of the drawer. Without clipping support
    -- the drawer opens and shuts at once.
    local slot = CreateFrame("Frame", "ForeverTVDrawerSlot", skin)
    -- The column's painting ends 3 pixels before its edge; the slot starts there, so the drawer meets the brass.
    slot:SetPoint("TOPLEFT", frame, "TOPRIGHT", COLUMN_WIDTH - DRAWER_TUCK, DRAWER_TOP - TITLE_HEIGHT)
    slot:SetSize(2 * BOARD_WIDTH + DRAWER_TUCK, BOARD_HEIGHT)
    local slides = slot.SetClipsChildren and true or false
    if slides then slot:SetClipsChildren(true) end
    slot:Hide()
    local drawer = Draggable(CreateFrame("Frame", "ForeverTVDrawer", slot))
    drawer:SetSize(BOARD_WIDTH, BOARD_HEIGHT)
    -- Shut, it rests where it is shown open: the slot is hidden then, and it never lies over the frame.
    drawer:SetPoint("TOPLEFT", slot, "TOPLEFT", DRAWER_TUCK, 0)

    local bay = CreateFrame("Frame", "ForeverTVRatBay", drawer)
    bay:SetAllPoints(drawer)
    Piece(bay, "bay"):SetAllPoints(bay)
    local wheel = bay:CreateTexture(nil, "OVERLAY")
    wheel:SetTexture(ART .. "bits")
    Sprite(wheel, "wheel")
    wheel:SetPoint("TOPLEFT", bay, "TOPLEFT", 6, -41)
    local ratFrame = CreateFrame("Button", "ForeverTVRat", bay)
    ratFrame:SetSize(56, 56)
    ratFrame:SetPoint("TOPLEFT", bay, "TOPLEFT", 22, -66)
    local rat = ratFrame:CreateTexture(nil, "OVERLAY")
    rat:SetTexture(ART .. "bits")
    Sprite(rat, "ratIdle")
    rat:SetAllPoints(ratFrame)
    local ratState = { angle = 0, phase = 0, pose = "ratIdle", sprint = 0 }
    Tooltip(ratFrame, "The rat that powers the TV. Click to motivate him.")
    bay:Hide()

    local board = CreateFrame("Frame", nil, drawer)
    -- Hinged on its right edge: it narrows towards the hinges while it swings.
    board:SetPoint("TOPRIGHT", drawer, "TOPLEFT", BOARD_WIDTH, 0)
    board:SetSize(BOARD_WIDTH, BOARD_HEIGHT)
    -- Above the rat's button too, which sits one level above the bay.
    board:SetFrameLevel(bay:GetFrameLevel() + 3)
    Piece(board, "board"):SetAllPoints(board)
    local boardParts = CreateFrame("Frame", nil, board)
    boardParts:SetAllPoints(board)
    -- The open board's underside, unfolding right of its hinges.
    local boardBack = CreateFrame("Button", nil, drawer)
    boardBack:SetPoint("TOPLEFT", drawer, "TOPLEFT", BOARD_WIDTH, 0)
    boardBack:SetSize(BOARD_WIDTH, BOARD_HEIGHT)
    boardBack:SetFrameLevel(board:GetFrameLevel() + 2)
    Piece(boardBack, "boardBack"):SetAllPoints(boardBack)
    boardBack:Hide()

    local latch = Button(skin, "latch", 0, 0)
    latch:ClearAllPoints()
    latch:SetPoint("TOPLEFT", column, "TOPRIGHT", -9, -116)
    latch:SetFrameLevel(column:GetFrameLevel() + 8)
    Tooltip(latch, "Settings drawer")

    local hatch = { open = false, t = SLIDE_TIME }
    local boardDoor = { open = false, t = SLIDE_TIME }

    local function HatchStep()
        local p = hatch.t / SLIDE_TIME
        local out = p
        if not hatch.open then out = 1 - p end
        out = out * out * (3 - 2 * out)
        drawer:ClearAllPoints()
        drawer:SetPoint("TOPLEFT", slot, "TOPLEFT", DRAWER_TUCK - BOARD_WIDTH * (1 - out), 0)
        if p >= 1 and not hatch.open then
            slot:Hide()
            drawer:ClearAllPoints()
            drawer:SetPoint("TOPLEFT", slot, "TOPLEFT", DRAWER_TUCK, 0)
        end
    end

    -- f runs from 1 (shut) through 0 (edge on at the hinges) to -1 (the back fully open).
    local function BoardStep()
        local p = boardDoor.t / SLIDE_TIME
        local f
        if boardDoor.open then f = 1 - 2 * p else f = 2 * p - 1 end
        board:SetWidth(math.max(1, BOARD_WIDTH * f))
        boardBack:SetWidth(math.max(1, BOARD_WIDTH * -f))
        if f > 0 then board:Show() else board:Hide() end
        if f <= 0 then boardBack:Show() else boardBack:Hide() end
        if p >= 1 then
            if boardDoor.open then boardParts:Hide() else boardParts:Show() end
            if not boardDoor.open then bay:Hide() end
        else
            boardParts:Hide()
        end
    end

    local function OpenBoard(open, instant)
        if open == boardDoor.open then return end
        if open and not hatch.open then return end
        boardDoor.open = open
        if not instant then Click() end
        GameTooltip:Hide()
        bay:Show()
        if instant then boardDoor.t = SLIDE_TIME else boardDoor.t = 0 end
        BoardStep()
    end

    local function OpenHatch(open, instant)
        if open == hatch.open then return end
        hatch.open = open
        if not open then OpenBoard(false, true) end
        if not instant then Click() end
        GameTooltip:Hide()
        if open then
            latch.texture:SetTexture(ART .. "bits")
            Sprite(latch.texture, "latchOpen")
        else
            Sprite(latch.texture, "latch")
        end
        latch.texture:SetAllPoints(latch)
        slot:Show()
        if instant or not slides then hatch.t = SLIDE_TIME else hatch.t = 0 end
        HatchStep()
    end

    latch:SetScript("OnClick", function() OpenHatch(not hatch.open) end)
    boardBack:SetScript("OnClick", function() OpenBoard(false) end)

    -- The rat: he runs while the TV plays, sits and cleans his whiskers while it is paused, and sleeps while you are
    -- away. A click makes him sprint for a few seconds.
    local function RatStep(elapsed)
        local pose, speed
        if UnitIsAFK and UnitIsAFK("player") then
            pose, speed = "ratSleep", 0
        elseif ratState.sprint > 0 then
            ratState.sprint = ratState.sprint - elapsed
            speed = 2.5
        elseif ForeverTVDB.paused then
            pose, speed = "ratIdle", 0
        else
            speed = 1
        end
        if speed > 0 then
            ratState.phase = ratState.phase + elapsed * 8 * speed
            ratState.phase = ratState.phase - 4 * math.floor(ratState.phase / 4)
            pose = "rat" .. (math.floor(ratState.phase) + 1)
            ratState.angle = ratState.angle - elapsed * 3 * speed
            ratState.angle = ratState.angle - TURN * math.floor(ratState.angle / TURN)
            if wheel.SetRotation then wheel:SetRotation(ratState.angle) end
        end
        if pose ~= ratState.pose then
            ratState.pose = pose
            Sprite(rat, pose)
            rat:SetAllPoints(ratFrame)
        end
    end
    ratFrame:SetScript("OnClick", function() ratState.sprint = 3 end)

    local driver = CreateFrame("Frame", nil, slot)
    driver:SetScript("OnUpdate", function(_, elapsed)
        if hatch.t < SLIDE_TIME then
            hatch.t = math.min(SLIDE_TIME, hatch.t + elapsed)
            HatchStep()
        end
        if boardDoor.t < SLIDE_TIME then
            boardDoor.t = math.min(SLIDE_TIME, boardDoor.t + elapsed)
            BoardStep()
        end
        if bay:IsShown() then RatStep(elapsed) end
    end)

    -- The board: four DIP switches, a SIZE jumper with the CC switch beside it and a RESET pad, each with its silkscreen
    -- label.
    local function Label(parent, text, x, y)
        local label = parent:CreateFontString(nil, "OVERLAY")
        label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 6)
        label:SetTextColor(0.92, 0.9, 0.78, 1)
        label:SetPoint("TOP", parent, "TOPLEFT", x, -y)
        label:SetText(text)
        return label
    end

    local switches = {}
    local function ShowSwitches()
        for _, switch in ipairs(switches) do
            local on = switch.get()
            Sprite(switch.texture, on and "dipUp" or "dipDown")
            switch.texture:SetAllPoints(switch)
        end
        if antenna then
            if ForeverTVDB.noAntenna then antenna:Hide() else antenna:Show() end
        end
    end

    local function Switch(text, x, tip, get, set, y)
        y = y or 32
        local switch = Button(boardParts, "dipUp", x - 6, y)
        switch.get = get
        switch:SetScript("OnClick", function()
            Click()
            set(not get())
            ShowSwitches()
        end)
        Tooltip(switch, tip)
        Label(boardParts, text, x, y + 26)
        table.insert(switches, switch)
    end
    table.insert(subtitlesListeners, function() if slot:IsShown() then ShowSwitches() end end)

    Switch("LOCK", 24, "LOCK: up keeps the TV where it is (no moving, no resizing)",
        function() return ForeverTVDB.locked and true or false end,
        function(on) ForeverTVDB.locked = on or nil end)
    Switch("ANT", 42, "ANT: up shows the antenna",
        function() return not ForeverTVDB.noAntenna end,
        function(on) ForeverTVDB.noAntenna = (not on) or nil end)
    Switch("TIPS", 60, "TIPS: up shows these tooltips",
        function() return not ForeverTVDB.noTips end,
        function(on) ForeverTVDB.noTips = (not on) or nil end)
    Switch("CASE", 78, "CASE: down takes the casing off (/ftv tv puts it back)",
        function() return true end,
        function(on)
            if not on then
                ForeverTVDB.skin = nil
                ApplySkin()
            end
        end)

    -- CC beside the SIZE jumper, its label in the row of S, M and L.
    Switch("CC", 86, "CC: up shows YouTube subtitles (/ftv cc)",
        function() return ForeverTVDB.cc and true or false end,
        function(on) SetSubtitles(on) end, 100)

    -- The SIZE jumper: three pin pairs for the picture sizes; the cap sits on the one that matches.
    local pins = Button(boardParts, "pins", 33, 97)
    pins:EnableMouse(false)
    Label(boardParts, "SIZE", 51, 92)
    local jumper = Button(boardParts, "jumper", 0, 0)
    jumper:EnableMouse(false)
    local function ShowJumper()
        local width, height = frame:GetWidth(), frame:GetHeight()
        jumper:Hide()
        for index, size in ipairs(SIZES) do
            if width == size[2] + 2 * BAND and height == size[3] + TITLE_HEIGHT + FOOTER_HEIGHT + 2 * BAND then
                jumper:ClearAllPoints()
                jumper:SetPoint("TOPLEFT", boardParts, "TOPLEFT", 33 + (index - 1) * 12, -104)
                jumper:Show()
            end
        end
    end
    for index, size in ipairs(SIZES) do
        local pair = CreateFrame("Button", nil, boardParts)
        pair:SetPoint("TOPLEFT", boardParts, "TOPLEFT", 33 + (index - 1) * 12, -101)
        pair:SetSize(12, 20)
        pair:SetScript("OnClick", function()
            if Locked() then return end
            Click()
            frame:SetSize(size[2] + 2 * BAND, size[3] + TITLE_HEIGHT + FOOTER_HEIGHT + 2 * BAND)
            SavePlace()
            ShowJumper()
        end)
        Tooltip(pair, "SIZE " .. size[1] .. ": a " .. size[2] .. " x " .. size[3] .. " picture")
        Label(boardParts, size[1], 39 + (index - 1) * 12, 126)
    end

    -- The RESET pad puts the TV back to its default size in the middle of the screen.
    local pad = Button(boardParts, "pad", 40, 170)
    pad:SetScript("OnMouseDown", function() Sprite(pad.texture, "padDown"); pad.texture:SetAllPoints(pad) end)
    pad:SetScript("OnMouseUp", function() Sprite(pad.texture, "pad"); pad.texture:SetAllPoints(pad) end)
    pad:SetScript("OnClick", function()
        if Locked() then return end
        Click()
        ResetPlace()
        ShowJumper()
    end)
    Tooltip(pad, "RESET: default size, back to the middle of the screen")
    Label(boardParts, "RESET", 51, 194)

    local ring = Button(boardParts, "ring", 0, 74)
    ring:SetScript("OnClick", function() OpenBoard(true) end)
    Tooltip(ring, "Pull to open the board")

    slot:SetScript("OnShow", function()
        ShowSwitches()
        ShowJumper()
    end)
    local hideSkin = skin:GetScript("OnHide")
    skin:SetScript("OnHide", function(self)
        OpenHatch(false, true)
        hideSkin(self)
    end)
    -- The saved settings exist only after the addon has loaded, so the antenna follows ANT when the casing shows.
    local showSkin = skin:GetScript("OnShow")
    skin:SetScript("OnShow", function(self)
        if showSkin then showSkin(self) end
        if antenna then
            if ForeverTVDB.noAntenna then antenna:Hide() else antenna:Show() end
        end
    end)

    skin.OpenHatch = OpenHatch
    skin.OpenBoard = OpenBoard
    skin.ShowJumper = ShowJumper

    return skin
end

local tvSkin = CreateTVSkin()

ApplySkin = function()
    StopMoving()
    StopSizing()
    if ForeverTVDB.skin == "tv" then
        title:Hide()
        playButton:Hide()
        volumeButton:Hide()
        gearButton:Hide()
        if settingsPanel then settingsPanel:Hide() end
        closeButton:Hide()
        footer:Hide()
        for _, button in ipairs(skipButtons) do button:Hide() end
        grip:Hide()
        waiting:Hide()
        tvSkin:Show()
    else
        tvSkin:Hide()
        title:Show()
        playButton:Show()
        volumeButton:Show()
        gearButton:Show()
        closeButton:Show()
        footer:Show()
        for _, button in ipairs(skipButtons) do button:Show() end
        grip:Show()
        waiting:Show()
    end
end

-- The plain frame's settings: the board's switches as plain buttons, beside the frame so that it never covers the
-- markers or the video.
do
    local PANEL_WIDTH, ROW = 132, 24
    local panel = CreateFrame("Frame", "ForeverTVSettings", frame)
    settingsPanel = panel
    panel:SetSize(PANEL_WIDTH, 9 * ROW + 12)
    panel:SetFrameLevel(frame:GetFrameLevel() + 20)
    panel:EnableMouse(true)
    panel:Hide()
    local back = panel:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(panel)
    back:SetColorTexture(0.08, 0.08, 0.1, 0.95)
    local heading = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    heading:SetPoint("TOP", panel, "TOP", 0, -8)
    heading:SetText("Settings")

    local buttons = {}
    local function Row(row, column, width, onClick)
        local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        button:SetSize(width, ROW - 4)
        button:SetPoint("TOPLEFT", panel, "TOPLEFT", 6 + column, -(row * ROW + 6))
        button:SetScript("OnClick", function()
            onClick()
            panel.Update()
        end)
        return button
    end
    local function OnOff(on) return on and "on" or "off" end
    buttons.lock = Row(1, 0, PANEL_WIDTH - 12, function() ForeverTVDB.locked = (not ForeverTVDB.locked) or nil end)
    buttons.tips = Row(2, 0, PANEL_WIDTH - 12, function() ForeverTVDB.noTips = (not ForeverTVDB.noTips) or nil end)
    buttons.cc = Row(3, 0, PANEL_WIDTH - 12, function() SetSubtitles(not ForeverTVDB.cc) end)
    buttons.sizes = {}
    for index, size in ipairs(SIZES) do
        local button = Row(4, (index - 1) * 41, 38, function()
            if Locked() then return end
            frame:SetSize(size[2] + 2 * BAND, size[3] + TITLE_HEIGHT + FOOTER_HEIGHT + 2 * BAND)
            SavePlace()
        end)
        button:SetText(size[1])
        buttons.sizes[index] = button
    end
    buttons.minimap = Row(5, 0, PANEL_WIDTH - 12, function() SetMinimapButton(ForeverTVDB.noMinimap) end)
    buttons.reset = Row(6, 0, PANEL_WIDTH - 12, function() if not Locked() then ResetPlace() end end)
    buttons.reset:SetText("Reset")
    buttons.casing = Row(7, 0, PANEL_WIDTH - 12, function()
        ForeverTVDB.skin = "tv"
        ApplySkin()
    end)
    buttons.casing:SetText("TV casing")
    buttons.close = Row(8, 0, PANEL_WIDTH - 12, function() panel:Hide() end)
    buttons.close:SetText("Close")

    panel.Update = function()
        buttons.lock:SetText("Lock: " .. OnOff(ForeverTVDB.locked))
        buttons.tips:SetText("Tooltips: " .. OnOff(not ForeverTVDB.noTips))
        buttons.cc:SetText("Subtitles: " .. OnOff(ForeverTVDB.cc))
        buttons.minimap:SetText("Minimap icon: " .. OnOff(not ForeverTVDB.noMinimap))
    end
    table.insert(subtitlesListeners, function() if panel:IsShown() then panel.Update() end end)
    panel.buttons = buttons

    -- Right of the frame, or left of it when the frame is near the screen's right edge.
    panel:SetScript("OnShow", function()
        panel:ClearAllPoints()
        local right = frame:GetRight()
        local screen = GetPhysicalScreenSize()
        if right and screen and screen > 0 and right + PANEL_WIDTH + 8 > screen then
            panel:SetPoint("TOPRIGHT", frame, "TOPLEFT", -4, 0)
        else
            panel:SetPoint("TOPLEFT", frame, "TOPRIGHT", 4, 0)
        end
        panel.Update()
    end)

    gearButton:SetScript("OnClick", function()
        if panel:IsShown() then panel:Hide() else panel:Show() end
    end)
    gearButton:SetScript("OnEnter", function(self)
        ShowTip(self, "Settings")
    end)
    gearButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function Restore()
    ForeverTVDB = ForeverTVDB or {}
    local db = ForeverTVDB
    ApplyScale()
    local defaultWidth, defaultHeight = DefaultSize()
    local width, height = db.width or defaultWidth, db.height or defaultHeight
    local maxWidth, maxHeight = MaxSize()
    if maxWidth then
        if width > maxWidth then width = maxWidth end
        if height > maxHeight then height = maxHeight end
    end
    -- A frame saved before the minimum grew (0.3.0) is raised to it, so the casing's column fits.
    local minWidth, minHeight = MIN_VIDEO_WIDTH + 2 * BAND, MIN_VIDEO_HEIGHT + TITLE_HEIGHT + FOOTER_HEIGHT + 2 * BAND
    if width < minWidth then width = minWidth end
    if height < minHeight then height = minHeight end
    frame:SetSize(width, height)
    if frame.SetResizeBounds then
        frame:SetResizeBounds(minWidth, minHeight, maxWidth, maxHeight)
    end
    frame:ClearAllPoints()
    if db.left and db.top then
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.left, db.top)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
    Refresh()
    ShowPlayState()
    ShowVolume(false)
    ShowSubtitles()
    ApplySkin()
    CreateMinimapButton()
    if db.shown then frame:Show() end
end

frame:SetScript("OnShow", function() ForeverTVDB.shown = true; Refresh() end)
frame:SetScript("OnHide", function()
    StopMoving()
    StopSizing()
    -- Alt+Z hides UIParent and this frame's OnHide with it; only a real close clears the setting.
    if UIParent:IsShown() then ForeverTVDB.shown = false end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("UI_SCALE_CHANGED")
events:RegisterEvent("DISPLAY_SIZE_CHANGED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        Restore()
    elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
        ApplyScale()
    else
        Refresh()
    end
end)

SLASH_FOREVERTV1 = "/ftv"
SlashCmdList["FOREVERTV"] = function(message)
    local command = string.lower(message or "")
    local _, _, volume = string.find(command, "^vol%s*(.*)$")
    local _, _, skip = string.find(command, "^skip%s+([+-]?%d+)$")
    if skip then
        Skip(tonumber(skip))
    elseif command == "minimap" then
        SetMinimapButton(ForeverTVDB.noMinimap)
        DEFAULT_CHAT_FRAME:AddMessage(TITLE .. ": minimap button " .. (ForeverTVDB.noMinimap and "off" or "on") .. " (/ftv minimap)")
    elseif volume then
        if volume == "+" then
            SetVolume(CurrentVolume() + 1)
        elseif volume == "-" then
            SetVolume(CurrentVolume() - 1)
        elseif tonumber(volume) then
            SetVolume(math.floor(tonumber(volume)))
        end
        DEFAULT_CHAT_FRAME:AddMessage(TITLE .. ": volume " .. CurrentVolume() .. " / " .. VOLUME_STEPS
            .. " (/ftv vol 0-" .. VOLUME_STEPS .. ", + or -)")
    elseif command == "cc" or command == "cc on" or command == "cc off" then
        if command == "cc" then
            SetSubtitles(not ForeverTVDB.cc)
        else
            SetSubtitles(command == "cc on")
        end
        DEFAULT_CHAT_FRAME:AddMessage(TITLE .. ": subtitles " .. (ForeverTVDB.cc and "on" or "off") .. " (/ftv cc)")
    elseif command == "reset" then
        ResetPlace()
        DEFAULT_CHAT_FRAME:AddMessage(TITLE .. ": default size, back in the middle of the screen.")
    elseif command == "pause" then
        SetPaused(true)
    elseif command == "play" then
        SetPaused(false)
    elseif command == "tv" then
        if ForeverTVDB.skin == "tv" then
            ForeverTVDB.skin = nil
        else
            ForeverTVDB.skin = "tv"
        end
        ApplySkin()
    else
        ToggleTV()
    end
end
