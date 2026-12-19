local CHAT_PREFIX = "|cff33ff99AuctionPrices:|r "
local GOLD_ICON = "|TInterface\\MoneyFrame\\UI-GoldIcon:14:14:2:0|t"
local SILVER_ICON = "|TInterface\\MoneyFrame\\UI-SilverIcon:14:14:2:0|t"
local COPPER_ICON = "|TInterface\\MoneyFrame\\UI-CopperIcon:14:14:2:0|t"
local STALE_SCAN_SECONDS = 3 * 24 * 60 * 60

local NOT_SOULBOUND_BIND_TYPES = {
  [Enum.ItemBind.None] = true,
  [Enum.ItemBind.OnEquip] = true,
  [Enum.ItemBind.OnUse] = true,
}

function AuctionPrices.Print(textKey, ...)
  print(CHAT_PREFIX .. AuctionPrices.Text(textKey, ...))
end

function AuctionPrices.CountKeys(keyedTable)
  local keyCount = 0
  for _ in pairs(keyedTable) do
    keyCount = keyCount + 1
  end
  return keyCount
end

function AuctionPrices.CreateNotifier()
  local callbacks = {}
  local notifier = {}

  function notifier.Register(callback)
    table.insert(callbacks, callback)
  end

  function notifier.Notify()
    for _, callback in ipairs(callbacks) do
      callback()
    end
  end

  return notifier
end

function AuctionPrices.ListenToEvents(handlersByEvent)
  local listener = CreateFrame("Frame")
  for eventName in pairs(handlersByEvent) do
    listener:RegisterEvent(eventName)
  end
  listener:SetScript("OnEvent", function(_, eventName, ...)
    handlersByEvent[eventName](...)
  end)
end

function AuctionPrices.ShowTextTooltip(owner, text, red, green, blue)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:SetText(text, red, green, blue, nil, true)
  GameTooltip:Show()
end

local operationStatusText

function AuctionPrices.SetOperationStatus(text)
  if operationStatusText == text then
    return
  end
  operationStatusText = text
  AuctionPrices.OperationStatusChanged.Notify()
end

function AuctionPrices.OperationStatusText()
  return operationStatusText
end

AuctionPrices.AuctionHouseUILoaded = AuctionPrices.CreateNotifier()
AuctionPrices.PriceCheckChanged = AuctionPrices.CreateNotifier()
AuctionPrices.OperationStatusChanged = AuctionPrices.CreateNotifier()

function AuctionPrices.IsCarriedBag(bagID)
  return bagID >= BACKPACK_CONTAINER and bagID <= NUM_TOTAL_EQUIPPED_BAG_SLOTS
end

function AuctionPrices.EachCarriedBagSlot(visitSlot)
  for bagID = BACKPACK_CONTAINER, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
    for slotID = 1, C_Container.GetContainerNumSlots(bagID) do
      visitSlot(bagID, slotID)
    end
  end
end

function AuctionPrices.BagSlotKey(slot)
  return slot.bagID .. ":" .. slot.slotID .. ":" .. slot.itemLink
end

function AuctionPrices.IsSameBagPosition(slot, otherSlot)
  return slot.bagID == otherSlot.bagID and slot.slotID == otherSlot.slotID
end

function AuctionPrices.ItemLinkIsSoulbound(itemLink)
  local itemName, _, _, _, _, _, _, _, _, _, _, _, _, bindType = C_Item.GetItemInfo(itemLink)
  if not itemName then
    return false
  end
  if NOT_SOULBOUND_BIND_TYPES[bindType] then
    return C_Item.IsItemBindToAccountUntilEquip(itemLink)
  end
  return bindType ~= nil
end

function AuctionPrices.IsBagItemBound(containerItemInfo)
  return containerItemInfo.isBound or AuctionPrices.ItemLinkIsSoulbound(containerItemInfo.hyperlink)
end

local conjuredByItemID = {}

local function TooltipSaysConjured(itemLink)
  local tooltipData = C_TooltipInfo.GetHyperlink(itemLink)
  local lines = tooltipData and tooltipData.lines
  if not lines then
    return
  end
  for _, line in ipairs(lines) do
    if line.leftText == ITEM_CONJURED then
      return true
    end
  end
  return false
end

function AuctionPrices.IsConjuredItem(itemLink)
  local itemID = itemLink and C_Item.GetItemInfoInstant(itemLink)
  if not itemID then
    return false
  end
  local conjured = conjuredByItemID[itemID]
  if conjured ~= nil then
    return conjured
  end
  conjured = TooltipSaysConjured(itemLink)
  if conjured == nil then
    return false
  end
  conjuredByItemID[itemID] = conjured
  return conjured
end

function AuctionPrices.StackCount(stackCount)
  if not stackCount or stackCount < 1 then
    return 1
  end
  return stackCount
end

function AuctionPrices.FormatMoney(copperAmount)
  copperAmount = math.floor(copperAmount)
  local copper = copperAmount % COPPER_PER_SILVER
  local silver = math.floor(copperAmount / COPPER_PER_SILVER) % SILVER_PER_GOLD
  local gold = math.floor(copperAmount / COPPER_PER_GOLD)
  local moneyParts = { copper .. COPPER_ICON }

  if gold > 0 or silver > 0 then
    table.insert(moneyParts, 1, silver .. SILVER_ICON)
  end
  if gold > 0 then
    table.insert(moneyParts, 1, gold .. GOLD_ICON)
  end
  return table.concat(moneyParts, " ")
end

local function RemindAboutScan()
  local lastScanTime = AuctionPrices.GetRealmPriceDatabase().lastScan
  if not lastScanTime or AuctionPrices.CountStoredPrices() == 0 then
    AuctionPrices.Print("PRICE_DATABASE_MISSING")
    return
  end
  if time() - lastScanTime > STALE_SCAN_SECONDS then
    AuctionPrices.Print("PRICES_ARE_STALE")
  end
end

local function OnAddonLoaded(addonName)
  if addonName ~= "AuctionPrices" then
    return
  end
  AuctionPrices.InitializeDatabase()
  AuctionPrices.InitializeSettings()
  AuctionPrices.SetupOptionsPanel()
  EventUtil.ContinueOnAddOnLoaded("Blizzard_AuctionHouseUI", AuctionPrices.AuctionHouseUILoaded.Notify)
end

local function OnPlayerLogin()
  AuctionPrices.Tooltips.InstallHooks()
  AuctionPrices.Bags.Install()
  RemindAboutScan()
end

AuctionPrices.ListenToEvents({
  ADDON_LOADED = OnAddonLoaded,
  PLAYER_LOGIN = OnPlayerLogin,
})
