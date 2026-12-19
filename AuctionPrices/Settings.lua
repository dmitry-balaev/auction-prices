local DEFAULTS_BY_GROUP = {
  sellWorth = {
    enabled = false,
    priceDifferenceUnderSilver = 30,
    priceDifferenceUnderGold = 15,
    priceDifferenceOverGold = 5,
    ignoreCopperProfit = false,
    ignoreSilverProfit = false,
  },
  smartSell = {
    enabled = false,
  },
}

AuctionPrices.SellWorthSettingsChanged = AuctionPrices.CreateNotifier()
AuctionPrices.SmartSellEnabledChanged = AuctionPrices.CreateNotifier()

local function SettingsGroup(groupName)
  local settings = AUCTION_PRICES_DB.settings[groupName] or {}
  AUCTION_PRICES_DB.settings[groupName] = settings
  return settings
end

local function KeepSmallerProfitIgnored(settings)
  if settings.ignoreSilverProfit then
    settings.ignoreCopperProfit = true
  end
end

function AuctionPrices.InitializeSettings()
  for groupName, defaults in pairs(DEFAULTS_BY_GROUP) do
    local settings = SettingsGroup(groupName)
    for key in pairs(settings) do
      if defaults[key] == nil then
        settings[key] = nil
      end
    end
    for key, defaultValue in pairs(defaults) do
      if settings[key] == nil then
        settings[key] = defaultValue
      end
    end
  end
  KeepSmallerProfitIgnored(SettingsGroup("sellWorth"))
end

function AuctionPrices.ResetSettings()
  for groupName, defaults in pairs(DEFAULTS_BY_GROUP) do
    local settings = SettingsGroup(groupName)
    for key, defaultValue in pairs(defaults) do
      settings[key] = defaultValue
    end
  end
  AuctionPrices.SellWorthSettingsChanged.Notify()
  AuctionPrices.SmartSellEnabledChanged.Notify()
end

function AuctionPrices.GetSellWorthSettings()
  return AUCTION_PRICES_DB.settings.sellWorth
end

function AuctionPrices.GetSmartSellSettings()
  return AUCTION_PRICES_DB.settings.smartSell
end

function AuctionPrices.ChangeSellWorthSetting(key, value)
  local settings = AuctionPrices.GetSellWorthSettings()
  settings[key] = value
  if key == "ignoreCopperProfit" and not value then
    settings.ignoreSilverProfit = false
  else
    KeepSmallerProfitIgnored(settings)
  end
  AuctionPrices.SellWorthSettingsChanged.Notify()
end

function AuctionPrices.SetSmartSellEnabled(enabled)
  AuctionPrices.GetSmartSellSettings().enabled = enabled
  AuctionPrices.SmartSellEnabledChanged.Notify()
end
