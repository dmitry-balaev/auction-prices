AuctionPrices.Bags = {}

local VENDOR_ICON = "Interface\\GossipFrame\\VendorGossipIcon"
local VENDOR_ICON_INSET = 4
local VENDOR_ICON_SCALE = 0.4
local MIN_VENDOR_ICON_SIZE = 12
local MAX_VENDOR_ICON_SIZE = 18
local VENDOR_ICON_FRAME_LEVEL = 5
local VENDOR_OUTLINE_OFFSETS = {
  { -1, 1 }, { 0, 1 }, { 1, 1 },
  { -1, 0 }, { 1, 0 },
  { -1, -1 }, { 0, -1 }, { 1, -1 },
}

local Sale = AuctionPrices.SellWorth.Sale

local refreshQueued = false
local vendorIconByButton = setmetatable({}, { __mode = "k" })
local hookedBagFrames = setmetatable({}, { __mode = "k" })

local function VendorIconSize(button)
  local iconSize = math.floor(button:GetWidth() * VENDOR_ICON_SCALE)
  return math.min(math.max(iconSize, MIN_VENDOR_ICON_SIZE), MAX_VENDOR_ICON_SIZE)
end

local function CreateVendorIcon(button)
  local overlay = CreateFrame("Frame", nil, button)
  overlay:SetPoint("TOPLEFT", button, "TOPLEFT", VENDOR_ICON_INSET, -VENDOR_ICON_INSET)
  overlay:EnableMouse(false)
  overlay.outlines = {}
  for index, offset in ipairs(VENDOR_OUTLINE_OFFSETS) do
    local outline = overlay:CreateTexture(nil, "OVERLAY", nil, 0)
    outline:SetPoint("TOPLEFT", offset[1], offset[2])
    outline:SetPoint("BOTTOMRIGHT", offset[1], offset[2])
    outline:SetTexture(VENDOR_ICON)
    outline:SetVertexColor(0, 0, 0, 1)
    overlay.outlines[index] = outline
  end
  local icon = overlay:CreateTexture(nil, "OVERLAY", nil, 1)
  icon:SetAllPoints()
  icon:SetTexture(VENDOR_ICON)
  vendorIconByButton[button] = overlay
  return overlay
end

local function ShowVendorIcon(button)
  local overlay = vendorIconByButton[button]
  if not overlay then
    if InCombatLockdown() then
      return
    end
    overlay = CreateVendorIcon(button)
  end
  local iconSize = VendorIconSize(button)
  overlay:SetFrameLevel(button:GetFrameLevel() + VENDOR_ICON_FRAME_LEVEL)
  overlay:SetSize(iconSize, iconSize)
  overlay:Show()
end

local function HideVendorIcon(button)
  local overlay = vendorIconByButton[button]
  if overlay then
    overlay:Hide()
  end
end

local function MarkButton(button, containerItemInfo, bagID, slotID)
  local itemLink = containerItemInfo.hyperlink
  local bestSale = AuctionPrices.SellWorth.BestSale(containerItemInfo, bagID, slotID)
  if bestSale == Sale.Unknown then
    HideVendorIcon(button)
    AuctionPrices.SellWorth.RequestItemData(itemLink)
    return
  end
  if bestSale == Sale.VendorOnly then
    ShowVendorIcon(button)
    return
  end
  if AuctionPrices.IsDoNotSell(itemLink) or bestSale ~= Sale.Vendor then
    HideVendorIcon(button)
    return
  end
  ShowVendorIcon(button)
end

local function BagIDInRange(bagID, firstBagID, lastBagID)
  return firstBagID and lastBagID and bagID >= firstBagID and bagID <= lastBagID
end

local function IsBankBag(bagID)
  local bagIndex = Enum and Enum.BagIndex
  if not bagID or not bagIndex then
    return false
  end
  return BagIDInRange(bagID, bagIndex.CharacterBankTab_1, bagIndex.CharacterBankTab_9)
    or BagIDInRange(bagID, bagIndex.AccountBankTab_1, bagIndex.AccountBankTab_9)
end

local function BankBagAndSlot(button)
  if not button.GetBankTabID or not button.GetContainerSlotID then
    return
  end
  return button:GetBankTabID(), button:GetContainerSlotID()
end

local function BagAndSlot(button)
  local bagID, slotID = BankBagAndSlot(button)
  if bagID and slotID then
    return bagID, slotID
  end
  return button.bagID or button:GetAttribute("bagid"), button:GetID()
end

local function MarkableContainerItem(button)
  local bagID, slotID = BagAndSlot(button)
  if not bagID or not slotID or slotID <= 0 then
    return
  end
  if not AuctionPrices.IsCarriedBag(bagID) and not IsBankBag(bagID) then
    return
  end
  return C_Container.GetContainerItemInfo(bagID, slotID), bagID, slotID
end

local function UpdateButton(button)
  local containerItemInfo, bagID, slotID = MarkableContainerItem(button)
  if not containerItemInfo or not AuctionPrices.GetSellWorthSettings().enabled then
    HideVendorIcon(button)
    return
  end
  MarkButton(button, containerItemInfo, bagID, slotID)
end

local function UpdateBagFrame(frame)
  if not frame:IsShown() then
    return
  end
  for _, button in ipairs(frame.Items) do
    if button:IsShown() then
      UpdateButton(button)
    else
      HideVendorIcon(button)
    end
  end
end

local function UpdateBankPanel()
  local panel = BankPanel
  if not panel or not panel.EnumerateValidItems then
    return
  end
  for button in panel:EnumerateValidItems() do
    UpdateButton(button)
  end
end

local function RefreshBagIcons()
  for _, frame in ContainerFrameUtil_EnumerateContainerFrames() do
    UpdateBagFrame(frame)
  end
  UpdateBankPanel()
end

local function QueueRefresh()
  if refreshQueued then
    return
  end
  refreshQueued = true
  C_Timer.After(0, function()
    refreshQueued = false
    RefreshBagIcons()
  end)
end

local function HookBagFrameOnShow(frame)
  if not frame or hookedBagFrames[frame] then
    return
  end
  hookedBagFrames[frame] = true
  frame:HookScript("OnShow", QueueRefresh)
end

local function HookContainerFrames()
  hooksecurefunc(ContainerFrameMixin, "UpdateItems", UpdateBagFrame)
  hooksecurefunc(ContainerFrameMixin, "UpdateItemLayout", UpdateBagFrame)
  hooksecurefunc(ContainerFrameItemButtonMixin, "UpdateCooldown", UpdateButton)
  hooksecurefunc(ContainerFrameItemButtonMixin, "SetHasItem", function(button, hasItem)
    if not hasItem then
      HideVendorIcon(button)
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

local bankButtonsHooked = false

local function HookBankItemButtons()
  if bankButtonsHooked or not BankPanelItemButtonMixin then
    return
  end
  bankButtonsHooked = true
  hooksecurefunc(BankPanelItemButtonMixin, "Refresh", UpdateButton)
end

local function OnBankFrameOpened()
  HookBankItemButtons()
  QueueRefresh()
end

function AuctionPrices.Bags.Install()
  HookContainerFrames()
  HookBankItemButtons()

  AuctionPrices.ListenToEvents({
    BAG_OPEN = QueueRefresh,
    BAG_UPDATE_DELAYED = QueueRefresh,
    BANKFRAME_OPENED = OnBankFrameOpened,
    PLAYER_REGEN_ENABLED = QueueRefresh,
  })
  AuctionPrices.SellWorth.ItemDataLoaded.Register(QueueRefresh)
  RefreshBagIcons()
end

AuctionPrices.DatabaseChanged.Register(RefreshBagIcons)
AuctionPrices.DoNotSellChanged.Register(RefreshBagIcons)
AuctionPrices.SellWorthSettingsChanged.Register(RefreshBagIcons)
