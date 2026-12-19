AuctionPrices = {}

local TEXTS = {
  SCAN = "Полное сканирование аукциона",
  RECEIVING_LOTS = "Получение лотов",
  PROCESSING_LOTS = "Обработка лотов (%d%%)",
  SCAN_AND_SAVE_PRICES = "Запомнить цены для всех лотов на аукционе",
  NEXT_SCAN_WAIT = "Следующее сканирование доступно через %d мин %d сек",
  AUCTION_PRICE = "Цена на аукционе:",
  UNKNOWN = "неизвестно",
  DEFAULTS = "По умолчанию",
  DATABASE = "База данных",
  SAVED_PRICES_COMPARE_VENDOR = "Цены с аукциона, сохранённые при сканировании. По ним аддон сравнивает цены продаж на аукционе с ценами торговца",
  CLEAR_DATABASE = "Очистить базу",
  EXCLUDED_FROM_AUCTION_SALE = "Предметы, помеченные не для продажи на аукционе",
  STORED_RECORD_COUNT = "Записей в базе: %d",
  LAST_SCAN_TIME = "Последнее сканирование: %s",
  NEVER = "никогда",
  TODAY = "сегодня",
  DAY_AGO = "%d день назад",
  DAYS_AGO_FEW = "%d дня назад",
  DAYS_AGO_MANY = "%d дней назад",
  PRICES_ARE_STALE = "С последнего сканирования прошло больше трёх дней. Пожалуйста, обновите базу цен, чтобы увидеть актуальные цены.",
  PRICE_DATABASE_MISSING = "База цен отсутствует. Пожалуйста, выполните сканирование в окне аукциона.",
  AUCTION_PROFITABILITY = "Не прибыльное на аукционе",
  VENDOR_SALE_ICON = "Помечает иконкой предметы, которые проще продать торговцу, а также предметы, которые продаются только торговцу",
  UNPROFITABLE_PRICE_DIFFERENCE = "Ниже настраивается разница в цене, при которой предмет считается не прибыльным для продажи на аукционе",
  ENABLE = "Включить",
  PROFIT_IN = "Прибыль в",
  DO_NOT_COUNT_AS_PROFITABLE = "Не считать прибыльным",
  SMART_SELL = "Быстрая продажа",
  POST_PROFITABLE_OR_EXCLUDE = "Новая вкладка в окне аукциона для удобного выставления прибыльных предметов",
  PROFITABLE_QUEUE = "Прибыльные",
  NOT_PROFITABLE = "Не прибыльные",
  NOT_FOR_SALE = "Не для продажи",
  LEFT_CLICK_POSTS_ITEM = "лкм — выбрать для продажи",
  RIGHT_CLICK_EXCLUDES_ITEM = "пкм — не для продажи",
  RIGHT_CLICK_RETURNS_TO_SALE = "пкм — вернуть в продажу",
  POST = "Объявить аукцион",
  POSTING = "Объявление аукциона",
  CHECKING_PRICES = "Обновление цен предметов в сумке",
  LOT_BEING_POSTED = "Выставляемый лот",
  NO_ITEM = "Нет предмета",
  NO_PROFITABLE_ITEMS = "Выберите предмет для продажи",
  TOTAL_PRICE = "Итоговая цена",
  DEPOSIT = "Вклад",
  ITEM_MOVED_POST_AGAIN = "%s не выставлен: предмет переместился в сумке. Нажмите «Выставить» ещё раз",
  NO_PRICE_IN_DATABASE = "%s не выставлен: в базе нет его цены. Просканируйте аукцион",
  NOT_ENOUGH_FOR_DEPOSIT = "%s не выставлен: не хватает денег на вклад %s",
  AUCTION_REJECTED_LOT = "Аукцион не принял %s, лот вернулся в очередь",
  NO_SERVER_REPLY = "Сервер не ответил на выставление %s, лот вернулся в очередь",
}

function AuctionPrices.Text(key, ...)
  local localizedText = TEXTS[key] or key
  if select("#", ...) > 0 then
    return localizedText:format(...)
  end
  return localizedText
end
