local SCAN_BUTTON_TEXT_PADDING = 40
local SCAN_BUTTON_TEXT_INSET = SCAN_BUTTON_TEXT_PADDING / 2
local SCAN_BUTTON_HEIGHT = 22
local SCAN_BUTTON_OFFSET_X = 166
local SCAN_BUTTON_OFFSET_Y = 5
local SCAN_BUTTON_FRAME_LEVEL_ABOVE_PARENT = 50
local SCAN_COOLDOWN_CHECK_INTERVAL = 0.5
local SPINNER_SIZE = 20
local SPINNER_GAP = 4
local SPINNER_TURN_SECONDS = 1
local STREAM_CIRCLE = "Interface\\Common\\StreamCircle"
local STREAM_SPARK = "Interface\\Common\\StreamSpark"

local scanButton
local statusHost
local statusLabel
local circleAnimation
local sparkAnimation
local UpdateScanButton

local function StopPollingScanCooldown()
  scanButton:SetScript("OnUpdate", nil)
end

local function PollScanCooldown()
  local elapsedSinceCheck = 0
  scanButton:SetScript("OnUpdate", function(_, elapsed)
    elapsedSinceCheck = elapsedSinceCheck + elapsed
    if elapsedSinceCheck < SCAN_COOLDOWN_CHECK_INTERVAL then
      return
    end
    elapsedSinceCheck = 0
    if AuctionPrices.Scan.CanStart() then
      StopPollingScanCooldown()
      UpdateScanButton()
    end
  end)
end

UpdateScanButton = function()
  local scanCanStart = AuctionPrices.Scan.CanStart()
  scanButton:SetEnabled(scanCanStart)
  if scanButton:IsShown() and not scanCanStart and not AuctionPrices.Scan.IsInProgress() then
    PollScanCooldown()
    return
  end
  StopPollingScanCooldown()
end

local function ApplyOperationStatus()
  local statusText = AuctionPrices.OperationStatusText()
  local auctionHouseOpen = AuctionHouseFrame:IsShown()
  scanButton:SetShown(auctionHouseOpen and not statusText)
  statusHost:SetShown(auctionHouseOpen and statusText ~= nil)
  if statusText then
    statusLabel:SetText(statusText)
    circleAnimation:Play()
    sparkAnimation:Play()
  else
    circleAnimation:Stop()
    sparkAnimation:Stop()
  end
  if not scanButton:IsShown() and GameTooltip:IsOwned(scanButton) then
    GameTooltip:Hide()
  end
  UpdateScanButton()
end

local function AnchorScanButton()
  local frameLevel = AuctionHouseFrame:GetFrameLevel() + SCAN_BUTTON_FRAME_LEVEL_ABOVE_PARENT
  scanButton:SetFrameLevel(frameLevel)
  scanButton:ClearAllPoints()
  scanButton:SetPoint("BOTTOMLEFT", AuctionHouseFrame, "BOTTOMLEFT", SCAN_BUTTON_OFFSET_X, SCAN_BUTTON_OFFSET_Y)
  statusHost:SetFrameLevel(frameLevel)
  statusHost:ClearAllPoints()
  statusHost:SetPoint("LEFT", scanButton, "LEFT")
  ApplyOperationStatus()
end

local function ShowScanButtonTooltip(owner)
  if AuctionPrices.Scan.CanStart() then
    AuctionPrices.ShowTextTooltip(owner, AuctionPrices.Text("SCAN_AND_SAVE_PRICES"))
    return
  end
  AuctionPrices.ShowTextTooltip(owner, AuctionPrices.Scan.CooldownMessage(), NORMAL_FONT_COLOR:GetRGB())
end

local function CreateSpinnerTurn(spinner, texturePath, layer)
  local texture = spinner:CreateTexture(nil, layer)
  texture:SetTexture(texturePath)
  texture:SetAllPoints()
  local animation = texture:CreateAnimationGroup()
  local turn = animation:CreateAnimation("Rotation")
  turn:SetDegrees(-360)
  turn:SetDuration(SPINNER_TURN_SECONDS)
  animation:SetLooping("REPEAT")
  return animation
end

local function FitScanButton()
  scanButton:SetWidth(scanButton:GetFontString():GetStringWidth() + SCAN_BUTTON_TEXT_PADDING)
end

local function CreateScanButton()
  scanButton = CreateFrame("Button", "AuctionPricesScanButton", UIParent, "UIPanelButtonTemplate")
  scanButton:SetFrameStrata("HIGH")
  scanButton:SetMotionScriptsWhileDisabled(true)
  scanButton:SetText(AuctionPrices.Text("SCAN"))
  scanButton:SetHeight(SCAN_BUTTON_HEIGHT)
  FitScanButton()
  scanButton:SetScript("OnClick", AuctionPrices.Scan.Start)
  scanButton:SetScript("OnEnter", ShowScanButtonTooltip)
  scanButton:SetScript("OnLeave", GameTooltip_Hide)

  statusHost = CreateFrame("Frame", nil, UIParent)
  statusHost:SetFrameStrata("HIGH")
  statusHost:SetSize(1, SCAN_BUTTON_HEIGHT)
  statusLabel = statusHost:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  statusLabel:SetPoint("LEFT", SCAN_BUTTON_TEXT_INSET, 0)
  statusLabel:SetJustifyH("LEFT")

  local spinner = CreateFrame("Frame", nil, statusHost)
  spinner:SetSize(SPINNER_SIZE, SPINNER_SIZE)
  spinner:SetPoint("LEFT", statusLabel, "RIGHT", SPINNER_GAP, 0)
  circleAnimation = CreateSpinnerTurn(spinner, STREAM_CIRCLE, "ARTWORK")
  sparkAnimation = CreateSpinnerTurn(spinner, STREAM_SPARK, "OVERLAY")

  AuctionHouseFrame:HookScript("OnShow", AnchorScanButton)
  AuctionHouseFrame:HookScript("OnHide", AnchorScanButton)
  AuctionPrices.OperationStatusChanged.Register(ApplyOperationStatus)
  AnchorScanButton()
end

AuctionPrices.AuctionHouseUILoaded.Register(CreateScanButton)
