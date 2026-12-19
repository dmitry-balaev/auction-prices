local PREVIEW_ICON_SIZE = 44
local PAGE_LEFT = 6
local PAGE_RIGHT = 6
local PAGE_TOP = -32
local PAGE_BOTTOM = 28
local SECTION_TAB_TOP = -43
local LIST_TOP = -41
local ITEM_HEADER_HEIGHT = 72
local ITEM_HEADER_PADDING = 14
local PREVIEW_HEIGHT = ITEM_HEADER_HEIGHT + ITEM_HEADER_PADDING * 2
local PREVIEW_GAP = 4
local PREVIEW_BOTTOM_SPACE = PREVIEW_HEIGHT + PREVIEW_GAP
local PREVIEW_TEXT_GAP = 10
local ICON_LEFT_INSET = 18
local HEADER_TEXT_RIGHT_INSET = 16
local HEADER_LINE_GAP = 2
local LOT_FRAME_WIDTH = 272
local LOT_FRAME_LEFT = 10
local LOT_TO_PRICE_GAP = 4
local SUMMARY_RIGHT = 20
local MIN_LOT_FRAME_WIDTH = 240
local SUMMARY_AMOUNT_COPPER = 9999 * 10000 + 99 * 100 + 99
local MIN_SECTION_GAP = 12
local SALE_ROW_GAP = 6
local SUMMARY_LINE_GAP = 4
local SUMMARY_ROW_HEIGHT = 16
local ALIGNED_LABEL_WIDTH = 93
local MONEY_INPUT_GAP = 18
local MONEY_INPUT_WIDTH = 190
local PRICE_COLUMN_WIDTH = ALIGNED_LABEL_WIDTH + MONEY_INPUT_GAP + MONEY_INPUT_WIDTH
local DURATION_DROPDOWN_GAP = 19
local DURATION_DROPDOWN_WIDTH = 115
local DURATION_RIGHT = ALIGNED_LABEL_WIDTH + DURATION_DROPDOWN_GAP + DURATION_DROPDOWN_WIDTH
local DURATION_CONTROL_HEIGHT = 30
local LEFT_TAB_OFFSET = 44
local RIGHT_TAB_OFFSET = 8
local EVEN_COLUMN_RATIO = 0.5
local RIGHT_COLUMN_RATIO = EVEN_COLUMN_RATIO * 0.9
local LIST_BACKGROUND = "auctionhouse-background-index"
local POST_BUTTON_TEXT_PADDING = 40
local POST_BUTTON_HEIGHT = 22
local TAB_PADDING = 20
local MIN_TAB_WIDTH = 70
local TAB_ROW_OFFSET = 3
local SMART_SELL_FRAME_KEY = "AuctionPricesSmartSell"

local page
local leftInset
local rightInset
local previewPanel
local postButton
local relevantList
local unprofitableList
local excludedList
local profitableTab
local unprofitableTab
local excludedTab
local itemHeader
local headerContent
local previewIcon
local previewLotLabel
local previewName
local previewPrice
local previewPriceInput
local previewDeposit
local previewDuration
local depositRow
local priceRow
local depositLabel
local priceLabel
local previewEmptyNotice
local smartSellTab
local smartSellMode
local relevantEntries = {}
local unprofitableEntries = {}
local excludedEntries = {}
local showingUnprofitable = false
local waitingForItemData = false
local refreshQueued = false
local shownSlotKey
local priceEdited
local applyingStoredPrice

local function ExcludedItems()
  local excluded = {}
  local priceKeys = AuctionPrices.DoNotSellPriceKeys()
  table.sort(priceKeys)
  for _, priceKey in ipairs(priceKeys) do
    local itemID = tonumber(priceKey:match("^(%d+)"))
    if itemID then
      table.insert(excluded, { priceKey = priceKey, itemID = itemID })
    end
  end
  return excluded
end

local function UnprofitableItems(vendorSlots)
  local excludedPriceKeys = {}
  for _, priceKey in ipairs(AuctionPrices.DoNotSellPriceKeys()) do
    excludedPriceKeys[priceKey] = true
  end
  local items = {}
  for _, slot in ipairs(vendorSlots) do
    if not excludedPriceKeys[AuctionPrices.PrimaryPriceKey(slot.itemLink)] then
      table.insert(items, slot)
    end
  end
  return items
end

local function ChosenLeftList()
  if showingUnprofitable then
    return unprofitableList, unprofitableEntries
  end
  return relevantList, relevantEntries
end

local function CanPostNow()
  local _, entries = ChosenLeftList()
  local hasLots = AuctionPrices.Posting.IsActive() or entries[1] ~= nil
  return page:IsShown() and hasLots
end

local function UpdatePostButton()
  if not postButton then
    return
  end
  postButton:SetShown(CanPostNow() and not AuctionPrices.OperationStatusText())
end

local function ColumnSplit()
  return page:GetWidth() * (1 - RIGHT_COLUMN_RATIO)
end

local function CenterHeaderText()
  local textWidth = itemHeader:GetWidth() - ICON_LEFT_INSET - PREVIEW_ICON_SIZE - PREVIEW_TEXT_GAP - HEADER_TEXT_RIGHT_INSET
  if textWidth < 1 then
    return
  end
  previewLotLabel:SetWidth(textWidth)
  previewName:SetWidth(textWidth)
  local labelHeight = previewLotLabel:GetStringHeight()
  local nameHeight = previewName:GetStringHeight()
  if labelHeight < 1 then
    labelHeight = previewLotLabel:GetLineHeight()
  end
  if nameHeight < 1 then
    nameHeight = previewName:GetLineHeight()
  end
  previewLotLabel:ClearAllPoints()
  previewName:ClearAllPoints()
  previewLotLabel:SetPoint("BOTTOMLEFT", previewIcon, "RIGHT", PREVIEW_TEXT_GAP, (nameHeight + HEADER_LINE_GAP) / 2)
  previewName:SetPoint("TOPLEFT", previewIcon, "RIGHT", PREVIEW_TEXT_GAP, -(labelHeight + HEADER_LINE_GAP) / 2)
end

local summaryAmountWidth
local amountMeasure

local function SummaryAmountWidth()
  if summaryAmountWidth then
    return summaryAmountWidth
  end
  if not amountMeasure then
    amountMeasure = depositRow:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    amountMeasure:SetText(AuctionPrices.FormatMoney(SUMMARY_AMOUNT_COPPER))
    amountMeasure:Hide()
  end
  local width = amountMeasure:GetStringWidth()
  if width > 1 then
    summaryAmountWidth = width
  end
  return width
end

local function SummaryColumnWidth(panelWidth)
  local labelWidth = math.max(depositLabel:GetStringWidth(), priceLabel:GetStringWidth())
  local width = labelWidth + SUMMARY_LINE_GAP + SummaryAmountWidth()
  local room = panelWidth - LOT_FRAME_LEFT - LOT_FRAME_WIDTH - LOT_TO_PRICE_GAP - PRICE_COLUMN_WIDTH - MIN_SECTION_GAP - SUMMARY_RIGHT
  if room > labelWidth and width > room then
    return room
  end
  return width
end

local function LayoutSummaryRows(width)
  depositRow:SetWidth(width)
  priceRow:SetWidth(width)
  depositLabel:ClearAllPoints()
  previewDeposit:ClearAllPoints()
  priceLabel:ClearAllPoints()
  previewPrice:ClearAllPoints()
  depositLabel:SetPoint("LEFT", depositRow, "LEFT")
  previewDeposit:SetPoint("RIGHT", depositRow, "RIGHT")
  priceLabel:SetPoint("LEFT", priceRow, "LEFT")
  previewPrice:SetPoint("RIGHT", priceRow, "RIGHT")
end

local function PlaceSummaryRow(row, anchor, anchorRight, panelWidth)
  row:ClearAllPoints()
  row:SetPoint("RIGHT", anchor, "RIGHT", (panelWidth - SUMMARY_RIGHT) - anchorRight, 0)
end

local function PlaceSaleSection()
  if not previewPanel or not itemHeader or previewPanel:GetWidth() < 1 then
    return
  end
  local panelWidth = previewPanel:GetWidth()
  local summaryWidth = SummaryColumnWidth(panelWidth)
  local headerWidth = LOT_FRAME_WIDTH
  local summaryLeft = panelWidth - SUMMARY_RIGHT - summaryWidth
  local priceX = LOT_FRAME_LEFT + headerWidth + LOT_TO_PRICE_GAP
  if priceX + PRICE_COLUMN_WIDTH + MIN_SECTION_GAP > summaryLeft then
    headerWidth = math.max(summaryLeft - MIN_SECTION_GAP - PRICE_COLUMN_WIDTH - LOT_TO_PRICE_GAP - LOT_FRAME_LEFT, MIN_LOT_FRAME_WIDTH)
    priceX = math.max(LOT_FRAME_LEFT, math.min(LOT_FRAME_LEFT + headerWidth + LOT_TO_PRICE_GAP, summaryLeft - MIN_SECTION_GAP - PRICE_COLUMN_WIDTH))
  end
  itemHeader:ClearAllPoints()
  itemHeader:SetWidth(headerWidth)
  itemHeader:SetPoint("TOPLEFT", previewPanel, "TOPLEFT", LOT_FRAME_LEFT, -ITEM_HEADER_PADDING)
  itemHeader:SetPoint("BOTTOMLEFT", previewPanel, "BOTTOMLEFT", LOT_FRAME_LEFT, ITEM_HEADER_PADDING)
  previewPriceInput:ClearAllPoints()
  previewPriceInput:SetPoint("LEFT", previewPanel, "LEFT", priceX, -(DURATION_CONTROL_HEIGHT + SALE_ROW_GAP) / 2)
  previewDuration:ClearAllPoints()
  previewDuration:SetPoint("BOTTOMLEFT", previewPriceInput, "TOPLEFT", 0, SALE_ROW_GAP)
  LayoutSummaryRows(summaryWidth)
  PlaceSummaryRow(depositRow, previewDuration.Dropdown, priceX + DURATION_RIGHT, panelWidth)
  PlaceSummaryRow(priceRow, previewPriceInput.MoneyInputFrame, priceX + PRICE_COLUMN_WIDTH, panelWidth)
  CenterHeaderText()
end

local function ShowPreviewLotArea(shown)
  itemHeader:SetShown(shown)
  previewDuration:SetShown(shown)
  if not shown then
    depositRow:Hide()
    priceRow:Hide()
  end
  previewEmptyNotice:SetShown(not shown)
end

local function ShowStackPrice(unitPrice, quantity)
  local stackPrice = (unitPrice or 0) * (quantity or 0)
  local priceText = stackPrice > 0 and AuctionPrices.FormatMoney(stackPrice) or AuctionPrices.Text("UNKNOWN")
  previewPrice:SetText(priceText)
end

local function ShowPreviewItem(itemLink, quantity)
  local itemName, _, itemQuality, _, _, _, _, _, _, itemIcon = C_Item.GetItemInfo(itemLink)
  SetItemButtonTexture(previewIcon, itemIcon)
  SetItemButtonQuality(previewIcon, itemQuality, itemLink)
  SetItemButtonCount(previewIcon, quantity)
  if itemName then
    previewName:SetText(ITEM_QUALITY_COLORS[itemQuality].hex .. itemName .. "|r")
  else
    previewName:SetText(itemLink)
  end
end

local function ShowCurrentLotTooltip()
  if not previewIcon.bagID then
    return
  end
  GameTooltip:SetOwner(previewIcon, "ANCHOR_RIGHT")
  GameTooltip.auctionPricesSkipPrice = true
  GameTooltip:SetBagItem(previewIcon.bagID, previewIcon.slotID)
  GameTooltip.auctionPricesSkipPrice = nil
  GameTooltip:Show()
end

local function ShowStoredPrice(slot, unitPrice)
  local slotKey = AuctionPrices.BagSlotKey(slot)
  if shownSlotKey ~= slotKey then
    shownSlotKey = slotKey
    priceEdited = false
  end
  if priceEdited then
    return previewPriceInput:GetAmount()
  end
  if previewPriceInput:GetAmount() ~= unitPrice then
    applyingStoredPrice = true
    previewPriceInput:SetAmount(unitPrice)
    applyingStoredPrice = false
  end
  AuctionPrices.Posting.UseUnitPrice(slotKey, unitPrice)
  return unitPrice
end

local function ShowPreviewLot(lot, slot)
  ShowPreviewItem(lot.itemLink, lot.quantity)
  ShowStackPrice(ShowStoredPrice(slot, lot.unitPrice), lot.quantity)
  previewDeposit:SetText(AuctionPrices.FormatMoney(lot.deposit))
end

local function ShowUnknownLot()
  SetItemButtonTexture(previewIcon, nil)
  SetItemButtonQuality(previewIcon, nil)
  SetItemButtonCount(previewIcon, nil)
  previewName:SetText(AuctionPrices.Text("NO_ITEM"))
  previewPrice:SetText(AuctionPrices.Text("UNKNOWN"))
  previewDeposit:SetText(AuctionPrices.Text("UNKNOWN"))
  shownSlotKey = nil
  priceEdited = false
  applyingStoredPrice = true
  previewPriceInput:SetAmount(0)
  applyingStoredPrice = false
  AuctionPrices.Posting.ClearUnitPrice()
end

local function CurrentPreviewSlot()
  local _, entries = ChosenLeftList()
  return AuctionPrices.Posting.GetCurrentSlot()
    or AuctionPrices.Posting.ChosenAmong(entries)
    or entries[1]
end

local function RememberEnteredPrice()
  if applyingStoredPrice or not previewPriceInput then
    return
  end
  local slot = CurrentPreviewSlot()
  if not slot then
    return
  end
  priceEdited = true
  local unitPrice = previewPriceInput:GetAmount()
  AuctionPrices.Posting.UseUnitPrice(AuctionPrices.BagSlotKey(slot), unitPrice)
  local lot = AuctionPrices.Posting.DescribeLot(slot)
  if lot then
    ShowStackPrice(unitPrice, lot.quantity)
  end
end

local function RefreshPreview()
  local slot = CurrentPreviewSlot()
  AuctionPrices.ItemSlotList.Highlight(relevantList, slot)
  AuctionPrices.ItemSlotList.Highlight(unprofitableList, slot)
  previewIcon.bagID = slot and slot.bagID
  previewIcon.slotID = slot and slot.slotID
  local lot = slot and AuctionPrices.Posting.DescribeLot(slot)
  ShowPreviewLotArea(lot ~= nil or waitingForItemData)
  if lot then
    ShowPreviewLot(lot, slot)
  else
    ShowUnknownLot()
  end
  previewPriceInput:SetShown(lot ~= nil)
  depositRow:SetShown(lot ~= nil)
  priceRow:SetShown(lot ~= nil)
  PlaceSaleSection()
end

local function TotalStackValue(slots)
  local totalValue = 0
  for _, slot in ipairs(slots) do
    totalValue = totalValue + AuctionPrices.GetStoredUnitPrice(slot.itemLink) * slot.stackCount
  end
  return totalValue
end

local function ShowChosenLeftList()
  PanelTemplates_SelectTab(showingUnprofitable and unprofitableTab or profitableTab)
  PanelTemplates_DeselectTab(showingUnprofitable and profitableTab or unprofitableTab)
  unprofitableList.scroll:SetShown(showingUnprofitable)
  relevantList.scroll:SetShown(not showingUnprofitable)
  local list, entries = ChosenLeftList()
  AuctionPrices.ItemSlotList.Show(list, entries)
  if list.scroll:GetWidth() >= 1 then
    return
  end
  C_Timer.After(0, function()
    if not page or not page:IsShown() or not list.scroll:IsShown() then
      return
    end
    local currentList, currentEntries = ChosenLeftList()
    if currentList == list then
      AuctionPrices.ItemSlotList.Show(currentList, currentEntries)
    end
  end)
end

local function SetTabTotal(tab, titleKey, entries)
  local title = AuctionPrices.Text(titleKey)
  if entries and entries[1] then
    title = title .. " (" .. AuctionPrices.FormatMoney(TotalStackValue(entries)) .. ")"
  end
  tab:SetText(title)
  PanelTemplates_TabResize(tab, TAB_PADDING, nil, MIN_TAB_WIDTH)
end

local function RefreshLists()
  if not page or not page:IsShown() then
    return
  end
  local auctionSlots, vendorSlots
  auctionSlots, vendorSlots, waitingForItemData = AuctionPrices.SellWorth.CollectCarriedSales()
  local relevant = {}
  for _, slot in ipairs(auctionSlots) do
    if not AuctionPrices.IsDoNotSell(slot.itemLink) then
      table.insert(relevant, slot)
    end
  end
  relevantEntries = relevant
  unprofitableEntries = UnprofitableItems(vendorSlots)
  excludedEntries = ExcludedItems()
  SetTabTotal(profitableTab, "PROFITABLE_QUEUE", relevant)
  SetTabTotal(unprofitableTab, "NOT_PROFITABLE", unprofitableEntries)
  ShowChosenLeftList()
  AuctionPrices.ItemSlotList.Show(excludedList, excludedEntries)
  UpdatePostButton()
  RefreshPreview()
end

local function QueueRefreshLists()
  if refreshQueued or not page or not page:IsShown() then
    return
  end
  refreshQueued = true
  C_Timer.After(0, function()
    refreshQueued = false
    RefreshLists()
  end)
end

local function CreateListBackground(parent)
  local background = CreateFrame("Frame", nil, parent)
  background.layoutType = "InsetFrameTemplate"

  local texture = background:CreateTexture(nil, "BACKGROUND")
  texture:SetAtlas(LIST_BACKGROUND)
  texture:SetPoint("TOPLEFT", 3, -3)
  texture:SetPoint("BOTTOMRIGHT", -3, 3)

  local border = CreateFrame("Frame", nil, background, "NineSlicePanelTemplate")
  border:SetAllPoints()
  return background
end

local function CreatePreviewText(fontObject)
  local text = headerContent:CreateFontString(nil, "OVERLAY", fontObject)
  text:SetJustifyH("LEFT")
  return text
end

local function CreateItemHeader(preview)
  itemHeader = CreateFrame("Frame", nil, preview)
  itemHeader:SetPoint("TOPLEFT", preview, "TOPLEFT", ITEM_HEADER_PADDING, -ITEM_HEADER_PADDING)
  itemHeader:SetPoint("BOTTOMLEFT", preview, "BOTTOMLEFT", ITEM_HEADER_PADDING, ITEM_HEADER_PADDING)
  itemHeader:SetFrameLevel(preview:GetFrameLevel() + 2)
  local headerTexture = itemHeader:CreateTexture(nil, "BACKGROUND")
  headerTexture:SetAtlas("auctionhouse-itemheaderframe")
  headerTexture:SetAllPoints()

  headerContent = CreateFrame("Frame", nil, itemHeader)
  headerContent:SetPoint("LEFT", itemHeader, "LEFT", ICON_LEFT_INSET, 0)
  headerContent:SetSize(PREVIEW_ICON_SIZE, PREVIEW_ICON_SIZE)

  previewIcon = CreateFrame("Button", nil, headerContent, "GiantItemButtonTemplate")
  previewIcon:SetSize(PREVIEW_ICON_SIZE, PREVIEW_ICON_SIZE)
  previewIcon.Icon:SetSize(PREVIEW_ICON_SIZE - 4, PREVIEW_ICON_SIZE - 4)
  previewIcon.EmptyBackground:SetAllPoints()
  previewIcon:SetPoint("LEFT")
  previewIcon:RegisterForDrag()
  previewIcon:SetScript("OnDragStart", nil)
  previewIcon:SetScript("OnReceiveDrag", nil)
  previewIcon:SetScript("OnEnter", ShowCurrentLotTooltip)
  previewIcon:SetScript("OnLeave", GameTooltip_Hide)

  previewLotLabel = CreatePreviewText("GameFontNormal")
  previewLotLabel:SetPoint("TOPLEFT", previewIcon, "TOPRIGHT", PREVIEW_TEXT_GAP, 0)
  previewLotLabel:SetWordWrap(false)
  previewLotLabel:SetText(AuctionPrices.Text("LOT_BEING_POSTED"))

  previewName = CreatePreviewText("SystemFont_Shadow_Med2")
  previewName:SetPoint("TOPLEFT", previewLotLabel, "BOTTOMLEFT", 0, 0)
  previewName:SetPoint("BOTTOMLEFT", previewIcon, "BOTTOMRIGHT", PREVIEW_TEXT_GAP, 0)
  previewName:SetWordWrap(false)
  itemHeader:SetScript("OnSizeChanged", CenterHeaderText)
end

local function CreatePriceInput(preview)
  previewPriceInput = CreateFrame("Frame", nil, preview, "AuctionHouseAlignedPriceInputFrameTemplate")
  previewPriceInput:SetFrameLevel(preview:GetFrameLevel() + 5)
  previewPriceInput:SetLabel(AUCTION_HOUSE_BUYOUT_LABEL)
  previewPriceInput:SetSubtext(AUCTION_HOUSE_PER_ITEM_LABEL)
  previewPriceInput:SetWidth(PRICE_COLUMN_WIDTH)
  previewPriceInput:SetOnValueChangedCallback(RememberEnteredPrice)
  previewPriceInput:SetErrorShown(false)
  previewPriceInput:Hide()
end

local function CreateDurationDropdown(preview)
  previewDuration = CreateFrame("Frame", nil, preview, "AuctionHouseAlignedDurationTemplate")
  previewDuration:SetLabel(AUCTION_HOUSE_DURATION_LABEL)
  previewDuration:SetFrameLevel(preview:GetFrameLevel() + 5)
  previewDuration:SetHeight(DURATION_CONTROL_HEIGHT)
end

local function CreateSummaryText(parent, justify)
  local text = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  text:SetJustifyH(justify)
  text:SetWordWrap(false)
  return text
end

local function CreateSummaryRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row:SetFrameLevel(parent:GetFrameLevel() + 5)
  row:SetHeight(SUMMARY_ROW_HEIGHT)
  row:Hide()
  return row
end

local function CreateSaleSummary(preview)
  depositRow = CreateSummaryRow(preview)
  priceRow = CreateSummaryRow(preview)
  depositLabel = CreateSummaryText(depositRow, "LEFT")
  depositLabel:SetText(AuctionPrices.Text("DEPOSIT"))
  previewDeposit = CreateSummaryText(depositRow, "RIGHT")
  previewDeposit:SetText(AuctionPrices.Text("UNKNOWN"))
  priceLabel = CreateSummaryText(priceRow, "LEFT")
  priceLabel:SetText(AuctionPrices.Text("TOTAL_PRICE"))
  previewPrice = CreateSummaryText(priceRow, "RIGHT")
  previewPrice:SetText(AuctionPrices.Text("UNKNOWN"))
end

local function CreateEmptyNotice(preview)
  previewEmptyNotice = preview:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  previewEmptyNotice:SetPoint("LEFT", preview, "LEFT", ITEM_HEADER_PADDING, 0)
  previewEmptyNotice:SetPoint("RIGHT", preview, "RIGHT", -ITEM_HEADER_PADDING, 0)
  previewEmptyNotice:SetJustifyH("CENTER")
  previewEmptyNotice:SetJustifyV("MIDDLE")
  previewEmptyNotice:SetWordWrap(true)
  previewEmptyNotice:SetText(AuctionPrices.Text("NO_PROFITABLE_ITEMS"))
  previewEmptyNotice:Hide()
end

local function PlaceColumns()
  if not page or page:GetWidth() < 1 or not leftInset then
    return
  end
  local split = ColumnSplit()
  leftInset:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", split, PREVIEW_BOTTOM_SPACE)
  rightInset:SetPoint("TOPLEFT", page, "TOPLEFT", split, LIST_TOP)
  excludedTab:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPLEFT", PAGE_LEFT + split + RIGHT_TAB_OFFSET, SECTION_TAB_TOP)
  PlaceSaleSection()
end

local function CreatePreview(parent)
  previewPanel = CreateListBackground(parent)
  previewPanel:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, 0)
  previewPanel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
  previewPanel:SetHeight(PREVIEW_HEIGHT)
  previewPanel.OnDurationUpdated = RefreshPreview

  CreateItemHeader(previewPanel)
  CreatePriceInput(previewPanel)
  CreateDurationDropdown(previewPanel)
  CreateSaleSummary(previewPanel)
  CreateEmptyNotice(previewPanel)
end

local function CreateSectionTab(parent, inset, titleKey, anchorPoint, offsetX)
  local tab = CreateFrame("Button", nil, parent, "AuctionHouseFrameTopTabTemplate")
  tab:SetText(AuctionPrices.Text(titleKey))
  PanelTemplates_TabResize(tab, TAB_PADDING, nil, MIN_TAB_WIDTH)
  tab:SetPoint("TOPLEFT", parent:GetParent(), anchorPoint, offsetX, SECTION_TAB_TOP)
  tab:SetFrameLevel(inset:GetFrameLevel() + 5)
  PanelTemplates_SelectTab(tab)
  return tab
end

local function ShowLeftTab(unprofitable)
  PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
  if showingUnprofitable == unprofitable then
    return
  end
  showingUnprofitable = unprofitable
  local _, entries = ChosenLeftList()
  if entries[1] then
    AuctionPrices.Posting.ChooseForSale(entries[1])
    return
  end
  AuctionPrices.Posting.ClearForSale()
end

local function CreateLeftLists(parent)
  leftInset = CreateListBackground(parent)
  leftInset:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, LIST_TOP)
  leftInset:SetPoint("BOTTOMRIGHT", parent, "BOTTOMLEFT", 0, PREVIEW_BOTTOM_SPACE)
  profitableTab = CreateSectionTab(parent, leftInset, "PROFITABLE_QUEUE", "TOPLEFT", PAGE_LEFT + LEFT_TAB_OFFSET)
  SetTabTotal(profitableTab, "PROFITABLE_QUEUE")
  profitableTab:SetScript("OnClick", function()
    ShowLeftTab(false)
  end)
  unprofitableTab = CreateFrame("Button", nil, parent, "AuctionHouseFrameTopTabTemplate")
  unprofitableTab:SetFrameLevel(leftInset:GetFrameLevel() + 5)
  unprofitableTab:SetPoint("TOPLEFT", profitableTab, "TOPRIGHT", TAB_ROW_OFFSET, 0)
  SetTabTotal(unprofitableTab, "NOT_PROFITABLE")
  unprofitableTab:SetScript("OnClick", function()
    ShowLeftTab(true)
  end)
  relevantList = AuctionPrices.ItemSlotList.Create(leftInset, false)
  unprofitableList = AuctionPrices.ItemSlotList.Create(leftInset, false)
  unprofitableList.scroll:Hide()
  PanelTemplates_DeselectTab(unprofitableTab)
end

local function CreateRightLists(parent)
  rightInset = CreateListBackground(parent)
  rightInset:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, LIST_TOP)
  rightInset:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, PREVIEW_BOTTOM_SPACE)
  excludedTab = CreateSectionTab(parent, rightInset, "NOT_FOR_SALE", "TOP", RIGHT_TAB_OFFSET)
  excludedList = AuctionPrices.ItemSlotList.Create(rightInset, true)
end

local function OnPostButtonClicked()
  if AuctionPrices.Posting.IsActive() then
    AuctionPrices.Posting.PostNext()
    return
  end
  AuctionPrices.Posting.Start()
end

local function CreatePostButton()
  postButton = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
  postButton:SetPoint("BOTTOMRIGHT", AuctionHouseFrame, "BOTTOMRIGHT", -6, 6)
  postButton:SetHeight(POST_BUTTON_HEIGHT)
  postButton:SetText(AuctionPrices.Text("POST"))
  postButton:SetWidth(postButton:GetFontString():GetStringWidth() + POST_BUTTON_TEXT_PADDING)
  postButton:SetScript("OnClick", OnPostButtonClicked)
end

local function CreatePage()
  page = CreateFrame("Frame", nil, AuctionHouseFrame)
  page:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPLEFT", PAGE_LEFT, PAGE_TOP)
  page:SetPoint("BOTTOMRIGHT", AuctionHouseFrame, "BOTTOMRIGHT", -PAGE_RIGHT, PAGE_BOTTOM)
  page:Hide()

  CreatePreview(page)
  CreateLeftLists(page)
  CreateRightLists(page)
  CreatePostButton()

  page:SetScript("OnShow", function()
    PlaceColumns()
    AuctionPrices.BagPrices.CheckBags()
    C_Timer.After(0, RefreshLists)
  end)
  page:SetScript("OnSizeChanged", function()
    PlaceColumns()
    QueueRefreshLists()
  end)
  page:SetScript("OnHide", function()
    shownSlotKey = nil
    priceEdited = false
    AuctionPrices.Posting.ClearUnitPrice()
    AuctionPrices.Posting.Stop()
    AuctionPrices.BagPrices.Stop()
  end)
  AuctionHouseFrame[SMART_SELL_FRAME_KEY] = page
end

local function ApplySmartSellEnabled()
  local enabled = AuctionPrices.GetSmartSellSettings().enabled
  if not enabled then
    AuctionPrices.Posting.Stop()
  end
  if not smartSellTab then
    return
  end
  if enabled then
    PanelTemplates_TabResize(smartSellTab, TAB_PADDING, nil, MIN_TAB_WIDTH)
  else
    smartSellTab:SetWidth(1)
  end
  smartSellTab:SetShown(enabled)
  if not enabled and AuctionHouseFrame:GetDisplayMode() == smartSellMode then
    AuctionHouseFrame:SetDisplayMode(AuctionHouseFrameDisplayMode.Buy)
  end
end

local function SmartSellTabIndex()
  for index, tab in ipairs(AuctionHouseFrame.Tabs) do
    if tab == smartSellTab then
      return index
    end
  end
end

local function CreateTab()
  smartSellMode = { SMART_SELL_FRAME_KEY }
  AuctionHouseFrameDisplayMode.SmartSell = smartSellMode

  smartSellTab = CreateFrame("Button", "AuctionPricesSmartSellTab", AuctionHouseFrame, "AuctionHouseFrameDisplayModeTabTemplate")
  smartSellTab:SetText(AuctionPrices.Text("SMART_SELL"))
  smartSellTab.displayMode = smartSellMode
  PanelTemplates_TabResize(smartSellTab, TAB_PADDING, nil, MIN_TAB_WIDTH)
  local tabIndex = SmartSellTabIndex()
  if not tabIndex then
    table.insert(AuctionHouseFrame.Tabs, smartSellTab)
    tabIndex = #AuctionHouseFrame.Tabs
  end
  local previousTab = AuctionHouseFrame.Tabs[tabIndex - 1]
  smartSellTab:ClearAllPoints()
  smartSellTab:SetPoint("TOPLEFT", previousTab, "TOPRIGHT", TAB_ROW_OFFSET, 0)
  smartSellTab:SetFrameLevel(AuctionHouseFrame.BuyTab:GetFrameLevel())

  AuctionHouseFrame.numTabs = tabIndex
  AuctionHouseFrame.tabsForDisplayMode[smartSellMode] = tabIndex
  PanelTemplates_SetNumTabs(AuctionHouseFrame, tabIndex)
  PanelTemplates_UpdateTabs(AuctionHouseFrame)
  ApplySmartSellEnabled()

  hooksecurefunc(AuctionHouseFrame, "UpdateTitle", function(frame)
    if frame:GetDisplayMode() == smartSellMode then
      frame:SetTitle(AUCTION_HOUSE_FRAME_TITLE_SELL)
    end
  end)
end

AuctionPrices.AuctionHouseUILoaded.Register(function()
  CreatePage()
  CreateTab()
end)

local function RefreshListsIfWaitingForItemData()
  if waitingForItemData then
    QueueRefreshLists()
  end
end

AuctionPrices.ListenToEvents({
  AUCTION_HOUSE_CLOSED = function()
    relevantEntries = {}
  end,
  AUCTION_HOUSE_THROTTLED_MESSAGE_SENT = UpdatePostButton,
  AUCTION_HOUSE_THROTTLED_SYSTEM_READY = UpdatePostButton,
  BAG_UPDATE_DELAYED = QueueRefreshLists,
  ITEM_DATA_LOAD_RESULT = RefreshListsIfWaitingForItemData,
})

AuctionPrices.Posting.SetActivityCallback(RefreshLists)
AuctionPrices.PriceCheckChanged.Register(UpdatePostButton)
AuctionPrices.OperationStatusChanged.Register(UpdatePostButton)
AuctionPrices.SmartSellEnabledChanged.Register(ApplySmartSellEnabled)
AuctionPrices.DatabaseChanged.Register(RefreshLists)
AuctionPrices.DoNotSellChanged.Register(RefreshLists)
AuctionPrices.SellWorthSettingsChanged.Register(RefreshLists)
