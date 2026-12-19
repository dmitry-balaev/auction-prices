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
    ignoreSettingKey = "ignoreCopperProfit",
    coinIcon = COPPER_ICON,
  },
  {
    sliderName = "AuctionPricesUnderGoldSlider",
    settingKey = "priceDifferenceUnderGold",
    ignoreSettingKey = "ignoreSilverProfit",
    coinIcon = SILVER_ICON,
  },
  {
    sliderName = "AuctionPricesOverGoldSlider",
    settingKey = "priceDifferenceOverGold",
    coinIcon = GOLD_ICON,
    showRange = true,
  },
}
local PRICE_DIFFERENCE_ROW_GAP = -16
local PRICE_DIFFERENCE_RANGE_OFFSET = -6
local PRICE_DIFFERENCE_CONTROL_GAP = 28
local IGNORE_PROFIT_SCALE = 0.9

local PANEL_WIDTH = 560
local PANEL_HEIGHT = 800
local PANEL_PADDING = 16
local SECTION_INDENT = 20
local SECTION_DESCRIPTION_GAP = -8
local CONTROL_COLUMN_OFFSET = 250
local ACTION_BUTTON_WIDTH = 160
local ACTION_BUTTON_HEIGHT = 22

local ENABLED_LABEL_FONT = "GameFontNormal"
local DISABLED_LABEL_FONT = "GameFontDisable"
local SECONDS_PER_DAY = 24 * 60 * 60

local lastScanLabel
local priceCountLabel
local clearDatabaseButton
local doNotSellCountLabel
local clearDoNotSellButton
local smartSellCheckbox
local sellWorthCheckbox
local lastPriceDifferenceLabel
local lastSmartSellLabel

local function StartOfLocalDay(timestamp)
  local calendar = date("*t", timestamp)
  calendar.hour = 0
  calendar.min = 0
  calendar.sec = 0
  return time(calendar)
end

local function DaysAgo(timestamp)
  local elapsedDays = (StartOfLocalDay(time()) - StartOfLocalDay(timestamp)) / SECONDS_PER_DAY
  return math.floor(elapsedDays + 0.5)
end

local function DaysAgoText(daysAgo)
  local lastTwoDigits = daysAgo % 100
  local lastDigit = daysAgo % 10
  if lastDigit == 1 and lastTwoDigits ~= 11 then
    return AuctionPrices.Text("DAY_AGO", daysAgo)
  end
  if lastDigit >= 2 and lastDigit <= 4 and (lastTwoDigits < 12 or lastTwoDigits > 14) then
    return AuctionPrices.Text("DAYS_AGO_FEW", daysAgo)
  end
  return AuctionPrices.Text("DAYS_AGO_MANY", daysAgo)
end

local function LastScanAgeText(lastScanTime)
  local daysAgo = DaysAgo(lastScanTime)
  if daysAgo <= 0 then
    return AuctionPrices.Text("TODAY")
  end
  return DaysAgoText(daysAgo)
end

local function LastScanText()
  local lastScanTime = AuctionPrices.GetRealmPriceDatabase().lastScan
  if not lastScanTime then
    return AuctionPrices.Text("LAST_SCAN_TIME", AuctionPrices.Text("NEVER"))
  end
  return AuctionPrices.Text("LAST_SCAN_TIME", LastScanAgeText(lastScanTime))
end

local function PercentText(percent)
  return percent .. "%"
end

local function NearestPriceDifference(value)
  local stepsFromMinimum = math.floor((value - PRICE_DIFFERENCE_MIN) / PRICE_DIFFERENCE_STEP + 0.5)
  local percent = PRICE_DIFFERENCE_MIN + stepsFromMinimum * PRICE_DIFFERENCE_STEP
  return math.min(PRICE_DIFFERENCE_MAX, math.max(PRICE_DIFFERENCE_MIN, percent))
end

local function ProfitIgnored(row)
  local settingKey = row.ignoreSettingKey
  if not settingKey then
    return false
  end
  return AuctionPrices.GetSellWorthSettings()[settingKey]
end

local function ProfitLabelActive(row)
  return row.slider:IsEnabled() and not ProfitIgnored(row)
end

local function PriceDifferenceLabelText(row, percent)
  local percentText = PercentText(percent)
  if ProfitLabelActive(row) then
    percentText = WHITE_FONT_COLOR:WrapTextInColorCode(percentText)
  end
  return AuctionPrices.Text("PROFIT_IN") .. " " .. row.coinIcon .. " — " .. percentText
end

local function ShowPriceDifference(row, percent)
  row.label:SetText(PriceDifferenceLabelText(row, percent))
end

local function SetIgnoreProfitFont(caption, font)
  caption:SetFontObject(font)
  caption:SetTextScale(IGNORE_PROFIT_SCALE)
end

local function SetSellWorthControlsEnabled(enabled)
  local textShade = enabled and 1 or 0.5
  for _, row in ipairs(PRICE_DIFFERENCE_ROWS) do
    if enabled then
      row.slider:Enable()
    else
      row.slider:Disable()
    end
    row.label:SetFontObject(ProfitLabelActive(row) and ENABLED_LABEL_FONT or DISABLED_LABEL_FONT)
    if row.showRange then
      _G[row.slider:GetName() .. "Low"]:SetTextColor(textShade, textShade, textShade)
      _G[row.slider:GetName() .. "High"]:SetTextColor(textShade, textShade, textShade)
    end
    if row.ignoreCheckbox then
      row.ignoreCheckbox:SetEnabled(enabled)
      SetIgnoreProfitFont(row.ignoreLabel, enabled and ENABLED_LABEL_FONT or DISABLED_LABEL_FONT)
    end
  end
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
    if row.ignoreCheckbox then
      local coveredBySilver = row.ignoreSettingKey == "ignoreCopperProfit" and sellWorthSettings.ignoreSilverProfit
      row.ignoreCheckbox:SetShown(not coveredBySilver)
      row.ignoreLabel:SetShown(not coveredBySilver)
      row.ignoreCheckbox:SetChecked(sellWorthSettings[row.ignoreSettingKey])
    end
  end
end

local function RefreshSmartSellSection()
  smartSellCheckbox:SetChecked(AuctionPrices.GetSmartSellSettings().enabled)
end

local function RefreshDatabaseSection()
  local storedPriceCount = AuctionPrices.CountStoredPrices()
  lastScanLabel:SetText(LastScanText())
  priceCountLabel:SetText(AuctionPrices.Text("STORED_RECORD_COUNT", storedPriceCount))
  clearDatabaseButton:SetEnabled(storedPriceCount > 0)

  local excludedItemCount = AuctionPrices.CountDoNotSell()
  doNotSellCountLabel:SetText(AuctionPrices.Text("STORED_RECORD_COUNT", excludedItemCount))
  clearDoNotSellButton:SetEnabled(excludedItemCount > 0)
end

local function RefreshOptionsPanel()
  RefreshSellWorthSection()
  RefreshSmartSellSection()
  RefreshDatabaseSection()
end

local function OnSmartSellCheckboxClicked(checkbox)
  AuctionPrices.SetSmartSellEnabled(checkbox:GetChecked())
end

local function OnSellWorthCheckboxClicked(checkbox)
  AuctionPrices.ChangeSellWorthSetting("enabled", checkbox:GetChecked())
end

local function OnIgnoreProfitClicked(checkbox)
  AuctionPrices.ChangeSellWorthSetting(checkbox.settingKey, checkbox:GetChecked())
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

local function CreateSectionDescription(parent, anchor, textKey, offsetX, offsetY)
  local description = CreateText(parent, "GameFontHighlightSmall", AuctionPrices.Text(textKey))
  description:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", offsetX or 0, offsetY or SECTION_DESCRIPTION_GAP)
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

local function CreatePriceDifferenceSlider(parent, row, label)
  local slider = CreateFrame("Slider", row.sliderName, parent, "OptionsSliderTemplate")
  slider:SetPoint("LEFT", label, "RIGHT", PRICE_DIFFERENCE_CONTROL_GAP, 0)
  slider.Text:Hide()
  slider:SetWidth(PRICE_DIFFERENCE_SLIDER_WIDTH)
  slider:SetMinMaxValues(PRICE_DIFFERENCE_MIN, PRICE_DIFFERENCE_MAX)
  slider:SetValueStep(PRICE_DIFFERENCE_STEP)
  slider:SetObeyStepOnDrag(true)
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

local function CreateIgnoreProfitCheckbox(parent, row)
  local checkbox = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  checkbox:SetPoint("LEFT", row.slider, "RIGHT", PRICE_DIFFERENCE_CONTROL_GAP, 0)
  checkbox:SetScale(IGNORE_PROFIT_SCALE)
  checkbox.Text:SetText("")
  checkbox.settingKey = row.ignoreSettingKey
  checkbox:SetScript("OnClick", OnIgnoreProfitClicked)
  local caption = CreateText(parent, ENABLED_LABEL_FONT, AuctionPrices.Text("DO_NOT_COUNT_AS_PROFITABLE"))
  SetIgnoreProfitFont(caption, ENABLED_LABEL_FONT)
  caption:SetPoint("LEFT", checkbox, "RIGHT", 2, 0)
  row.ignoreCheckbox = checkbox
  row.ignoreLabel = caption
end

local function CreateSellWorthSection(parent)
  local sellWorthHeader = CreateText(parent, "GameFontHighlightLarge", AuctionPrices.Text("AUCTION_PROFITABILITY"))
  sellWorthHeader:SetPoint("TOPLEFT", PANEL_PADDING, -62)
  local sellWorthDescription = CreateSectionDescription(parent, sellWorthHeader, "VENDOR_SALE_ICON")

  local enableLabel = CreateText(parent, ENABLED_LABEL_FONT, AuctionPrices.Text("ENABLE"))
  enableLabel:SetPoint("TOPLEFT", sellWorthDescription, "BOTTOMLEFT", SECTION_INDENT, -14)
  sellWorthCheckbox = CreateCheckbox(parent, enableLabel, OnSellWorthCheckboxClicked)

  local priceDifferenceNote = CreateText(parent, "GameFontHighlightSmall", AuctionPrices.Text("UNPROFITABLE_PRICE_DIFFERENCE"))
  priceDifferenceNote:SetPoint("TOPLEFT", enableLabel, "BOTTOMLEFT", 0, -14)
  priceDifferenceNote:SetWidth(PANEL_WIDTH - PANEL_PADDING * 2 - SECTION_INDENT)
  priceDifferenceNote:SetWordWrap(true)
  priceDifferenceNote:SetSpacing(2)
  local descriptionGray = 0.75
  priceDifferenceNote:SetTextColor(descriptionGray, descriptionGray, descriptionGray)

  local previousRow = priceDifferenceNote
  local rowGap = -14
  for _, row in ipairs(PRICE_DIFFERENCE_ROWS) do
    local label = CreateText(parent, ENABLED_LABEL_FONT, AuctionPrices.Text("PROFIT_IN") .. " " .. row.coinIcon)
    label:SetPoint("TOPLEFT", previousRow, "BOTTOMLEFT", 0, rowGap)
    row.label = label
    row.slider = CreatePriceDifferenceSlider(parent, row, label)
    if row.ignoreSettingKey then
      CreateIgnoreProfitCheckbox(parent, row)
    end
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
  lastSmartSellLabel = enableLabel
end

local function CreateDatabaseSection(parent)
  local databaseHeader = CreateText(parent, "GameFontHighlightLarge", AuctionPrices.Text("DATABASE"))
  databaseHeader:SetPoint("TOPLEFT", lastSmartSellLabel, "BOTTOMLEFT", -SECTION_INDENT, -22)
  local databaseDescription = CreateSectionDescription(parent, databaseHeader, "SAVED_PRICES_COMPARE_VENDOR")

  lastScanLabel = CreateText(parent, "GameFontNormal")
  lastScanLabel:SetPoint("TOPLEFT", databaseDescription, "BOTTOMLEFT", SECTION_INDENT, -12)

  priceCountLabel = CreateText(parent, "GameFontNormal")
  priceCountLabel:SetPoint("TOPLEFT", lastScanLabel, "BOTTOMLEFT", 0, -6)

  clearDatabaseButton = CreateActionButton(parent, "CLEAR_DATABASE", AuctionPrices.ClearStoredPrices)
  clearDatabaseButton:SetPoint("TOPLEFT", priceCountLabel, "BOTTOMLEFT", 0, -12)

  local notForSaleDescription = CreateSectionDescription(parent, clearDatabaseButton, "EXCLUDED_FROM_AUCTION_SALE", -SECTION_INDENT, -16)

  doNotSellCountLabel = CreateText(parent, "GameFontNormal")
  doNotSellCountLabel:SetPoint("TOPLEFT", notForSaleDescription, "BOTTOMLEFT", SECTION_INDENT, -12)

  clearDoNotSellButton = CreateActionButton(parent, "CLEAR_DATABASE", AuctionPrices.ClearDoNotSell)
  clearDoNotSellButton:SetPoint("TOPLEFT", doNotSellCountLabel, "BOTTOMLEFT", 0, -12)
end

function AuctionPrices.SetupOptionsPanel()
  local optionsPanel = CreateFrame("Frame")
  optionsPanel:Hide()
  optionsPanel:SetSize(PANEL_WIDTH, PANEL_HEIGHT)

  CreateHeader(optionsPanel)
  CreateSellWorthSection(optionsPanel)
  CreateSmartSellSection(optionsPanel)
  CreateDatabaseSection(optionsPanel)

  optionsPanel:SetScript("OnShow", RefreshOptionsPanel)
  RefreshOptionsPanel()
  AuctionPrices.DatabaseChanged.Register(RefreshDatabaseSection)
  AuctionPrices.DoNotSellChanged.Register(RefreshDatabaseSection)
  AuctionPrices.SellWorthSettingsChanged.Register(RefreshSellWorthSection)
  AuctionPrices.SmartSellEnabledChanged.Register(RefreshSmartSellSection)

  local settingsCategory = Settings.RegisterCanvasLayoutCategory(optionsPanel, "AuctionPrices")
  Settings.RegisterAddOnCategory(settingsCategory)
end
