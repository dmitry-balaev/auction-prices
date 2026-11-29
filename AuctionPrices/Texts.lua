AuctionPrices = {}

local TEXTS = {
  SCAN = "Сканировать",
  RECEIVING_LOTS = "Получение лотов...",
  DONT_CLOSE_WHILE_RECEIVING = "Получение лотов с сервера может занимать до одной минуты, не закрывайте окно",
  PROCESSING_LOTS = "Обработка лотов (%d%%)",
  SCAN_AND_SAVE_PRICES = "Просканировать весь аукцион и запомнить цены",
  NEXT_SCAN_WAIT = "Следующее сканирование доступно через %d мин %d сек",
  AUCTION_PRICE = "Цена на аукционе:",
  UNKNOWN = "неизвестно",
  DEFAULTS = "По умолчанию",
  DATABASE = "База данных",
  SAVED_PRICES_COMPARE_VENDOR = "Цены с аукциона, сохранённые при сканировании. По ним аддон сравнивает цены продаж на аукционе с ценами торговца",
  CLEAR_DATABASE = "Очистить базу",
  NOT_FOR_SALE_COUNT = "Предметов в списке не для продажи: %d",
  CLEAR_LIST = "Очистить список",
  STORED_RECORD_COUNT = "Записей в базе: %d",
  LAST_SCAN_TIME = "Последнее сканирование: %s",
  NEVER = "никогда",
  PRICES_ARE_STALE = "С последнего сканирования прошло больше трёх дней. Пожалуйста, обновите базу цен, чтобы увидеть актуальные цены.",
  PRICE_DATABASE_MISSING = "База цен отсутствует. Пожалуйста, выполните сканирование в окне аукциона.",
  AUCTION_PROFITABILITY = "Не прибыльное",
  VENDOR_SALE_ICON = "Помечает иконкой предметы, которые на аукционе стоят примерно столько же, сколько и у торговца. Разница в цене настраивается в зависимости от размера прибыли",
  ENABLE = "Включить",
  PROFIT_IN = "Прибыль в",
  SMART_SELL = "Быстрая продажа",
  POST_PROFITABLE_OR_EXCLUDE = "Вкладка в окне аукциона для выставления предметов, которые прибыльнее продать там, чем торговцу. Можно выбирать предметы не для продажи",
  PROFITABLE_QUEUE = "Прибыльные (очередь на продажу)",
  TOTAL_SALE_VALUE = "Цена продажи всего прибыльного: %s",
  NOT_FOR_SALE = "Не для продажи или не прибыльные",
  LEFT_CLICK_POSTS_ITEM = "лкм — выбрать для продажи",
  RIGHT_CLICK_EXCLUDES_ITEM = "пкм — не продавать",
  RIGHT_CLICK_RETURNS_TO_SALE = "пкм — вернуть в продажу",
  EASIER_TO_SELL_TO_VENDOR = "проще продать торговцу",
  POST = "Выставить",
  CHECKING_PRICES = "Сверка цен",
  POST_CURRENT_LOT = "Выставить текущий лот",
  LOT_BEING_POSTED = "Выставляемый\nлот",
  NO_ITEM = "Нет предмета",
  NO_PROFITABLE_ITEMS = "Отсутствуют прибыльные предметы для продажи",
  PRICE = "Цена: %s",
  DEPOSIT = "Вклад: %s",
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
