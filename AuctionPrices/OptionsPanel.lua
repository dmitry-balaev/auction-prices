local MIN_PROFIT_MAX_DIGITS = 5
local MIN_PROFIT_INPUT_WIDTH = 60
local CURRENCY_DROPDOWN_WIDTH = 40
local CURRENCY_ICON_SIZE = 14

local MARK_OPTIONS = {
  { mark = AuctionPrices.SellWorthMarks.Auction, textKey = "MARK_PROFITABLE_WITH_ICON" },
  { mark = AuctionPrices.SellWorthMarks.Vendor, textKey = "DIM_UNPROFITABLE" },
  { mark = AuctionPrices.SellWorthMarks.Both, textKey = "MARK_BOTH_WAYS" },
}

local CURRENCY_OPTIONS = {
  { currency = AuctionPrices.Currencies.Copper, icon = "Interface\\MoneyFrame\\UI-CopperIcon" },
  { currency = AuctionPrices.Currencies.Silver, icon = "Interface\\MoneyFrame\\UI-SilverIcon" },
  { currency = AuctionPrices.Currencies.Gold, icon = "Interface\\MoneyFrame\\UI-GoldIcon" },
}

local PANEL_WIDTH = 560
local PANEL_HEIGHT = 640
local PANEL_PADDING = 16
local SECTION_INDENT = 20
local CONTROL_COLUMN_OFFSET = 250
local ACTION_BUTTON_WIDTH = 160
local ACTION_BUTTON_HEIGHT = 22

local ENABLED_LABEL_FONT = "GameFontNormal"
local DISABLED_LABEL_FONT = "GameFontDisable"
local ENABLED_INPUT_FONT = "ChatFontNormal"
local DISABLED_INPUT_FONT = "GameFontDisable"

local lastScanLabel
local priceCountLabel
local clearDatabaseButton
local doNotSellCountLabel
local clearDoNotSellButton
local smartSellCheckbox
local sellWorthCheckbox
local markLabel
local markDropdown
local minProfitLabel
local minProfitInput
local currencyDropdown

local function LastScanText()
  local lastScanTime = AuctionPrices.GetRealmPriceDatabase().lastScan
  if not lastScanTime then
    return AuctionPrices.Text("LAST_SCAN_TIME", AuctionPrices.Text("NEVER"))
  end
  return AuctionPrices.Text("LAST_SCAN_TIME", date("%d-%m-%Y %H:%M", lastScanTime))
end

local function MarkOptionText(mark)
  for _, option in ipairs(MARK_OPTIONS) do
    if option.mark == mark then
      return AuctionPrices.Text(option.textKey)
    end
  end
end

local function CurrencyIconText(option)
  return ("|T%s:%d:%d|t"):format(option.icon, CURRENCY_ICON_SIZE, CURRENCY_ICON_SIZE)
end

local function CurrencyOptionText(currency)
  for _, option in ipairs(CURRENCY_OPTIONS) do
    if option.currency == currency then
      return CurrencyIconText(option)
    end
  end
end

local function SetDropdownEnabled(dropdown, enabled)
  if enabled then
    UIDropDownMenu_EnableDropDown(dropdown)
  else
    UIDropDownMenu_DisableDropDown(dropdown)
  end
end

local function SetSellWorthControlsEnabled(enabled)
  local labelFont = enabled and ENABLED_LABEL_FONT or DISABLED_LABEL_FONT
  markLabel:SetFontObject(labelFont)
  minProfitLabel:SetFontObject(labelFont)
  minProfitInput:SetFontObject(enabled and ENABLED_INPUT_FONT or DISABLED_INPUT_FONT)
  minProfitInput:SetEnabled(enabled)
  if not enabled then
    minProfitInput:ClearFocus()
  end
  SetDropdownEnabled(markDropdown, enabled)
  SetDropdownEnabled(currencyDropdown, enabled)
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
  UIDropDownMenu_SetText(markDropdown, MarkOptionText(sellWorthSettings.mark))
  minProfitInput:SetNumber(sellWorthSettings.minProfit)
  UIDropDownMenu_SetText(currencyDropdown, CurrencyOptionText(sellWorthSettings.minProfitCurrency))
  SetSellWorthControlsEnabled(sellWorthSettings.enabled)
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

local function OnMarkSelected(_, mark)
  AuctionPrices.ChangeSellWorthSetting("mark", mark)
end

local function InitializeMarkDropdown()
  local selectedMark = AuctionPrices.GetSellWorthSettings().mark
  for _, option in ipairs(MARK_OPTIONS) do
    local optionInfo = UIDropDownMenu_CreateInfo()
    optionInfo.text = AuctionPrices.Text(option.textKey)
    optionInfo.arg1 = option.mark
    optionInfo.checked = selectedMark == option.mark
    optionInfo.func = OnMarkSelected
    UIDropDownMenu_AddButton(optionInfo)
  end
end

local function OnCurrencySelected(_, currency)
  AuctionPrices.ChangeSellWorthSetting("minProfitCurrency", currency)
end

local function InitializeCurrencyDropdown()
  local selectedCurrency = AuctionPrices.GetSellWorthSettings().minProfitCurrency
  for _, option in ipairs(CURRENCY_OPTIONS) do
    local optionInfo = UIDropDownMenu_CreateInfo()
    optionInfo.text = CurrencyIconText(option)
    optionInfo.arg1 = option.currency
    optionInfo.checked = selectedCurrency == option.currency
    optionInfo.func = OnCurrencySelected
    UIDropDownMenu_AddButton(optionInfo)
  end
end

local function SaveMinProfitInput(input)
  local minProfit = input:GetNumber()
  if AuctionPrices.GetSellWorthSettings().minProfit ~= minProfit then
    AuctionPrices.ChangeSellWorthSetting("minProfit", minProfit)
  else
    input:SetNumber(minProfit)
  end
end

local function OnMinProfitEscapePressed(input)
  input:SetNumber(AuctionPrices.GetSellWorthSettings().minProfit)
  input:ClearFocus()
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

local function CreateMinProfitInput(parent)
  local input = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  input:SetPoint("LEFT", minProfitLabel, "LEFT", CONTROL_COLUMN_OFFSET + 6, 0)
  input:SetSize(MIN_PROFIT_INPUT_WIDTH, 20)
  input:SetAutoFocus(false)
  input:SetNumeric(true)
  input:SetMaxLetters(MIN_PROFIT_MAX_DIGITS)
  input:SetScript("OnEnterPressed", EditBox_ClearFocus)
  input:SetScript("OnEscapePressed", OnMinProfitEscapePressed)
  input:SetScript("OnEditFocusLost", SaveMinProfitInput)
  return input
end

local function CreateCurrencyDropdown(parent)
  local dropdown = CreateFrame("Frame", "AuctionPricesCurrencyDropdown", parent, "UIDropDownMenuTemplate")
  dropdown:SetPoint("LEFT", minProfitInput, "RIGHT", -8, -2)
  UIDropDownMenu_SetWidth(dropdown, CURRENCY_DROPDOWN_WIDTH)
  UIDropDownMenu_Initialize(dropdown, InitializeCurrencyDropdown)
  return dropdown
end

local function CreateSellWorthSection(parent)
  local sellWorthHeader = CreateText(parent, "GameFontHighlightLarge", AuctionPrices.Text("AUCTION_PROFITABILITY"))
  sellWorthHeader:SetPoint("TOPLEFT", clearDatabaseButton, "BOTTOMLEFT", -SECTION_INDENT, -22)
  local sellWorthDescription = CreateSectionDescription(parent, sellWorthHeader, "BAG_MARKS_AUCTION_OR_VENDOR")

  local enableLabel = CreateText(parent, ENABLED_LABEL_FONT, AuctionPrices.Text("ENABLE"))
  enableLabel:SetPoint("TOPLEFT", sellWorthDescription, "BOTTOMLEFT", SECTION_INDENT, -14)
  sellWorthCheckbox = CreateCheckbox(parent, enableLabel, OnSellWorthCheckboxClicked)

  markLabel = CreateText(parent, ENABLED_LABEL_FONT, AuctionPrices.Text("HOW_TO_MARK"))
  markLabel:SetPoint("TOPLEFT", enableLabel, "BOTTOMLEFT", 0, -20)

  markDropdown = CreateFrame("Frame", "AuctionPricesSellWorthDropdown", parent, "UIDropDownMenuTemplate")
  markDropdown:SetPoint("LEFT", markLabel, "LEFT", CONTROL_COLUMN_OFFSET - 16, -2)
  UIDropDownMenu_SetWidth(markDropdown, 180)
  UIDropDownMenu_Initialize(markDropdown, InitializeMarkDropdown)

  minProfitLabel = CreateText(parent, ENABLED_LABEL_FONT, AuctionPrices.Text("MIN_PROFIT"))
  minProfitLabel:SetPoint("TOPLEFT", markLabel, "BOTTOMLEFT", 0, -24)
  minProfitInput = CreateMinProfitInput(parent)
  currencyDropdown = CreateCurrencyDropdown(parent)
end

local function CreateSmartSellSection(parent)
  local smartSellHeader = CreateText(parent, "GameFontHighlightLarge", AuctionPrices.Text("SMART_SELL"))
  smartSellHeader:SetPoint("TOPLEFT", minProfitLabel, "BOTTOMLEFT", -SECTION_INDENT, -28)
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
