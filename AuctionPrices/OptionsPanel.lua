local PRICE_DIFFERENCE_MIN = 5
local PRICE_DIFFERENCE_MAX = 30
local PRICE_DIFFERENCE_STEP = 5
local PRICE_DIFFERENCE_SLIDER_WIDTH = 160
local COPPER_ICON = "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:2:0|t"
local SILVER_ICON = "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:2:0|t"
local GOLD_ICON = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:2:0|t"

local PRICE_DIFFERENCE_ROWS = {
  {
    sliderName = "AuctionPricesUnderSilverSlider",
    settingKey = "priceDifferenceUnderSilver",
    coinIcon = COPPER_ICON,
  },
  {
    sliderName = "AuctionPricesUnderGoldSlider",
    settingKey = "priceDifferenceUnderGold",
    coinIcon = SILVER_ICON,
  },
  {
    sliderName = "AuctionPricesOverGoldSlider",
    settingKey = "priceDifferenceOverGold",
    coinIcon = GOLD_ICON,
    showRange = true,
  },
}
local PRICE_DIFFERENCE_ROW_GAP = -8
local PRICE_DIFFERENCE_RANGE_OFFSET = -6

local PANEL_WIDTH = 560
local PANEL_HEIGHT = 720
local PANEL_PADDING = 16
local SECTION_INDENT = 20
local CONTROL_COLUMN_OFFSET = 250
local ACTION_BUTTON_WIDTH = 160
local ACTION_BUTTON_HEIGHT = 22

local ENABLED_LABEL_FONT = "GameFontNormal"
local DISABLED_LABEL_FONT = "GameFontDisable"

local lastScanLabel
local priceCountLabel
local clearDatabaseButton
local doNotSellCountLabel
local clearDoNotSellButton
local smartSellCheckbox
local sellWorthCheckbox
local lastPriceDifferenceLabel

local function LastScanText()
  local lastScanTime = AuctionPrices.GetRealmPriceDatabase().lastScan
  if not lastScanTime then
    return AuctionPrices.Text("LAST_SCAN_TIME", AuctionPrices.Text("NEVER"))
  end
  return AuctionPrices.Text("LAST_SCAN_TIME", date("%d-%m-%Y %H:%M", lastScanTime))
end

local function PercentText(percent)
  return percent .. "%"
end

local function NearestPriceDifference(value)
  local stepsFromMinimum = math.floor((value - PRICE_DIFFERENCE_MIN) / PRICE_DIFFERENCE_STEP + 0.5)
  local percent = PRICE_DIFFERENCE_MIN + stepsFromMinimum * PRICE_DIFFERENCE_STEP
  return math.min(PRICE_DIFFERENCE_MAX, math.max(PRICE_DIFFERENCE_MIN, percent))
end

local function PriceDifferenceLabelText(row, percent)
  local percentText = PercentText(percent)
  if row.slider:IsEnabled() then
    percentText = WHITE_FONT_COLOR:WrapTextInColorCode(percentText)
  end
  return AuctionPrices.Text("PROFIT_IN") .. " " .. row.coinIcon .. " — " .. percentText
end

local function ShowPriceDifference(row, percent)
  row.label:SetText(PriceDifferenceLabelText(row, percent))
end

local function SetSellWorthControlsEnabled(enabled)
  local textShade = enabled and 1 or 0.5
  for _, row in ipairs(PRICE_DIFFERENCE_ROWS) do
    row.label:SetFontObject(enabled and ENABLED_LABEL_FONT or DISABLED_LABEL_FONT)
    if enabled then
      row.slider:Enable()
    else
      row.slider:Disable()
    end
    if row.showRange then
      _G[row.slider:GetName() .. "Low"]:SetTextColor(textShade, textShade, textShade)
      _G[row.slider:GetName() .. "High"]:SetTextColor(textShade, textShade, textShade)
    end
  end
end

local function RefreshDatabaseSection()
  local storedPriceCount = AuctionPrices.CountStoredPrices()
  lastScanLabel:SetText(LastScanText())
  priceCountLabel:SetText(AuctionPrices.Text("STORED_RECORD_COUNT", storedPriceCount))
  clearDatabaseButton:SetEnabled(storedPriceCount > 0)
end

local function RefreshSellWorthSection()
  local sellWorthSettings = AuctionPrices.GetSellWorthSettings()
  sellWorthCheckbox:SetChecked(sellWorthSettings.enabled)
  SetSellWorthControlsEnabled(sellWorthSettings.enabled)
  for _, row in ipairs(PRICE_DIFFERENCE_ROWS) do
    local percent = sellWorthSettings[row.settingKey]
    if row.slider:GetValue() ~= percent then
      row.slider:SetValue(percent)
    end
    ShowPriceDifference(row, percent)
  end
end

local function RefreshSmartSellSection()
  local excludedItemCount = AuctionPrices.CountDoNotSell()
  smartSellCheckbox:SetChecked(AuctionPrices.GetSmartSellSettings().enabled)
  doNotSellCountLabel:SetText(AuctionPrices.Text("NOT_FOR_SALE_COUNT", excludedItemCount))
  clearDoNotSellButton:SetEnabled(excludedItemCount > 0)
end

local function RefreshOptionsPanel()
  RefreshDatabaseSection()
  RefreshSellWorthSection()
  RefreshSmartSellSection()
end

local function OnSmartSellCheckboxClicked(checkbox)
  AuctionPrices.SetSmartSellEnabled(checkbox:GetChecked())
end

local function OnSellWorthCheckboxClicked(checkbox)
  AuctionPrices.ChangeSellWorthSetting("enabled", checkbox:GetChecked())
end

local function OnPriceDifferenceChanged(slider, value)
  local percent = NearestPriceDifference(value)
  if math.abs(value - percent) > 0.01 then
    slider:SetValue(percent)
    return
  end
  ShowPriceDifference(slider.priceDifferenceRow, percent)
  local settingKey = slider.priceDifferenceRow.settingKey
  if AuctionPrices.GetSellWorthSettings()[settingKey] ~= percent then
    AuctionPrices.ChangeSellWorthSetting(settingKey, percent)
  end
end

local function CreateText(parent, font, text)
  local label = parent:CreateFontString(nil, "ARTWORK", font)
  label:SetJustifyH("LEFT")
  label:SetText(text)
  return label
end

local function CreateSectionDescription(parent, header, textKey)
  local description = CreateText(parent, "GameFontHighlightSmall", AuctionPrices.Text(textKey))
  description:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -4)
  description:SetWidth(PANEL_WIDTH - PANEL_PADDING * 2)
  description:SetWordWrap(true)
  description:SetSpacing(2)
  local descriptionGray = 0.75
  description:SetTextColor(descriptionGray, descriptionGray, descriptionGray)
  return description
end

local function CreateActionButton(parent, textKey, onClick)
  local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  button:SetSize(ACTION_BUTTON_WIDTH, ACTION_BUTTON_HEIGHT)
  button:SetText(AuctionPrices.Text(textKey))
  button:SetScript("OnClick", onClick)
  return button
end

local function CreateCheckbox(parent, label, onClick)
  local checkbox = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  checkbox:SetPoint("LEFT", label, "LEFT", CONTROL_COLUMN_OFFSET, 0)
  checkbox.Text:SetText("")
  checkbox:SetScript("OnClick", onClick)
  return checkbox
end

local function CreateHeader(parent)
  local title = CreateText(parent, "GameFontNormalHuge", "AuctionPrices")
  title:SetPoint("TOPLEFT", PANEL_PADDING, -12)
  title:SetTextColor(1, 1, 1)

  local defaultsButton = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  defaultsButton:SetPoint("TOPRIGHT", -PANEL_PADDING, -10)
  defaultsButton:SetSize(140, 24)
  defaultsButton:SetText(AuctionPrices.Text("DEFAULTS"))
  defaultsButton:SetScript("OnClick", AuctionPrices.ResetSettings)

  local divider = parent:CreateTexture(nil, "ARTWORK")
  divider:SetColorTexture(0.85, 0.7, 0.35, 0.85)
  divider:SetHeight(1)
  divider:SetPoint("TOPLEFT", 12, -46)
  divider:SetPoint("TOPRIGHT", -12, -46)
end

local function CreateDatabaseSection(parent)
  local databaseHeader = CreateText(parent, "GameFontHighlightLarge", AuctionPrices.Text("DATABASE"))
  databaseHeader:SetPoint("TOPLEFT", PANEL_PADDING, -62)
  local databaseDescription = CreateSectionDescription(parent, databaseHeader, "SAVED_PRICES_COMPARE_VENDOR")

  lastScanLabel = CreateText(parent, "GameFontNormal")
  lastScanLabel:SetPoint("TOPLEFT", databaseDescription, "BOTTOMLEFT", SECTION_INDENT, -12)

  priceCountLabel = CreateText(parent, "GameFontNormal")
  priceCountLabel:SetPoint("TOPLEFT", lastScanLabel, "BOTTOMLEFT", 0, -6)

  clearDatabaseButton = CreateActionButton(parent, "CLEAR_DATABASE", AuctionPrices.ClearStoredPrices)
  clearDatabaseButton:SetPoint("TOPLEFT", priceCountLabel, "BOTTOMLEFT", 0, -12)
end

local function CreatePriceDifferenceSlider(parent, row, label)
  local slider = CreateFrame("Slider", row.sliderName, parent, "OptionsSliderTemplate")
  slider:SetPoint("LEFT", label, "LEFT", CONTROL_COLUMN_OFFSET, 0)
  slider.Text:Hide()
  slider:SetWidth(PRICE_DIFFERENCE_SLIDER_WIDTH)
  slider:SetMinMaxValues(PRICE_DIFFERENCE_MIN, PRICE_DIFFERENCE_MAX)
  slider:SetValueStep(PRICE_DIFFERENCE_STEP)
  if slider.SetObeyStepOnDrag then
    slider:SetObeyStepOnDrag(true)
  end
  local lowLabel = _G[slider:GetName() .. "Low"]
  local highLabel = _G[slider:GetName() .. "High"]
  if row.showRange then
    lowLabel:ClearAllPoints()
    highLabel:ClearAllPoints()
    lowLabel:SetPoint("TOPLEFT", slider, "BOTTOMLEFT", 0, PRICE_DIFFERENCE_RANGE_OFFSET)
    highLabel:SetPoint("TOPRIGHT", slider, "BOTTOMRIGHT", 0, PRICE_DIFFERENCE_RANGE_OFFSET)
    lowLabel:SetText(PercentText(PRICE_DIFFERENCE_MIN))
    highLabel:SetText(PercentText(PRICE_DIFFERENCE_MAX))
  else
    lowLabel:Hide()
    highLabel:Hide()
  end
  slider.priceDifferenceRow = row
  slider:SetScript("OnValueChanged", OnPriceDifferenceChanged)
  return slider
end

local function CreateSellWorthSection(parent)
  local sellWorthHeader = CreateText(parent, "GameFontHighlightLarge", AuctionPrices.Text("AUCTION_PROFITABILITY"))
  sellWorthHeader:SetPoint("TOPLEFT", clearDatabaseButton, "BOTTOMLEFT", -SECTION_INDENT, -22)
  local sellWorthDescription = CreateSectionDescription(parent, sellWorthHeader, "VENDOR_SALE_ICON")

  local enableLabel = CreateText(parent, ENABLED_LABEL_FONT, AuctionPrices.Text("ENABLE"))
  enableLabel:SetPoint("TOPLEFT", sellWorthDescription, "BOTTOMLEFT", SECTION_INDENT, -14)
  sellWorthCheckbox = CreateCheckbox(parent, enableLabel, OnSellWorthCheckboxClicked)

  local previousRow = enableLabel
  local rowGap = -16
  for _, row in ipairs(PRICE_DIFFERENCE_ROWS) do
    local label = CreateText(parent, ENABLED_LABEL_FONT, AuctionPrices.Text("PROFIT_IN") .. " " .. row.coinIcon)
    label:SetPoint("TOPLEFT", previousRow, "BOTTOMLEFT", 0, rowGap)
    row.label = label
    row.slider = CreatePriceDifferenceSlider(parent, row, label)
    previousRow = label
    lastPriceDifferenceLabel = label
    rowGap = PRICE_DIFFERENCE_ROW_GAP
  end
end

local function CreateSmartSellSection(parent)
  local smartSellHeader = CreateText(parent, "GameFontHighlightLarge", AuctionPrices.Text("SMART_SELL"))
  smartSellHeader:SetPoint("TOPLEFT", lastPriceDifferenceLabel, "BOTTOMLEFT", -SECTION_INDENT, -34)
  local smartSellDescription = CreateSectionDescription(parent, smartSellHeader, "POST_PROFITABLE_OR_EXCLUDE")

  local enableLabel = CreateText(parent, ENABLED_LABEL_FONT, AuctionPrices.Text("ENABLE"))
  enableLabel:SetPoint("TOPLEFT", smartSellDescription, "BOTTOMLEFT", SECTION_INDENT, -14)
  smartSellCheckbox = CreateCheckbox(parent, enableLabel, OnSmartSellCheckboxClicked)

  doNotSellCountLabel = CreateText(parent, "GameFontNormal")
  doNotSellCountLabel:SetPoint("TOPLEFT", enableLabel, "BOTTOMLEFT", 0, -16)

  clearDoNotSellButton = CreateActionButton(parent, "CLEAR_LIST", AuctionPrices.ClearDoNotSell)
  clearDoNotSellButton:SetPoint("TOPLEFT", doNotSellCountLabel, "BOTTOMLEFT", 0, -12)
end

function AuctionPrices.SetupOptionsPanel()
  local optionsPanel = CreateFrame("Frame")
  optionsPanel:Hide()
  optionsPanel:SetSize(PANEL_WIDTH, PANEL_HEIGHT)

  CreateHeader(optionsPanel)
  CreateDatabaseSection(optionsPanel)
  CreateSellWorthSection(optionsPanel)
  CreateSmartSellSection(optionsPanel)

  optionsPanel:SetScript("OnShow", RefreshOptionsPanel)
  RefreshOptionsPanel()
  AuctionPrices.DatabaseChanged.Register(RefreshDatabaseSection)
  AuctionPrices.DoNotSellChanged.Register(RefreshSmartSellSection)
  AuctionPrices.SellWorthSettingsChanged.Register(RefreshSellWorthSection)
  AuctionPrices.SmartSellEnabledChanged.Register(RefreshSmartSellSection)

  local settingsCategory = Settings.RegisterCanvasLayoutCategory(optionsPanel, "AuctionPrices")
  Settings.RegisterAddOnCategory(settingsCategory)
end
