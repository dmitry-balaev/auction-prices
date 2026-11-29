AuctionPrices.ItemSlotList = {}

local SLOT_SIZE = 37
local SLOT_GAP = 4
local SLOT_STEP = SLOT_SIZE + SLOT_GAP
local LIST_PADDING = 10

local function ScrollList(scroll, delta)
  local offset = scroll:GetVerticalScroll() - delta * SLOT_STEP
  scroll:SetVerticalScroll(math.min(math.max(offset, 0), scroll:GetVerticalScrollRange()))
end

local function ColumnCount(scroll)
  return math.max(math.floor((scroll:GetWidth() + SLOT_GAP) / SLOT_STEP), 1)
end

local function OnSlotClick(button, mouseButton)
  if button.excludedFromSale then
    if mouseButton == "RightButton" then
      AuctionPrices.RemoveDoNotSellKey(button.priceKey)
    end
    return
  end
  if mouseButton == "LeftButton" then
    AuctionPrices.Posting.ChooseForSale({ bagID = button.bagID, slotID = button.slotID, itemLink = button.itemLink })
    return
  end
  AuctionPrices.AddDoNotSell(button.itemLink)
end

local function ColoredItemName(item)
  if not item then
    return
  end
  local itemName, _, itemQuality = C_Item.GetItemInfo(item)
  if not itemName then
    return
  end
  local qualityColor = ITEM_QUALITY_COLORS[itemQuality]
  if not qualityColor then
    return itemName
  end
  return qualityColor.hex .. itemName .. "|r"
end

local function SlotItem(button)
  if button.itemLink then
    return button.itemLink
  end
  if not button.priceKey then
    return
  end
  return tonumber(button.priceKey:match("^(%d+)"))
end

local function ShowSlotTooltip(button, firstHintKey)
  local itemName = ColoredItemName(SlotItem(button))
  AuctionPrices.ShowTextTooltip(button, itemName or AuctionPrices.Text(firstHintKey))
  if itemName then
    GameTooltip:AddLine(AuctionPrices.Text(firstHintKey), nil, nil, nil, true)
    GameTooltip:Show()
  end
end

local function OnSlotEnter(button)
  if button.excludedFromSale then
    local hintKey = button.priceKey and "RIGHT_CLICK_RETURNS_TO_SALE" or "EASIER_TO_SELL_TO_VENDOR"
    ShowSlotTooltip(button, hintKey)
    return
  end
  ShowSlotTooltip(button, "LEFT_CLICK_POSTS_ITEM")
  GameTooltip:AddLine(AuctionPrices.Text("RIGHT_CLICK_EXCLUDES_ITEM"), nil, nil, nil, true)
  GameTooltip:Show()
end

local function CreateSlotButton(list)
  local button = CreateFrame("ItemButton", nil, list.content)
  button:SetSize(SLOT_SIZE, SLOT_SIZE)
  button.excludedFromSale = list.excludedFromSale

  local slotBackground = button:CreateTexture(nil, "BACKGROUND")
  slotBackground:SetAtlas("bags-item-slot64")
  slotBackground:SetAllPoints()

  local currentLotGlow = button:CreateTexture(nil, "OVERLAY", nil, 7)
  currentLotGlow:SetTexture("Interface\\Buttons\\CheckButtonHilight")
  currentLotGlow:SetBlendMode("ADD")
  currentLotGlow:SetAllPoints()
  currentLotGlow:Hide()
  button.currentLotGlow = currentLotGlow

  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:SetScript("OnClick", OnSlotClick)
  button:SetScript("OnEnter", OnSlotEnter)
  button:SetScript("OnLeave", GameTooltip_Hide)
  button:SetScript("OnMouseWheel", function(_, delta)
    ScrollList(list.scroll, delta)
  end)
  table.insert(list.buttons, button)
  return button
end

local function ShowSlotItem(button, slot, stackCount)
  local slotKey = AuctionPrices.BagSlotKey(slot)
  if button.slotKey ~= slotKey then
    button.slotKey = slotKey
    button:SetItemLocation(ItemLocation:CreateFromBagAndSlot(slot.bagID, slot.slotID))
  end
  button.bagID = slot.bagID
  button.slotID = slot.slotID
  button.itemLink = slot.itemLink
  button.priceKey = nil
  button:SetItemButtonCount(stackCount)
end

local function ShowExcludedItem(button, entry)
  button.itemLink = nil
  button.bagID = nil
  button.slotID = nil
  button.priceKey = entry.priceKey
  local slotKey = "id:" .. entry.priceKey
  if button.slotKey == slotKey then
    return
  end
  button.slotKey = slotKey
  button:SetItem(entry.itemID)
  button:SetItemButtonCount(0)
end

local function PlaceSlotButton(list, button, index, columns)
  local column = (index - 1) % columns
  local row = math.floor((index - 1) / columns)
  button:ClearAllPoints()
  button:SetPoint("TOPLEFT", list.content, "TOPLEFT", column * SLOT_STEP, -row * SLOT_STEP)
  button:Show()
end

local function HideSpareButtons(list, usedCount)
  for index = usedCount + 1, #list.buttons do
    local button = list.buttons[index]
    button.slotKey = nil
    button:Hide()
  end
end

local function ResizeListContent(list, entryCount, columns)
  local rows = math.ceil(entryCount / columns)
  local height = math.max(rows * SLOT_SIZE + (rows - 1) * SLOT_GAP, 1)
  list.content:SetSize(math.max(list.scroll:GetWidth(), 1), height)
  list.scroll:SetVerticalScroll(math.min(list.scroll:GetVerticalScroll(), list.scroll:GetVerticalScrollRange()))
end

function AuctionPrices.ItemSlotList.Create(inset, excludedFromSale)
  local list = { buttons = {}, excludedFromSale = excludedFromSale }
  list.scroll = CreateFrame("ScrollFrame", nil, inset)
  list.scroll:SetPoint("TOPLEFT", inset, "TOPLEFT", LIST_PADDING, -LIST_PADDING)
  list.scroll:SetPoint("BOTTOMRIGHT", inset, "BOTTOMRIGHT", -LIST_PADDING, LIST_PADDING)
  list.scroll:EnableMouseWheel(true)
  list.scroll:SetScript("OnMouseWheel", ScrollList)
  list.content = CreateFrame("Frame", nil, list.scroll)
  list.content:SetSize(1, 1)
  list.scroll:SetScrollChild(list.content)
  return list
end

function AuctionPrices.ItemSlotList.Show(list, slots)
  local columns = ColumnCount(list.scroll)
  for index, slot in ipairs(slots) do
    local button = list.buttons[index] or CreateSlotButton(list)
    if slot.bagID then
      ShowSlotItem(button, slot, slot.stackCount)
    else
      ShowExcludedItem(button, slot)
    end
    PlaceSlotButton(list, button, index, columns)
  end
  HideSpareButtons(list, #slots)
  ResizeListContent(list, #slots, columns)
end

function AuctionPrices.ItemSlotList.Highlight(list, highlightedSlot)
  for _, button in ipairs(list.buttons) do
    local isHighlighted = highlightedSlot ~= nil
      and button:IsShown()
      and AuctionPrices.IsSameBagPosition(button, highlightedSlot)
    button.currentLotGlow:SetShown(isHighlighted)
  end
end
