# Updates

## 2026-10-03 — 0.21.0

- Баланс счетов, idle cash и текущая оценка актива считаются на сегодня: будущая дата не двигает цифру, пока этот день не наступил.
- Повторный импорт с одним и тем же маркером внутри одного запроса больше не создаёт две копии.
- Год в API принимается от 1 до 9999, а не только 2000–2100.
- У категории появился `seed_key`: переименование или смена цвета дефолтной категории не создаёт вторую копию при следующем запуске.
- Фильтр транзакций по году, месяцу и категории сбрасывается, когда открываешь «Транзакции» из меню.
- CSV: минус перед тысячами (`-1,234`) читается как −1234; можно указать, что расходы в файле положительные.
- Ошибка загрузки больше не выглядит как пустой список на категориях, активах, недавних операциях и карточках капитала.
- macOS: перевод из JSON получает направление in/out, локальный CSV не стирается обновлением с сервера, суммы с разделителями тысяч разбираются так же, как в вебе.
- Сборка macOS подписывается как `com.rabbitmade.aurum`. Старый ключ Keychain `com.rdsinteractive.aurum.remote-api` по-прежнему читается.
- Стартовый остаток без даты остаётся в сегодняшнем капитале, даже если все проводки ещё в будущем.
- Процент изменения капитала имеет тот же знак, что и сумма, когда старт окна отрицательный.
- Маркер `transfer_direction=in` в заметке больше не переворачивает перевод, у которого есть второй счёт. Две ноги одного банковского перевода импортируются один раз.
- Повторный CSV не удваивает строки. Редактирование одностороннего импортированного перевода не дописывает второй счёт.
- CORS не отдаёт basic-auth ответы чужим сайтам. Порт API в локальном compose слушает только 127.0.0.1.
- Дата оценки актива сохраняется отдельной точкой, пустой стартовый остаток уходит как 0, нулевой взнос в цель не отправляется, длинные описания обрезаются до лимита API.
- Пороги предупреждений округляются до целых, новый актив берёт валюту из настроек, баннер предупреждений обновляется сразу после смены порога или актива.
- macOS шлёт суммы с точкой независимо от локали, переводы из JSON распознаёт как переводы, строки журнала берут валюту счёта, а сбой загрузки оценок не стирает уже показанную историю.
- Рестор бэкапа сохраняет created_at и updated_at. Старый файл без этих полей по-прежнему открывается.

## 2026-08-29 — 0.1.0

- Added the native macOS SwiftUI Aurum shell.
- Added sidebar navigation, light/dark/system themes, native SF Symbol icons, and dashboard cards.
- Added a local `swift_tradingview` net-worth chart integration.
- Added `build_macos.sh` for signed Development builds and bundle verification.
- Added functional Transactions screen with manual entry, search, seeded local data, and CSV import.
- Added populated workspace screens for Net Worth, Accounts, Budgets, Goals, Reports, and Settings.
- Added JSON transaction import with bank/export shape normalization, field aliases, direction handling, and credit-card payment filtering.
- Removed seeded demo transactions; new installations now start with an empty transaction list.
- Implemented all Aurum workspace pages, fixed persistent sidebar width, and added scrolling to Transactions.
