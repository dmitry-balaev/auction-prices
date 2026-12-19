AuctionPrices.BagPrices = {}

local START_DELAY_SECONDS = 0.5
local RESULT_SETTLE_SECONDS = 0.3
local RESULT_TIMEOUT_SECONDS = 3
local ITEM_DATA_ATTEMPT_LIMIT = 10
local BATCH_LIMIT = 50
local MIN_OWN_RESULT_RATIO = 0.8
local PRICE_SORTS = {
  { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false },
}

local queryGeneration = 0
local queue
local batch
local suffixQuery
local seenPriceKeys = {}
local waitingForItemData = false
local startAttempts = 0
local startScheduled = false
local notedPriceCheck = false
local QueryNext
local ScheduleStart

local function IsChecking()
  return startScheduled or queue ~= nil or batch ~= nil or suffixQuery ~= nil or waitingForItemData
end

local function NotifyIfPriceCheckChanged()
  local checkingPrices = IsChecking()
  if checkingPrices == notedPriceCheck then
    return
  end
  notedPriceCheck = checkingPrices
  local priceCheckText = AuctionPrices.Text("CHECKING_PRICES")
  if checkingPrices then
    AuctionPrices.SetOperationStatus(priceCheckText)
  elseif AuctionPrices.OperationStatusText() == priceCheckText then
    AuctionPrices.SetOperationStatus(nil)
  end
  AuctionPrices.PriceCheckChanged.Notify()
end

local function PriceQueryBlocked()
  return AuctionPrices.Scan.IsInProgress() or AuctionPrices.Posting.IsActive()
end

function AuctionPrices.BagPrices.Stop()
  queryGeneration = queryGeneration + 1
  queue = nil
  batch = nil
  suffixQuery = nil
  seenPriceKeys = {}
  waitingForItemData = false
  startAttempts = 0
  startScheduled = false
  NotifyIfPriceCheckChanged()
end

local function ItemKeyToken(itemKey)
  local itemID = itemKey.itemID or 0
  local itemLevel = itemKey.itemLevel or 0
  local itemSuffix = itemKey.itemSuffix or 0
  local battlePetSpeciesID = itemKey.battlePetSpeciesID or 0
  return itemID .. ":" .. itemLevel .. ":" .. itemSuffix .. ":" .. battlePetSpeciesID
end

local function SearchItemKey(bagSlot)
  local itemLocation = ItemLocation:CreateFromBagAndSlot(bagSlot.bagID, bagSlot.slotID)
  if not itemLocation:IsValid() then
    return
  end
  local itemKey = C_AuctionHouse.GetItemKeyFromItem(itemLocation)
  if not itemKey then
    return
  end
  return {
    itemID = itemKey.itemID,
    itemLevel = itemKey.itemLevel or 0,
    itemSuffix = itemKey.itemSuffix or 0,
    battlePetSpeciesID = itemKey.battlePetSpeciesID or 0,
  }
end

local function RetryStartForMissingItemData()
  if not waitingForItemData or startAttempts >= ITEM_DATA_ATTEMPT_LIMIT then
    return false
  end
  waitingForItemData = false
  startAttempts = startAttempts + 1
  ScheduleStart()
  return true
end

local function TakeBrowseBatch()
  local itemLinksByKey = {}
  local itemKeys = {}
  local seenTokens = {}
  local index = 1
  while queue[index] and #itemKeys < BATCH_LIMIT do
    if AuctionPrices.LinkHasRandomSuffix(queue[index].itemLink) then
      index = index + 1
    else
      local bagSlot = table.remove(queue, index)
      local itemKey = SearchItemKey(bagSlot)
      if itemKey then
        local token = ItemKeyToken(itemKey)
        if not seenTokens[token] then
          seenTokens[token] = true
          itemLinksByKey[token] = bagSlot.itemLink
          table.insert(itemKeys, itemKey)
        end
      end
    end
  end
  return itemKeys, itemLinksByKey
end

local function TakeSuffixGroup()
  local itemID
  local itemLinks = {}
  local index = 1
  while queue[index] do
    local itemLink = queue[index].itemLink
    local slotItemID = tonumber(itemLink:match("item:(%d+)"))
    if not slotItemID or not AuctionPrices.LinkHasRandomSuffix(itemLink) then
      if slotItemID then
        index = index + 1
      else
        table.remove(queue, index)
      end
    elseif not itemID or slotItemID == itemID then
      itemID = slotItemID
      table.insert(itemLinks, table.remove(queue, index).itemLink)
    else
      index = index + 1
    end
  end
  if not itemID then
    return
  end
  return {
    itemID = itemID,
    itemLevel = 0,
    itemSuffix = 0,
    battlePetSpeciesID = 0,
  }, itemLinks
end

local function AbandonSearchAfterTimeout(sentBatch)
  local generation = queryGeneration
  C_Timer.After(RESULT_TIMEOUT_SECONDS, function()
    if generation ~= queryGeneration or batch ~= sentBatch then
      return
    end
    batch = nil
    QueryNext()
  end)
end

local function LotUnitPrice(result)
  local quantity = result and result.quantity
  local buyout = result and result.buyoutAmount
  if not quantity or quantity <= 0 or not buyout or buyout <= 0 then
    return
  end
  local unitPrice = math.floor(buyout / quantity)
  if unitPrice <= 0 then
    return
  end
  return unitPrice
end

local function LowestBuyout(itemKey)
  local lowest
  local resultCount = C_AuctionHouse.GetNumItemSearchResults(itemKey)
  for index = 1, resultCount do
    local unitPrice = LotUnitPrice(C_AuctionHouse.GetItemSearchResultInfo(itemKey, index))
    if unitPrice and (not lowest or unitPrice < lowest) then
      lowest = unitPrice
    end
  end
  return lowest
end

local function FinishSuffixQuery()
  suffixQuery = nil
  QueryNext()
  NotifyIfPriceCheckChanged()
end

local function AbandonSuffixQueryLater(sentQuery)
  local generation = queryGeneration
  C_Timer.After(RESULT_TIMEOUT_SECONDS, function()
    if generation ~= queryGeneration or suffixQuery ~= sentQuery then
      return
    end
    if sentQuery.receivedAt and GetTime() - sentQuery.receivedAt < RESULT_TIMEOUT_SECONDS then
      AbandonSuffixQueryLater(sentQuery)
      return
    end
    FinishSuffixQuery()
  end)
end

local function RequestMoreSuffixResults(itemKey)
  if not C_AuctionHouse.IsThrottledMessageSystemReady() then
    suffixQuery.waitingForThrottle = true
    return
  end
  suffixQuery.waitingForThrottle = false
  C_AuctionHouse.RequestMoreItemSearchResults(itemKey)
end

local function SendSuffixQuery(itemKey, itemLinks)
  local sentQuery = {
    itemKey = itemKey,
    itemLinks = itemLinks,
  }
  suffixQuery = sentQuery
  NotifyIfPriceCheckChanged()
  AbandonSuffixQueryLater(sentQuery)
  C_AuctionHouse.SendSellSearchQuery(itemKey, PRICE_SORTS, false)
end

local function SendNextSearch()
  local itemKeys, itemLinksByKey = TakeBrowseBatch()
  if itemKeys[1] then
    batch = {
      itemLinksByKey = itemLinksByKey,
      changedAt = GetTime(),
      waitingToSettle = false,
    }
    NotifyIfPriceCheckChanged()
    AbandonSearchAfterTimeout(batch)
    C_AuctionHouse.SearchForItemKeys(itemKeys, PRICE_SORTS)
    return
  end

  local itemKey, itemLinks = TakeSuffixGroup()
  if not itemKey then
    QueryNext()
    NotifyIfPriceCheckChanged()
    return
  end
  SendSuffixQuery(itemKey, itemLinks)
end

QueryNext = function()
  if PriceQueryBlocked() then
    AuctionPrices.BagPrices.Stop()
    return
  end
  if batch or suffixQuery then
    return
  end
  if not queue[1] then
    queue = nil
    if not RetryStartForMissingItemData() then
      AuctionPrices.BagPrices.Stop()
    end
    NotifyIfPriceCheckChanged()
    return
  end
  if not C_AuctionHouse.IsThrottledMessageSystemReady() then
    NotifyIfPriceCheckChanged()
    return
  end
  SendNextSearch()
  NotifyIfPriceCheckChanged()
end

local function StoreMatchedBrowsePrices()
  local browseResults = C_AuctionHouse.GetBrowseResults()
  local unitPriceByLink = {}
  local matchedResultCount = 0
  for _, browseResult in ipairs(browseResults) do
    local resultKey = browseResult.itemKey or {}
    local itemLink = batch.itemLinksByKey[ItemKeyToken(resultKey)]
    if itemLink then
      matchedResultCount = matchedResultCount + 1
      local minPrice = browseResult.minPrice
      if minPrice and minPrice > 0 and (not unitPriceByLink[itemLink] or minPrice < unitPriceByLink[itemLink]) then
        unitPriceByLink[itemLink] = minPrice
      end
    end
  end
  if matchedResultCount == 0 or matchedResultCount / #browseResults < MIN_OWN_RESULT_RATIO then
    return
  end
  for itemLink, unitPrice in pairs(unitPriceByLink) do
    AuctionPrices.StoreUnitPrice(itemLink, unitPrice)
  end
  batch = nil
  QueryNext()
end

local function ReadBrowseResultsWhenSettled(generation, currentBatch)
  if generation ~= queryGeneration or batch ~= currentBatch then
    return
  end
  local sinceLastChange = GetTime() - currentBatch.changedAt
  if sinceLastChange < RESULT_SETTLE_SECONDS then
    C_Timer.After(RESULT_SETTLE_SECONDS - sinceLastChange, function()
      ReadBrowseResultsWhenSettled(generation, currentBatch)
    end)
    return
  end
  currentBatch.waitingToSettle = false
  StoreMatchedBrowsePrices()
end

local function OnBrowseResultsChanged()
  if not batch then
    return
  end
  batch.changedAt = GetTime()
  if batch.waitingToSettle then
    return
  end
  batch.waitingToSettle = true
  local generation = queryGeneration
  local currentBatch = batch
  C_Timer.After(RESULT_SETTLE_SECONDS, function()
    ReadBrowseResultsWhenSettled(generation, currentBatch)
  end)
end

local function QueueBagSlot(bagID, slotID)
  local itemInfo = C_Container.GetContainerItemInfo(bagID, slotID)
  if not itemInfo or itemInfo.isLocked then
    return
  end
  local itemLink = itemInfo.hyperlink
  if not C_Item.GetItemInfo(itemLink) then
    waitingForItemData = true
    return
  end
  if AuctionPrices.IsBagItemBound(itemInfo) or AuctionPrices.IsConjuredItem(itemLink) then
    return
  end
  local priceKey = AuctionPrices.PrimaryPriceKey(itemLink)
  if not priceKey or seenPriceKeys[priceKey] then
    return
  end
  seenPriceKeys[priceKey] = true
  table.insert(queue, { bagID = bagID, slotID = slotID, itemLink = itemLink })
end

local function Start()
  if PriceQueryBlocked() then
    return
  end
  queryGeneration = queryGeneration + 1
  batch = nil
  suffixQuery = nil
  queue = {}
  waitingForItemData = false
  AuctionPrices.EachCarriedBagSlot(QueueBagSlot)
  if not waitingForItemData then
    startAttempts = 0
  end
  if queue[1] then
    QueryNext()
    NotifyIfPriceCheckChanged()
    return
  end
  queue = nil
  RetryStartForMissingItemData()
  NotifyIfPriceCheckChanged()
end

ScheduleStart = function()
  if startScheduled or queue or batch or suffixQuery or PriceQueryBlocked() then
    return
  end
  startScheduled = true
  NotifyIfPriceCheckChanged()
  local generation = queryGeneration
  C_Timer.After(START_DELAY_SECONDS, function()
    if generation ~= queryGeneration then
      return
    end
    startScheduled = false
    Start()
    NotifyIfPriceCheckChanged()
  end)
end

function AuctionPrices.BagPrices.CheckBags()
  AuctionPrices.BagPrices.Stop()
  startAttempts = 0
  ScheduleStart()
end

local function RetryIfWaitingForItemData()
  if waitingForItemData then
    ScheduleStart()
  end
end

local function OnThrottledSystemReady()
  if suffixQuery and suffixQuery.waitingForThrottle then
    RequestMoreSuffixResults(suffixQuery.itemKey)
    return
  end
  if queue and not batch and not suffixQuery then
    QueryNext()
  end
end

local function StoreSuffixPrice(unitPrice)
  for _, itemLink in ipairs(suffixQuery.itemLinks) do
    AuctionPrices.StoreUnitPrice(itemLink, unitPrice)
  end
  FinishSuffixQuery()
end

local function OnItemSearchResults(itemKey)
  if not suffixQuery or not itemKey or ItemKeyToken(itemKey) ~= ItemKeyToken(suffixQuery.itemKey) then
    return
  end
  local resultsAreComplete = C_AuctionHouse.HasFullItemSearchResults(itemKey)
  local lowest = LowestBuyout(itemKey)
  suffixQuery.receivedAt = GetTime()
  if not resultsAreComplete then
    RequestMoreSuffixResults(itemKey)
    return
  end
  if not lowest then
    FinishSuffixQuery()
    return
  end
  StoreSuffixPrice(lowest)
end

AuctionPrices.ListenToEvents({
  AUCTION_HOUSE_CLOSED = AuctionPrices.BagPrices.Stop,
  BAG_UPDATE_DELAYED = RetryIfWaitingForItemData,
  ITEM_DATA_LOAD_RESULT = RetryIfWaitingForItemData,
  AUCTION_HOUSE_BROWSE_RESULTS_UPDATED = OnBrowseResultsChanged,
  AUCTION_HOUSE_BROWSE_RESULTS_ADDED = OnBrowseResultsChanged,
  AUCTION_HOUSE_THROTTLED_SYSTEM_READY = OnThrottledSystemReady,
  ITEM_SEARCH_RESULTS_UPDATED = OnItemSearchResults,
})
