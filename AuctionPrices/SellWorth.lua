AuctionPrices.SellWorth = {}

AuctionPrices.SellWorth.Sale = {
  Unknown = "unknown",
  Auction = "auction",
  Vendor = "vendor",
  NotComparable = "notComparable",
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

local COPPER_PER_SILVER = 100
local COPPER_PER_GOLD = 10000

local function RequiredPriceDifferencePercent(vendorPrice)
  local settings = AuctionPrices.GetSellWorthSettings()
  if vendorPrice < COPPER_PER_SILVER then
    return settings.priceDifferenceUnderSilver
  end
  if vendorPrice < COPPER_PER_GOLD then
    return settings.priceDifferenceUnderGold
  end
  return settings.priceDifferenceOverGold
end

local function AuctionPriceBeatsVendor(auctionPrice, vendorPrice)
  local requiredPercent = RequiredPriceDifferencePercent(vendorPrice)
  return (auctionPrice - vendorPrice) * 100 >= vendorPrice * requiredPercent
end

function AuctionPrices.SellWorth.BestSale(containerItemInfo)
  local itemLink = containerItemInfo.hyperlink
  local itemName, _, _, _, _, _, _, _, _, _, vendorPrice = C_Item.GetItemInfo(itemLink)
  if not itemName then
    return Sale.Unknown
  end
  local auctionPrice = AuctionPrices.GetStoredUnitPrice(itemLink)
  if not auctionPrice or AuctionPrices.IsBagItemBound(containerItemInfo) then
    return Sale.NotComparable
  end
  if vendorPrice == 0 then
    return auctionPrice > 0 and Sale.Auction or Sale.NotComparable
  end
  if AuctionPriceBeatsVendor(auctionPrice, vendorPrice) then
    return Sale.Auction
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
    local bestSale = AuctionPrices.SellWorth.BestSale(itemInfo)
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

function AuctionPrices.SellWorth.CollectAuctionSlots()
  local auctionSlots, _, waitingForItemData = AuctionPrices.SellWorth.CollectCarriedSales()
  return auctionSlots, waitingForItemData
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
