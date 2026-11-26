-- Gazzik's TV (the ForeverTV addon; ADR 0011 keeps the folder, ForeverTVDB and /ftv). Draws a frame with four corner markers; the desktop app finds them on the screen and lays its
-- click-through video window over the black area, so clicks on the video land here, also in combat. The only thing
-- the app reads besides the position is the play state cell right of the top-left marker. No game data is read or
-- shown to the app.

local TITLE_HEIGHT = 26
local FOOTER_HEIGHT = 22
local CELL = 6
local BAND = CELL
local MARKER_WIDTH = CELL * 3
local MIN_VIDEO_WIDTH, MIN_VIDEO_HEIGHT = 240, 135
local DEFAULT_VIDEO_WIDTH, DEFAULT_VIDEO_HEIGHT = 640, 360

-- The colours and their order per corner must match MarkerDetector.cs.
local MAGENTA, GREEN, CYAN = { 1, 0, 1 }, { 0, 1, 0 }, { 0, 1, 1 }

local PLAY_BUTTON_WIDTH = 64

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
title:SetPoint("RIGHT", frame, "TOPRIGHT", -(TITLE_HEIGHT + PLAY_BUTTON_WIDTH + 8), -TITLE_HEIGHT / 2)
title:SetJustifyH("LEFT")

local closeButton = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
closeButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
closeButton:SetSize(TITLE_HEIGHT, TITLE_HEIGHT)

-- Play/pause. The app reads the state from a colour cell, so it works in combat too.
local playButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
playButton:SetSize(PLAY_BUTTON_WIDTH, TITLE_HEIGHT - 6)
playButton:SetPoint("RIGHT", closeButton, "LEFT", -4, 0)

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

local function StartSizing()
    if Locked() then return end
    frame.sizing = true
    frame:StartSizing("BOTTOMRIGHT")
end

local function StartMoving()
    if Locked() then return end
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

playButton:SetScript("OnClick", function()
    SetPaused(not ForeverTVDB.paused)
end)
Marker("TOPRIGHT", -BAND, -TITLE_HEIGHT, GREEN, CYAN, MAGENTA)
Marker("BOTTOMLEFT", BAND, FOOTER_HEIGHT, CYAN, MAGENTA, GREEN)
Marker("BOTTOMRIGHT", -BAND, FOOTER_HEIGHT, MAGENTA, CYAN, GREEN)

-- The Gazzik's TV casing (ADR 0011) surrounds the original frame and never enters it: the video, the marker bands and
-- the state cell keep their original anchors, sizes and colours. One UI unit is one pixel of the art (0.4 of the
-- painting in tools/TVArt). Corners are fixed; the straight runs repeat a painted tile and cut the last one short.
local CASING_LEFT, CASING_TOP, CASING_RIGHT, CASING_BOTTOM = 60, 52, 40, 56
local COLUMN_WIDTH = 114
local ART = "Interface\\AddOns\\ForeverTV\\art\\"
-- Atlas rectangles { atlas, left, top, right, bottom } in pixels; tools/TVArt/README.md has the slice contract.
local ATLAS = {
    rails = { 512, 256 }, column = { 128, 256 },
    topLeft = { "rails", 298, 0, 374, 52 }, topTile = { "rails", 374, 0, 446, 52 },
    topRight = { "rails", 446, 0, 512, 52 },
    bottomLeft = { "rails", 0, 0, 152, 56 }, bottomTile = { "rails", 152, 0, 232, 56 },
    bottomRight = { "rails", 232, 0, 298, 56 },
    leftTop = { "rails", 0, 64, 60, 136 }, leftTile = { "rails", 60, 64, 120, 106 },
    leftBottom = { "rails", 120, 64, 180, 108 },
    rightTop = { "rails", 180, 64, 220, 142 }, rightTile = { "rails", 220, 64, 260, 104 },
    rightBottom = { "rails", 260, 64, 300, 86 },
    plate = { "rails", 300, 64, 382, 88 }, antenna = { "rails", 0, 160, 260, 206 },
    columnTop = { "column", 0, 0, 114, 156 }, columnTile = { "column", 0, 248, 114, 252 },
    columnBottom = { "column", 0, 160, 114, 248 },
    -- The service hatch: the settings board, the rat's bay behind it, and the backs of the hatch and the board.
    hatch = { 512, 256 }, bits = { 256, 256 },
    board = { "hatch", 0, 0, 102, 222 }, bay = { "hatch", 104, 0, 206, 222 },
    hatchBackTop = { "hatch", 208, 0, 322, 74 }, hatchBackBottom = { "hatch", 208, 76, 322, 150 },
    hatchBackTile = { "hatch", 208, 156, 322, 160 }, boardBack = { "hatch", 324, 0, 426, 222 },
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

local function CreateTVSkin()
    local skin = CreateFrame("Frame", "ForeverTVSkin", frame)
    skin:SetAllPoints(frame)
    skin:EnableMouse(false)
    skin:Hide()
    skin:SetScript("OnHide", function()
        StopMoving()
        StopSizing()
    end)

    -- A piece of an atlas at its own pixel size; a cut tile shows only its first width or height pixels.
    local function Shape(texture, name, width, height)
        local piece = ATLAS[name]
        local size = ATLAS[piece[1]]
        local u1, u2 = piece[2] / size[1], piece[4] / size[1]
        local v1, v2 = piece[3] / size[2], piece[5] / size[2]
        if width then u2 = u1 + (u2 - u1) * width / (piece[4] - piece[2]) end
        if height then v2 = v1 + (v2 - v1) * height / (piece[5] - piece[3]) end
        texture:SetTexCoord(u1, u2, v1, v2)
        texture:SetSize(width or (piece[4] - piece[2]), height or (piece[5] - piece[3]))
    end

    local function Piece(parent, name)
        local texture = parent:CreateTexture(nil, "ARTWORK")
        texture:SetTexture(ART .. ATLAS[name][1])
        Shape(texture, name)
        return texture
    end

    local function Fixed(parent, name, point)
        local texture = Piece(parent, name)
        texture:SetPoint(point, parent, point, 0, 0)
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
    top:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", -CASING_LEFT, 0)
    top:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", CASING_RIGHT, 0)
    top:SetHeight(CASING_TOP)
    local bottom = Panel()
    bottom:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", -CASING_LEFT, 0)
    bottom:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", CASING_RIGHT, 0)
    bottom:SetHeight(CASING_BOTTOM)
    local left = Panel()
    left:SetPoint("TOPRIGHT", frame, "TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", 0, 0)
    left:SetWidth(CASING_LEFT)
    local right = Panel()
    right:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", 0, 0)
    right:SetWidth(CASING_RIGHT)
    local column = Panel()
    column:SetPoint("TOPLEFT", frame, "TOPRIGHT", CASING_RIGHT, CASING_TOP)
    column:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", CASING_RIGHT, -CASING_BOTTOM)
    column:SetWidth(COLUMN_WIDTH)

    Fixed(top, "topLeft", "TOPLEFT")
    Fixed(top, "topRight", "TOPRIGHT")
    Fixed(bottom, "bottomLeft", "TOPLEFT")
    Fixed(bottom, "bottomRight", "TOPRIGHT")
    Fixed(left, "leftTop", "TOPLEFT")
    Fixed(left, "leftBottom", "BOTTOMLEFT")
    Fixed(right, "rightTop", "TOPLEFT")
    Fixed(right, "rightBottom", "BOTTOMLEFT")
    Fixed(column, "columnTop", "TOPLEFT")
    Fixed(column, "columnBottom", "BOTTOMLEFT")

    -- Straight runs: tiles from 'first' pixels after the panel's start to 'last' pixels before its end.
    -- 'extra' is how much longer the panel is than the frame side it follows.
    local runs = {
        { panel = top, name = "topTile", across = true, first = 76, last = 66, extra = CASING_LEFT + CASING_RIGHT },
        { panel = bottom, name = "bottomTile", across = true, first = 152, last = 66,
          extra = CASING_LEFT + CASING_RIGHT },
        { panel = left, name = "leftTile", first = 72, last = 44, extra = 0 },
        { panel = right, name = "rightTile", first = 78, last = 22, extra = 0 },
        { panel = column, name = "columnTile", first = 156, last = 88, extra = CASING_TOP + CASING_BOTTOM },
    }

    local function Layout()
        local width, height = frame:GetWidth(), frame:GetHeight()
        if not width or not height then return end
        for _, run in ipairs(runs) do
            local piece = ATLAS[run.name]
            local step, length
            if run.across then
                step = piece[4] - piece[2]
                length = width + run.extra - run.first - run.last
            else
                step = piece[5] - piece[3]
                length = height + run.extra - run.first - run.last
            end
            run.tiles = run.tiles or {}
            local count = math.max(0, math.ceil(length / step))
            local index = 1
            while index <= count do
                local offset = run.first + (index - 1) * step
                local size = math.min(step, length - (index - 1) * step)
                local tile = run.tiles[index]
                if not tile then
                    tile = Piece(run.panel, run.name)
                    if run.across then
                        tile:SetPoint("TOPLEFT", run.panel, "TOPLEFT", offset, 0)
                    else
                        tile:SetPoint("TOPLEFT", run.panel, "TOPLEFT", 0, -offset)
                    end
                    run.tiles[index] = tile
                end
                if run.across then Shape(tile, run.name, size, nil) else Shape(tile, run.name, nil, size) end
                tile:Show()
                index = index + 1
            end
            while run.tiles[index] do
                run.tiles[index]:Hide()
                index = index + 1
            end
        end
    end

    local function Tooltip(control, text)
        control:SetScript("OnEnter", function(self)
            if ForeverTVDB.noTips then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(text)
            GameTooltip:Show()
        end)
        control:SetScript("OnLeave", function() GameTooltip:Hide() end)
        control:SetScript("OnHide", function(self)
            if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
        end)
    end

    -- The model plate carries the name; its tooltip the maker plate text and the serial number.
    local badge = Draggable(CreateFrame("Frame", nil, top))
    -- Shown a little larger than painted so that the name fits between the plate's rivets.
    badge:SetSize(100, 29)
    badge:SetPoint("CENTER", frame, "TOP", 0, 30)
    Piece(badge, "plate"):SetAllPoints(badge)
    local brand = badge:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    brand:SetPoint("CENTER", badge, "CENTER", 0, 0)
    brand:SetTextColor(0.25, 0.12, 0.025, 1)
    brand:SetShadowColor(1, 0.82, 0.35, 1)
    brand:SetShadowOffset(0, -1)
    brand:SetText(TITLE)
    badge:SetScript("OnEnter", function(self)
        if ForeverTVDB.noTips then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(TITLE)
        GameTooltip:AddLine(MAKER, 0.8, 0.8, 0.8)
        GameTooltip:AddLine("S/N " .. Serial(), 0.8, 0.8, 0.8)
        GameTooltip:AddLine("Price: free. Gazzik is still upset about that.", PHOSPHOR[1], PHOSPHOR[2], PHOSPHOR[3])
        GameTooltip:Show()
    end)
    badge:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local antenna = Piece(top, "antenna")
    antenna:SetPoint("BOTTOMLEFT", frame, "TOP", -93, 46)

    -- The title and footer strips become dark screen glass; the marker bands between them stay as they are.
    local glassTop = skin:CreateTexture(nil, "ARTWORK")
    glassTop:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    glassTop:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    glassTop:SetHeight(TITLE_HEIGHT)
    glassTop:SetColorTexture(0.02, 0.03, 0.025, 1)
    local glassBottom = skin:CreateTexture(nil, "ARTWORK")
    glassBottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    glassBottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    glassBottom:SetHeight(FOOTER_HEIGHT)
    glassBottom:SetColorTexture(0.02, 0.03, 0.025, 1)

    -- The screen without a picture, in dim phosphor so that it stays far from the marker green.
    local noSignal = skin:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    noSignal:SetPoint("CENTER", frame, "CENTER", 0, 0)
    noSignal:SetTextColor(PHOSPHOR[1], PHOSPHOR[2], PHOSPHOR[3], 0.55)
    noSignal:SetText("NO SIGNAL\nStart the Gazzik's TV app (ForeverTV).")

    -- The painted knob in two pointer states avoids relying on texture rotation support in Interface 16001.
    local tune = CreateFrame("Button", "ForeverTVTune", column)
    tune:SetPoint("TOPLEFT", column, "TOPLEFT", 25, -47)
    tune:SetSize(64, 64)
    tvTuneTexture = tune:CreateTexture(nil, "OVERLAY")
    tvTuneTexture:SetTexture(ART .. "switches")
    tvTuneTexture:SetTexCoord(0, 0.5, 0, 0.5)
    tvTuneTexture:SetAllPoints(tune)
    tune:SetScript("OnClick", function() SetPaused(not ForeverTVDB.paused) end)
    Tooltip(tune, "Play/Pause")

    -- The lever painted under the knob.
    local power = CreateFrame("Button", "ForeverTVPower", column)
    power:SetPoint("TOPLEFT", column, "TOPLEFT", 34, -112)
    power:SetSize(48, 42)
    power:SetScript("OnClick", function() frame:Hide() end)
    Tooltip(power, "Power off (/ftv to turn on)")

    local crank = CreateFrame("Button", "ForeverTVResize", column)
    crank:SetPoint("BOTTOMRIGHT", column, "BOTTOMRIGHT", 6, -6)
    crank:SetSize(48, 48)
    local crankTexture = crank:CreateTexture(nil, "OVERLAY")
    crankTexture:SetTexture(ART .. "switches")
    crankTexture:SetTexCoord(0.5, 1, 0.5, 1)
    crankTexture:SetAllPoints(crank)
    crank:SetScript("OnMouseDown", StartSizing)
    crank:SetScript("OnMouseUp", StopSizing)
    Tooltip(crank, "Drag to resize")
    crank:SetScript("OnHide", function(self)
        StopSizing()
        if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
    end)

    -- The service hatch (ADR 0012). The latch on the column's left rim swings the whole control column open on its
    -- right hinges: the front narrows towards them, then its back unfolds to the right. Behind it is the settings
    -- board; its pull ring swings the board open on its left hinges, and behind that a rat runs in a wheel whose axle
    -- drives the TV's dynamo. Neither door is saved, and the video, the markers and the state cell are never covered.
    local HATCH_TIME = 0.3
    local BOARD_LEFT, BOARD_TOP, BOARD_WIDTH, BOARD_HEIGHT = 6, 10, 102, 222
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

    -- The column's inside: dark, with the board (or the rat's bay) at the top.
    local interior = Panel()
    interior:SetAllPoints(column)
    interior:Hide()
    local dark = interior:CreateTexture(nil, "BACKGROUND")
    dark:SetAllPoints(interior)
    dark:SetColorTexture(0.07, 0.045, 0.03, 1)

    local bay = CreateFrame("Frame", "ForeverTVRatBay", interior)
    bay:SetPoint("TOPLEFT", interior, "TOPLEFT", BOARD_LEFT, -BOARD_TOP)
    bay:SetSize(BOARD_WIDTH, BOARD_HEIGHT)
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

    local board = CreateFrame("Frame", nil, interior)
    -- Hinged on its right edge: it narrows towards the hinges while it swings.
    board:SetPoint("TOPRIGHT", interior, "TOPLEFT", BOARD_LEFT + BOARD_WIDTH, -BOARD_TOP)
    board:SetSize(BOARD_WIDTH, BOARD_HEIGHT)
    -- Above the rat's button too, which sits one level above the bay.
    board:SetFrameLevel(bay:GetFrameLevel() + 3)
    Piece(board, "board"):SetAllPoints(board)
    local boardParts = CreateFrame("Frame", nil, board)
    boardParts:SetAllPoints(board)

    -- The front of the column while it swings, squeezed to its width, and the back that unfolds to its right.
    local flap = CreateFrame("Frame", nil, skin)
    flap:SetPoint("TOPRIGHT", column, "TOPRIGHT", 0, 0)
    flap:SetPoint("BOTTOMRIGHT", column, "BOTTOMRIGHT", 0, 0)
    flap:SetWidth(COLUMN_WIDTH)
    flap:SetFrameLevel(column:GetFrameLevel() + 5)
    local flapTop = Piece(flap, "columnTop")
    flapTop:ClearAllPoints()
    flapTop:SetPoint("TOPLEFT", flap, "TOPLEFT", 0, 0)
    flapTop:SetPoint("TOPRIGHT", flap, "TOPRIGHT", 0, 0)
    local flapBottom = Piece(flap, "columnBottom")
    flapBottom:ClearAllPoints()
    flapBottom:SetPoint("BOTTOMLEFT", flap, "BOTTOMLEFT", 0, 0)
    flapBottom:SetPoint("BOTTOMRIGHT", flap, "BOTTOMRIGHT", 0, 0)
    local flapMiddle = Piece(flap, "columnTile")
    flapMiddle:ClearAllPoints()
    flapMiddle:SetPoint("TOPLEFT", flapTop, "BOTTOMLEFT", 0, 0)
    flapMiddle:SetPoint("BOTTOMRIGHT", flapBottom, "TOPRIGHT", 0, 0)
    flap:Hide()
    -- The open doors show their full backs to the right, outside the frame: the column's inside, and the board's
    -- underside lying on it.
    local hatchBack = CreateFrame("Button", nil, skin)
    hatchBack:SetPoint("TOPLEFT", column, "TOPRIGHT", 0, 0)
    hatchBack:SetPoint("BOTTOMLEFT", column, "BOTTOMRIGHT", 0, 0)
    hatchBack:SetWidth(COLUMN_WIDTH)
    hatchBack:SetFrameLevel(column:GetFrameLevel() + 5)
    local backTop = Piece(hatchBack, "hatchBackTop")
    backTop:ClearAllPoints()
    backTop:SetPoint("TOPLEFT", hatchBack, "TOPLEFT", 0, 0)
    backTop:SetPoint("TOPRIGHT", hatchBack, "TOPRIGHT", 0, 0)
    local backBottom = Piece(hatchBack, "hatchBackBottom")
    backBottom:ClearAllPoints()
    backBottom:SetPoint("BOTTOMLEFT", hatchBack, "BOTTOMLEFT", 0, 0)
    backBottom:SetPoint("BOTTOMRIGHT", hatchBack, "BOTTOMRIGHT", 0, 0)
    local backMiddle = Piece(hatchBack, "hatchBackTile")
    backMiddle:ClearAllPoints()
    backMiddle:SetPoint("TOPLEFT", backTop, "BOTTOMLEFT", 0, 0)
    backMiddle:SetPoint("BOTTOMRIGHT", backBottom, "TOPRIGHT", 0, 0)
    hatchBack:Hide()
    local boardBack = CreateFrame("Button", nil, skin)
    boardBack:SetPoint("TOPLEFT", column, "TOPLEFT", BOARD_LEFT + BOARD_WIDTH, -BOARD_TOP)
    boardBack:SetSize(BOARD_WIDTH, BOARD_HEIGHT)
    boardBack:SetFrameLevel(column:GetFrameLevel() + 7)
    Piece(boardBack, "boardBack"):SetAllPoints(boardBack)
    boardBack:Hide()

    local latch = Button(skin, "latch", 0, 0)
    latch:ClearAllPoints()
    latch:SetPoint("TOPLEFT", column, "TOPLEFT", -8, -160)
    latch:SetFrameLevel(column:GetFrameLevel() + 8)
    Tooltip(latch, "Service hatch (settings)")

    local hatch = { open = false, t = HATCH_TIME }
    local boardDoor = { open = false, t = HATCH_TIME }

    -- f runs from 1 (shut) through 0 (edge on at the hinges) to -1 (the back fully open).
    local function Fold(door, front, back, frontWidth, backWidth)
        local p = door.t / HATCH_TIME
        local f
        if door.open then f = 1 - 2 * p else f = 2 * p - 1 end
        front:SetWidth(math.max(1, frontWidth * f))
        back:SetWidth(math.max(1, backWidth * -f))
        return f, p >= 1
    end

    local function HatchStep()
        local f, done = Fold(hatch, flap, hatchBack, COLUMN_WIDTH, COLUMN_WIDTH)
        if f > 0 then flap:Show() else flap:Hide() end
        if f <= 0 then hatchBack:Show() else hatchBack:Hide() end
        if done and not hatch.open then
            flap:Hide()
            hatchBack:Hide()
            interior:Hide()
            column:Show()
        end
    end

    local function BoardStep()
        local f, done = Fold(boardDoor, board, boardBack, BOARD_WIDTH, BOARD_WIDTH)
        if f > 0 then board:Show() else board:Hide() end
        if f <= 0 then boardBack:Show() else boardBack:Hide() end
        if done then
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
        if instant then boardDoor.t = HATCH_TIME else boardDoor.t = 0 end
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
        column:Hide()
        interior:Show()
        if instant then hatch.t = HATCH_TIME else hatch.t = 0 end
        HatchStep()
    end

    latch:SetScript("OnClick", function() OpenHatch(not hatch.open) end)
    hatchBack:SetScript("OnClick", function() OpenHatch(false) end)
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

    local driver = CreateFrame("Frame", nil, interior)
    driver:SetScript("OnUpdate", function(_, elapsed)
        if hatch.t < HATCH_TIME then
            hatch.t = math.min(HATCH_TIME, hatch.t + elapsed)
            HatchStep()
        end
        if boardDoor.t < HATCH_TIME then
            boardDoor.t = math.min(HATCH_TIME, boardDoor.t + elapsed)
            BoardStep()
        end
        if bay:IsShown() then RatStep(elapsed) end
    end)

    -- The board: four DIP switches, a SIZE jumper and a RESET pad, each with its silkscreen label.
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

    local function Switch(text, x, tip, get, set)
        local switch = Button(boardParts, "dipUp", x - 6, 32)
        switch.get = get
        switch:SetScript("OnClick", function()
            Click()
            set(not get())
            ShowSwitches()
        end)
        Tooltip(switch, tip)
        Label(boardParts, text, x, 58)
        table.insert(switches, switch)
    end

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

    -- The SIZE jumper: three pin pairs for the picture sizes; the cap sits on the one that matches.
    local SIZES = { { "S", 480, 270 }, { "M", 640, 360 }, { "L", 960, 540 } }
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

    -- The RESET pad puts the TV back in the middle of the screen.
    local pad = Button(boardParts, "pad", 40, 170)
    pad:SetScript("OnMouseDown", function() Sprite(pad.texture, "padDown"); pad.texture:SetAllPoints(pad) end)
    pad:SetScript("OnMouseUp", function() Sprite(pad.texture, "pad"); pad.texture:SetAllPoints(pad) end)
    pad:SetScript("OnClick", function()
        if Locked() then return end
        Click()
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        SavePlace()
    end)
    Tooltip(pad, "RESET: back to the middle of the screen")
    Label(boardParts, "RESET", 51, 194)

    local ring = Button(boardParts, "ring", 0, 74)
    ring:SetScript("OnClick", function() OpenBoard(true) end)
    Tooltip(ring, "Pull to open the board")

    interior:SetScript("OnShow", function()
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

    frame:SetScript("OnSizeChanged", Layout)
    Layout()
    return skin
end

local tvSkin = CreateTVSkin()

ApplySkin = function()
    StopMoving()
    StopSizing()
    if ForeverTVDB.skin == "tv" then
        title:Hide()
        playButton:Hide()
        closeButton:Hide()
        footer:Hide()
        grip:Hide()
        waiting:Hide()
        tvSkin:Show()
    else
        tvSkin:Hide()
        title:Show()
        playButton:Show()
        closeButton:Show()
        footer:Show()
        grip:Show()
        waiting:Show()
    end
end

local function Restore()
    ForeverTVDB = ForeverTVDB or {}
    local db = ForeverTVDB
    ApplyScale()
    frame:SetSize(db.width or (DEFAULT_VIDEO_WIDTH + 2 * BAND),
        db.height or (DEFAULT_VIDEO_HEIGHT + TITLE_HEIGHT + FOOTER_HEIGHT + 2 * BAND))
    if frame.SetResizeBounds then
        frame:SetResizeBounds(MIN_VIDEO_WIDTH + 2 * BAND, MIN_VIDEO_HEIGHT + TITLE_HEIGHT + FOOTER_HEIGHT + 2 * BAND)
    end
    frame:ClearAllPoints()
    if db.left and db.top then
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.left, db.top)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
    Refresh()
    ShowPlayState()
    ApplySkin()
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
    if command == "pause" then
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
    elseif frame:IsShown() then
        frame:Hide()
    else
        frame:Show()
    end
end
