AuctionPrices.Bags = {}

local COPPER_ICON = "Interface\\MoneyFrame\\UI-CopperIcon"
local SILVER_ICON = "Interface\\MoneyFrame\\UI-SilverIcon"
local GOLD_ICON = "Interface\\MoneyFrame\\UI-GoldIcon"
local AUCTION_WORTH_ICON_INSET = 4
local AUCTION_WORTH_ICON_SCALE = 0.4
local MIN_AUCTION_WORTH_ICON_SIZE = 12
local MAX_AUCTION_WORTH_ICON_SIZE = 18
local AUCTION_WORTH_OVERLAY_LEVEL = 5
local COIN_OUTLINE_OFFSETS = {
  { -1, 1 }, { 0, 1 }, { 1, 1 },
  { -1, 0 }, { 1, 0 },
  { -1, -1 }, { 0, -1 }, { 1, -1 },
}
local JUNK_ICON_SHADE = 0.5

local Sale = AuctionPrices.SellWorth.Sale

local refreshQueued = false

local function AuctionAdvantageIcon(itemLink, stackCount)
  local vendorPrice = select(11, C_Item.GetItemInfo(itemLink)) or 0
  local auctionPrice = AuctionPrices.GetStoredUnitPrice(itemLink) or 0
  local advantage = (auctionPrice - vendorPrice) * stackCount
  if advantage < COPPER_PER_SILVER then
    return COPPER_ICON
  end
  if advantage < COPPER_PER_GOLD then
    return SILVER_ICON
  end
  return GOLD_ICON
end

local function AuctionWorthIconSize(button)
  local iconSize = math.floor(button:GetWidth() * AUCTION_WORTH_ICON_SCALE)
  return math.min(math.max(iconSize, MIN_AUCTION_WORTH_ICON_SIZE), MAX_AUCTION_WORTH_ICON_SIZE)
end

local function CreateAuctionWorthOverlay(button)
  local overlay = CreateFrame("Frame", nil, button)
  overlay:SetPoint("TOPLEFT", button, "TOPLEFT", AUCTION_WORTH_ICON_INSET, -AUCTION_WORTH_ICON_INSET)
  overlay:EnableMouse(false)
  overlay.outlines = {}
  for index, offset in ipairs(COIN_OUTLINE_OFFSETS) do
    local outline = overlay:CreateTexture(nil, "OVERLAY", nil, 0)
    outline:SetPoint("TOPLEFT", offset[1], offset[2])
    outline:SetPoint("BOTTOMRIGHT", offset[1], offset[2])
    outline:SetVertexColor(0, 0, 0, 1)
    overlay.outlines[index] = outline
  end
  local icon = overlay:CreateTexture(nil, "OVERLAY", nil, 1)
  icon:SetAllPoints()
  overlay.coinIcon = icon
  button.auctionPricesWorthOverlay = overlay
  return overlay
end

local function ShowAuctionWorthOverlay(button, coinIcon)
  local overlay = button.auctionPricesWorthOverlay
  if not overlay then
    if InCombatLockdown() then
      return
    end
    overlay = CreateAuctionWorthOverlay(button)
  end
  local iconSize = AuctionWorthIconSize(button)
  overlay:SetFrameLevel(button:GetFrameLevel() + AUCTION_WORTH_OVERLAY_LEVEL)
  overlay:SetSize(iconSize, iconSize)
  overlay.coinIcon:SetTexture(coinIcon)
  for _, outline in ipairs(overlay.outlines) do
    outline:SetTexture(coinIcon)
  end
  overlay:Show()
end

local function HideAuctionWorthOverlay(button)
  if button.auctionPricesWorthOverlay then
    button.auctionPricesWorthOverlay:Hide()
  end
end

local function SetJunkShade(button, shaded)
  local shade = shaded and JUNK_ICON_SHADE or 1
  button.icon:SetVertexColor(shade, shade, shade, 1)
end

local function ClearButtonMark(button)
  HideAuctionWorthOverlay(button)
  SetJunkShade(button, false)
end

local function MarkButton(button, containerItemInfo)
  local itemLink = containerItemInfo.hyperlink
  local bestSale = AuctionPrices.SellWorth.BestSale(containerItemInfo)
  if bestSale == Sale.Unknown then
    ClearButtonMark(button)
    AuctionPrices.SellWorth.RequestItemData(itemLink)
    return
  end
  local mark = AuctionPrices.GetSellWorthSettings().mark
  local showAuctionIcon = bestSale == Sale.Auction
    and mark ~= AuctionPrices.SellWorthMarks.Vendor
    and not AuctionPrices.IsDoNotSell(itemLink)
  local shadeAsJunk = bestSale == Sale.Vendor and mark ~= AuctionPrices.SellWorthMarks.Auction
  if showAuctionIcon then
    ShowAuctionWorthOverlay(button, AuctionAdvantageIcon(itemLink, containerItemInfo.stackCount))
  else
    HideAuctionWorthOverlay(button)
  end
  SetJunkShade(button, shadeAsJunk)
end

local function CarriedContainerItem(button)
  local bagID = button.bagID or button:GetAttribute("bagid")
  local slotID = button:GetID()
  if not bagID or slotID <= 0 or not AuctionPrices.IsCarriedBag(bagID) then
    return
  end
  return C_Container.GetContainerItemInfo(bagID, slotID)
end

local function DoNotSellTogglingEnabled()
  return AuctionPrices.GetSellWorthSettings().enabled or AuctionPrices.GetSmartSellSettings().enabled
end

function AuctionPrices.Bags.CanToggleDoNotSell(bagID, containerItemInfo)
  return DoNotSellTogglingEnabled()
    and AuctionPrices.IsCarriedBag(bagID)
    and not AuctionPrices.IsBagItemBound(containerItemInfo)
end

local function RefreshOwnedTooltip(button)
  if not GameTooltip:IsOwned(button) then
    return
  end
  local onEnter = button:GetScript("OnEnter")
  if onEnter then
    onEnter(button)
  end
end

local function ToggleDoNotSell(button)
  local containerItemInfo = CarriedContainerItem(button)
  local bagID = button.bagID or button:GetAttribute("bagid")
  if not containerItemInfo or not AuctionPrices.Bags.CanToggleDoNotSell(bagID, containerItemInfo) then
    return
  end
  local itemLink = containerItemInfo.hyperlink
  if AuctionPrices.IsDoNotSell(itemLink) then
    AuctionPrices.RemoveDoNotSell(itemLink)
  else
    AuctionPrices.AddDoNotSell(itemLink)
  end
  RefreshOwnedTooltip(button)
end

local function OnItemButtonModifiedClick(button, mouseButton)
  if mouseButton == "LeftButton" and IsAltKeyDown() and not IsShiftKeyDown() and not IsControlKeyDown() then
    ToggleDoNotSell(button)
  end
end

local function UpdateButton(button)
  local containerItemInfo = CarriedContainerItem(button)
  if not containerItemInfo or not AuctionPrices.GetSellWorthSettings().enabled then
    ClearButtonMark(button)
    return
  end
  MarkButton(button, containerItemInfo)
end

local function UpdateBagFrame(frame)
  if not frame:IsShown() then
    return
  end
  for _, button in ipairs(frame.Items) do
    if button:IsShown() then
      UpdateButton(button)
    else
      ClearButtonMark(button)
    end
  end
end

function AuctionPrices.RefreshBagIcons()
  for _, frame in ContainerFrameUtil_EnumerateContainerFrames() do
    UpdateBagFrame(frame)
  end
end

local function QueueRefresh()
  if refreshQueued then
    return
  end
  refreshQueued = true
  C_Timer.After(0, function()
    refreshQueued = false
    AuctionPrices.RefreshBagIcons()
  end)
end

local function HookBagFrameOnShow(frame)
  if frame.auctionPricesShowHooked then
    return
  end
  frame.auctionPricesShowHooked = true
  frame:HookScript("OnShow", QueueRefresh)
end

local function HookContainerFrames()
  hooksecurefunc(ContainerFrameMixin, "UpdateItems", UpdateBagFrame)
  hooksecurefunc(ContainerFrameMixin, "UpdateItemLayout", UpdateBagFrame)
  hooksecurefunc(ContainerFrameItemButtonMixin, "UpdateCooldown", UpdateButton)
  hooksecurefunc(ContainerFrameItemButtonMixin, "OnModifiedClick", OnItemButtonModifiedClick)
  hooksecurefunc(ContainerFrameItemButtonMixin, "SetHasItem", function(button, hasItem)
    if not hasItem then
      ClearButtonMark(button)
    end
  end)
  hooksecurefunc("ContainerFrame_GenerateFrame", function(frame)
    HookBagFrameOnShow(frame)
    QueueRefresh()
  end)
  HookBagFrameOnShow(ContainerFrameCombinedBags)
  for _, frame in ContainerFrameUtil_EnumerateContainerFrames() do
    HookBagFrameOnShow(frame)
  end
end

function AuctionPrices.Bags.Install()
  HookContainerFrames()

  AuctionPrices.ListenToEvents({
    BAG_OPEN = QueueRefresh,
    BAG_UPDATE_DELAYED = QueueRefresh,
    PLAYER_REGEN_ENABLED = QueueRefresh,
  })
  AuctionPrices.SellWorth.ItemDataLoaded.Register(QueueRefresh)
  AuctionPrices.RefreshBagIcons()
end

AuctionPrices.DatabaseChanged.Register(AuctionPrices.RefreshBagIcons)
AuctionPrices.DoNotSellChanged.Register(AuctionPrices.RefreshBagIcons)
AuctionPrices.SellWorthSettingsChanged.Register(AuctionPrices.RefreshBagIcons)
