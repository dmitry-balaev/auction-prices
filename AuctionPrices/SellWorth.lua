AuctionPrices.SellWorth = {}

AuctionPrices.SellWorth.Sale = {
  Unknown = "unknown",
  Auction = "auction",
  Vendor = "vendor",
  NotComparable = "notComparable",
  VendorOnly = "vendorOnly",
}

local Sale = AuctionPrices.SellWorth.Sale

local pendingItemIDs = {}
local failedItemIDs = {}

AuctionPrices.SellWorth.ItemDataLoaded = AuctionPrices.CreateNotifier()

function AuctionPrices.SellWorth.RequestItemData(itemLink)
  local itemID = C_Item.GetItemInfoInstant(itemLink)
  if not itemID or pendingItemIDs[itemID] or failedItemIDs[itemID] then
    return
  end
  pendingItemIDs[itemID] = true
  C_Item.RequestLoadItemDataByID(itemID)
end

local function ProfitTier(profit)
  local settings = AuctionPrices.GetSellWorthSettings()
  if profit < COPPER_PER_SILVER then
    return settings.priceDifferenceUnderSilver, settings.ignoreCopperProfit
  end
  if profit < COPPER_PER_GOLD then
    return settings.priceDifferenceUnderGold, settings.ignoreSilverProfit
  end
  return settings.priceDifferenceOverGold, false
end

local function VendorStackPrice(containerItemInfo, bagID, slotID)
  if containerItemInfo.hasNoValue then
    return 0
  end
  local tooltipData = C_TooltipInfo.GetBagItem(bagID, slotID)
  local lines = tooltipData and tooltipData.lines
  if not lines then
    local unitSellPrice = select(11, C_Item.GetItemInfo(containerItemInfo.hyperlink)) or 0
    return unitSellPrice * AuctionPrices.StackCount(containerItemInfo.stackCount)
  end
  for _, line in ipairs(lines) do
    if line.type == Enum.TooltipDataLineType.SellPrice then
      return line.price or 0
    end
  end
  return 0
end

local function AuctionStackBeatsVendor(unitAuctionPrice, vendorStackPrice, stackCount)
  local auctionStackPrice = unitAuctionPrice * AuctionPrices.StackCount(stackCount)
  local stackProfit = auctionStackPrice - vendorStackPrice
  local requiredPercent, ignored = ProfitTier(stackProfit)
  if ignored then
    return false
  end
  return stackProfit * 100 >= vendorStackPrice * requiredPercent
end

function AuctionPrices.SellWorth.BestSale(containerItemInfo, bagID, slotID)
  local itemLink = containerItemInfo.hyperlink
  local itemName = C_Item.GetItemInfo(itemLink)
  if not itemName then
    return Sale.Unknown
  end
  if AuctionPrices.IsConjuredItem(itemLink) then
    return Sale.NotComparable
  end
  local vendorStackPrice = VendorStackPrice(containerItemInfo, bagID, slotID)
  if AuctionPrices.IsBagItemBound(containerItemInfo) then
    if vendorStackPrice > 0 then
      return Sale.VendorOnly
    end
    return Sale.NotComparable
  end
  local unitAuctionPrice = AuctionPrices.GetStoredUnitPrice(itemLink)
  if not unitAuctionPrice then
    return Sale.NotComparable
  end
  if vendorStackPrice == 0 and unitAuctionPrice <= 0 then
    return Sale.NotComparable
  end
  if AuctionStackBeatsVendor(unitAuctionPrice, vendorStackPrice, containerItemInfo.stackCount) then
    return Sale.Auction
  end
  if vendorStackPrice == 0 then
    return Sale.NotComparable
  end
  return Sale.Vendor
end

local function CarriedSlot(bagID, slotID, itemInfo)
  return {
    bagID = bagID,
    slotID = slotID,
    itemLink = itemInfo.hyperlink,
    stackCount = itemInfo.stackCount,
  }
end

function AuctionPrices.SellWorth.CollectCarriedSales()
  local auctionSlots = {}
  local vendorSlots = {}
  local waitingForItemData = false
  AuctionPrices.EachCarriedBagSlot(function(bagID, slotID)
    local itemInfo = C_Container.GetContainerItemInfo(bagID, slotID)
    if not itemInfo then
      return
    end
    local bestSale = AuctionPrices.SellWorth.BestSale(itemInfo, bagID, slotID)
    if bestSale == Sale.Unknown then
      waitingForItemData = true
      AuctionPrices.SellWorth.RequestItemData(itemInfo.hyperlink)
    elseif bestSale == Sale.Auction then
      table.insert(auctionSlots, CarriedSlot(bagID, slotID, itemInfo))
    elseif bestSale == Sale.Vendor then
      table.insert(vendorSlots, CarriedSlot(bagID, slotID, itemInfo))
    end
  end)
  return auctionSlots, vendorSlots, waitingForItemData
end

local function OnItemDataLoadResult(itemID, success)
  if not pendingItemIDs[itemID] then
    return
  end
  pendingItemIDs[itemID] = nil
  if not success then
    failedItemIDs[itemID] = true
  end
  AuctionPrices.SellWorth.ItemDataLoaded.Notify()
end

AuctionPrices.ListenToEvents({
  ITEM_DATA_LOAD_RESULT = OnItemDataLoadResult,
})
