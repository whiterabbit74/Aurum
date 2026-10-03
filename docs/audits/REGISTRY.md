# Реестр аудита Aurum

Дата: 2026-10-03. Объект: весь репозиторий на ревизии `602d1db`, не текущий git diff. Код приложения, тесты, миграции, конфиг и `UPDATES.md` этим аудитом не менялись. `PONYTAIL-AUDIT.md` не переписывался и его заметки о чистке кода в дефекты не переносились.

Исправлений нет. Колонка Commit ниже — «no code change», это не коммит с фиксом.

Покрытие шло параллельно: родительский проход и четыре независимых ревьюера (деньги и счета, финансовые сервисы, веб UI/UX, deploy/Alembic/macOS). Critical и High затем оспаривали два других ревьюера, не те, кто находки завёл: `01a101f7-6345-7c90-8f15-24742edcb64c` (net worth, бюджеты, копейки, даты, null notes, PATCH перевода) и `01a10200-56fd-7212-9ef8-3d0e6bb93918` (бэкап, фильтр журнала, залипший счёт, URL экспорта, регулярные, macOS-импорт, удаление счёта, idle cash). Опровергнуть удачные контрпримеры не удалось. Две заявки High снижены до Medium и записаны там.

Счётчик: новых 31, дубликатов 0, переоткрытых 0, проверенных фиксов 0, открытых 31. Продукт без дефектов не объявляется.

## ISSUE-ID | Description | Source | Status | Commit | Verification

| ISSUE-ID | Description | Source | Status | Commit | Verification |
| --- | --- | --- | --- | --- | --- |
| AUDIT-20261003-01 | Экспорт/импорт бэкапа молча обнуляет opening_balance и opening_balance_date | этот аудит, 2026-10-03, `602d1db`, `schemas/backup.py:19-27` | OPEN | no code change | Осмотр схемы, `build_backup`, `restore_backup` и модели. `tests/test_backup.py` поле не задаёт. Челленджер `01a10200` — SURVIVED, Critical. Прогон pytest невозможен: Compose не поднят. |
| AUDIT-20261003-02 | Net worth теряет стартовый остаток и затирает более ранние проводки снимком на min(дату) | этот аудит, `net_worth_service.py:95-128`, `:256-278` | OPEN | no code change | Сверка с `_account_balances` и `AssetAllocationCard.tsx:21`. `test_net_worth.py` opening не покрывает. Челленджер `01a101f7` H1 — SURVIVED, High. |
| AUDIT-20261003-03 | Бюджет родителя не видит траты дочерних категорий | этот аудит, `budget_service.py:76-86` | OPEN | no code change | Сверка с rollup дашборда (`dashboard_service.py:41-68`) и отчётов (`reports_service.py:132`). Челленджер `01a101f7` H2 — SURVIVED, High. |
| AUDIT-20261003-04 | Повторный импорт падает на `notes: null` | этот аудит, `deploy/import_transactions.py:232-234` | OPEN | no code change | Форма пишет `notes: null`; FastAPI 0.141.1 не режет null в ответе. Челленджер `01a101f7` H5 — SURVIVED, High. |
| AUDIT-20261003-05 | Частичный PATCH оставляет перевод, который роняет GET /transactions с 500 | этот аудит, `schemas/transaction.py:50-67`, `routes/transactions.py:200-208` | OPEN | no code change | Валидатор есть только у `TransactionBase`/`TransactionRead`. Челленджер `01a101f7` H6 — SURVIVED, High. Живой HTTP не гонялся. |
| AUDIT-20261003-06 | Журнал счёта-назначения не показывает входящий перевод | этот аудит, `routes/transactions.py:95-97` | OPEN | no code change | Баланс считает обе ноги (`account_service.py:32-35`). Челленджер `01a10200` C2 — SURVIVED, High. |
| AUDIT-20261003-07 | Фильтр счёта на странице транзакций залипает | этот аудит, `TransactionsPage.tsx:50` | OPEN | no code change | Нет key на маршруте `App.tsx:53`, сайдбар ведёт на тот же `/transactions`. Челленджер `01a10200` C3 — SURVIVED, High. Браузер не поднимался. |
| AUDIT-20261003-08 | Экспорт бэкапа игнорирует префикс API продакшена | этот аудит, `api/backup.ts:5` | OPEN | no code change | `deploy.sh:27-44` задаёт `VITE_API_BASE=/moneysjdnfksdjn/api`. Челленджер `01a10200` C4 — SURVIVED, High. Живой хост не вызывался. |
| AUDIT-20261003-09 | Регулярный платёж дублируется, сползает с якоря и может записать односторонний перевод | этот аудит, `recurring_service.py:50-68`, `:146-166` | OPEN | no code change | Кнопка Post не смотрит на `is_due` (`RecurringList.tsx:72-76`). Тестов recurring нет. Челленджер `01a10200` C5 — SURVIVED, High. |
| AUDIT-20261003-10 | macOS JSON-импорт пишет неверный тип и дублирует строки при повторе | этот аудит, `macOSApp/Sources/Aurum/main.swift:1554-1648` | OPEN | no code change | Сверка с `import_transactions.py:133-155` и `bulk` без внешнего id. Челленджер `01a10200` C6 — SURVIVED, High. `swift build` прошёл, сценарий на сервере не исполнялся. |
| AUDIT-20261003-11 | Удаление счёта, участвующего в переводе, портит второй счёт и роняет список | этот аудит, `models/transaction.py:17-22`, `account_service.py:84-89` | OPEN | no code change | Текст подтверждения `i18n.ts:340-341` и `:756-757` не говорит про вторую ногу. Челленджер `01a10200` C7 — SURVIVED, High. |
| AUDIT-20261003-12 | Суммы на экране округляются до целых | этот аудит, `lib/format.ts:11-17` | OPEN | no code change | Челленджер `01a101f7` H3 — дефект есть, severity снижен до Medium: в БД копейки целы. |
| AUDIT-20261003-13 | Календарные даты форм и диапазонов считаются в UTC | этот аудит, `lib/dateRange.ts:10-26`, формы `todayIso` | OPEN | no code change | Челленджер `01a101f7` H4 — дефект есть, severity снижен до Medium: дату в форме видно до сохранения. |
| AUDIT-20261003-14 | Сигнал «залежавшиеся деньги» игнорирует стартовый остаток | этот аудит, `insights_service.py:83-129` | OPEN | no code change | Челленджер `01a10200` C8 — SURVIVED как Medium: это ложноотрицательный алерт, остаток в БД не портится. |
| AUDIT-20261003-15 | Ошибка загрузки денежных экранов выглядит как пустые данные или ноль | этот аудит, `AccountsPage.tsx:14,61-69`, `NetWorthChart.tsx:67,85-87` | OPEN | no code change | `isError` во фронтенде есть только у дашборда и транзакций. Осмотр, браузер не поднимался. |
| AUDIT-20261003-16 | Кредитная карта всегда показывается как долг, подсказка про минус только по-русски | этот аудит, `AccountList.tsx:48,73`, `AccountFormModal.tsx:66-72` | OPEN | no code change | Осмотр UI. Net worth берёт знак как есть. |
| AUDIT-20261003-17 | Расходы без категории входят в «потрачено», но выпадают из кольца | этот аудит, `dashboard_service.py:38,59` | OPEN | no code change | Внутренний join по категории. Осмотр. |
| AUDIT-20261003-18 | Совет сравнивает неполный текущий месяц с полным прошлым | этот аудит, `advice_service.py:118-138` | OPEN | no code change | Оба вызова — календарный месяц через `get_dashboard_summary`. |
| AUDIT-20261003-19 | Ответ создания счёта врёт про баланс, а подпись всегда говорит «от нуля» | этот аудит, `account_service.py:63-69`, `i18n.ts:352,768` | OPEN | no code change | `balance_is_derived` всегда True. Список после refetch считает верно. |
| AUDIT-20261003-20 | Счёт типа other выпадает из капитала и из активов | этот аудит, `net_worth_service.py:5-9,40` | OPEN | no code change | Комментарий явно исключает investment, про other молчит. Уверенность medium. |
| AUDIT-20261003-21 | macOS рисует все суммы как USD | этот аудит, `main.swift:266-268,831` | OPEN | no code change | У счёта есть `currency`, конвертации в продукте нет. Символ врёт, число то же. |
| AUDIT-20261003-22 | macOS теряет локальный CSV при обновлении и затирает бюджеты/цели при частичном сбое | этот аудит, `main.swift:1471-1479,1527-1545` | OPEN | no code change | Осмотр. Живой сервер не вызывался. |
| AUDIT-20261003-23 | nginx принимает тело около 1 МБ, а bulk — до 5000 строк | этот аудит, `nginx.conf:21-27`, `schemas/transaction.py:91` | OPEN | no code change | `client_max_body_size` не задан. Порог 413 на живом импорте не измерялся. |
| AUDIT-20261003-24 | Повторный импорт может перевесить категорию и оборваться после уже закоммиченных пачек | этот аудит, `import_transactions.py:218-220,258-260` | OPEN | no code change | Осмотр скрипта. Прод-дамп не прогонялся. |
| AUDIT-20261003-25 | CSV `1,234` без центов читается как 1.234 | этот аудит, `lib/csv.ts:92-105` | OPEN | no code change | Одинокая запятая всегда десятичная. Пары с обоими разделителями разобраны верно. |
| AUDIT-20261003-26 | Enter в тегах берёт первое вхождение подстроки | этот аудит, `TagInput.tsx:29-32,56-59` | OPEN | no code change | Порядок — порядок API, не близость имени. |
| AUDIT-20261003-27 | Баланс счетов и часть net worth остаются старыми до 30 секунд | этот аудит, `main.tsx:12`, `useTransactions.ts:16-25` | OPEN | no code change | Инвалидации ключа `accounts` после проводки нет. Окно короткое. |
| AUDIT-20261003-28 | Повторный старт вставляет дефолтную категорию, если её переименовали | этот аудит, `db/seed.py:54-76` | OPEN | no code change | Совпадение по паре имя+вид. Уверенность high, ущерб ограничен дублем справочника. |
| AUDIT-20261003-29 | Текст исключения рестора уходит клиенту | этот аудит, `backup_service.py:231-233` | OPEN | no code change | Откат транзакции есть. Утечка текста, не данных. |
| AUDIT-20261003-30 | Подстрока `transfer_direction=in` в произвольных заметках переворачивает знак | этот аудит, `transfer_flow.py` `transfer_delta` | OPEN | no code change | Маркер ищется через `in`, не как отдельное поле. Нужна заметка с этой подстрокой. |
| AUDIT-20261003-31 | Новый счёт сохраняет валюту USD, форма её не шлёт | этот аудит, `schemas/account.py:12`, `AccountFormModal.tsx` | OPEN | no code change | Конвертации курсов в продукте нет. На вебе подпись берётся из настройки. Уверенность medium, что это путает пользователя. |

## Confirmed Critical issues

### AUDIT-20261003-01 — Рестор бэкапа обнуляет стартовый остаток

- **Severity:** Critical
- **Confidence:** high
- **Location:** `web/backend/app/schemas/backup.py:19-27`, `web/backend/app/services/backup_service.py:64`, `web/backend/app/services/backup_service.py:175`, `web/backend/app/models/account.py:27-28`
- **Reproduction:** Создать счёт со стартовым остатком, например 10000, и датой. Скачать бэкап в Настройках и импортировать его обратно. Ответ `status: ok`. На странице счетов остаток этого счёта становится 0, дата стартового остатка пустая. Net worth и алерты пересчитываются уже от нуля. Проводки при этом на месте, поэтому расхождение выглядит как «деньги пропали», а не как битый файл.
- **Evidence:** `AccountBackup` содержит только `id`, `name`, `type`, `currency`, `color`, `is_archived`. `build_backup` делает `AccountBackup.model_validate(row)` без `extra`, лишние поля ORM отбрасываются. Рестор вставляет `Account(**row.model_dump())`. В модели `opening_balance` по умолчанию 0, `opening_balance_date` — NULL. `tests/test_backup.py` стартовый остаток не задаёт и не проверяет, поэтому зелёный roundtrip этот путь не ловит.
- **Challenge:** отдельный ревьюер `01a10200-56fd-7212-9ef8-3d0e6bb93918`, вердикт SURVIVED. Он проверил, что другого поля в payload нет и что `model_validate` поля не сохраняет. Это не тот проход, который находку завёл.
- **Proposed fix:** добавить `opening_balance` и `opening_balance_date` в `AccountBackup` (со значениями по умолчанию, чтобы старый файл без полей по-прежнему открывался). Покрыть roundtrip тестом, где остаток ненулевой.

## Confirmed High issues

### AUDIT-20261003-02 — Net worth расходится со страницей счетов

- **Severity:** High
- **Confidence:** high
- **Location:** `web/backend/app/services/net_worth_service.py:95-128`, `web/backend/app/services/net_worth_service.py:80-91`, `web/backend/app/services/net_worth_service.py:256-278`, `web/frontend/src/components/networth/AssetAllocationCard.tsx:21`
- **Reproduction:**
  1. Капитальный счёт (checking, savings, cash или credit_card) со стартовым остатком не 0 и пустой датой, без проводок. Страница счетов показывает остаток. Net worth показывает 0: список событий пуст, `current` и `cash_today` берутся как 0.
  2. Два счёта с разными датами стартового остатка. Вся сумма открытий вешается на самую раннюю дату, а не на дату каждого счёта.
  3. Проводка раньше этой минимальной даты. `_daily_series` подставляет снимок целиком, а не прибавляет дельту. В день снимка более ранняя проводка из графика и из `current` исчезает, если после снимка проводок нет.
  4. Проводка или оценка актива датой в будущем. Заголовок графика обрезан сегодняшним днём, а `cash_today` и итог разбивки берут последнее событие, в том числе будущее. Карточка распределения суммирует `breakdown` и поэтому не сходится с большой цифрой графика.
- **Evidence:** `_account_balances` всегда кладёт `opening_balance` в баланс (`account_service.py:25-26`). В `_cash_cumulative_events` событие открытия пишется только если сумма открытий истинна и хотя бы одна дата не NULL; тогда в событие попадает вся сумма на `min` дат. Комментарий на строке 267 говорит, что последний cash event — это сегодняшний итог. Это верно только если последнее событие не в будущем. `test_net_worth.py` проверяет расход по кредитке и opening не покрывает. Исключение investment из `CAPITAL_ACCOUNT_TYPES` осознанное (`net_worth_service.py:36-39`), в этот дефект не входит.
- **Challenge:** ревьюер `01a101f7-6345-7c90-8f15-24742edcb64c` (H1) — SURVIVED, High не снижать. Контрдовод «дата в форме обязательна» ложный: форма шлёт `opening_balance_date || null`.
- **Proposed fix:** на каждый счёт отдельная дельта открытия в его дату или в начало ряда, если даты нет. Ряд копить дельтами, не затирать снимком. `cash_today` и разбивку брать из ряда на сегодня, будущие оценки в заголовок не включать.

### AUDIT-20261003-03 — Бюджет родительской категории не видит траты детей

- **Severity:** High
- **Confidence:** high
- **Location:** `web/backend/app/services/budget_service.py:76-86`, `web/frontend/src/components/budget/BudgetFormModal.tsx:30-32`, `web/backend/app/services/advice_service.py:37-48`
- **Reproduction:** Создать категорию «Еда» и дочернюю «Продукты». Поставить месячный бюджет на «Еду». Записать расход на «Продукты». Дашборд и отчёт показывают трату внутри «Еды». Страница бюджета показывает 0 потрачено и не зажигает превышение. Совет может назвать «Продукты» категорией без бюджета, хотя родитель уже закрыт лимитом.
- **Evidence:** `get_budget_status` суммирует `Transaction.category_id`, равный id бюджета. Дашборд (`dashboard_service.py:41-68`) и отчёты (`reports_service.py:132-148`) сворачивают ребёнка через `coalesce(parent_id, id)`. Фильтр списка транзакций детей тоже включает (`transactions.py:98-104`). Форма бюджета предлагает все расходные категории, включая родителей. Импорт создаёт пару parent+child и пишет строку на detailed-категорию. Уникальность бюджета — один на `category_id`. Тест `spent == 0` в `test_budgets.py` — это другой месяц, не отсутствие rollup.
- **Challenge:** ревьюер `01a101f7` (H2) — SURVIVED, High.
- **Proposed fix:** в расчёт бюджета включать id детей так же, как дашборд. Если бюджет есть и у родителя, и у ребёнка, не считать одну трату дважды. В совете не помечать ребёнка как «без бюджета», если покрыт родитель.

### AUDIT-20261003-04 — Импорт падает, как только у любой проводки notes = null

- **Severity:** High
- **Confidence:** high
- **Location:** `web/deploy/import_transactions.py:232-234`
- **Reproduction:** Создать проводку в веб-форме и оставить заметку пустой. Форма отправляет `notes: null`, колонка это допускает, ответ API содержит `"notes": null` (`response_model_exclude_none` нигде не включён, у FastAPI 0.141.1 `exclude_none` по умолчанию false). Следующий запуск `import_transactions.py`, в том числе с `--replace`, на первой такой строке делает `None.startswith` и падает с `AttributeError` до удаления и до создания новых строк. Повторный импорт банка становится невозможным.
- **Evidence:** `notes = item.get("notes", "")` возвращает `None`, если ключ есть и значение null. Дальше `notes.startswith("[import:")`.
- **Challenge:** ревьюер `01a101f7` (H5) — SURVIVED, High.
- **Proposed fix:** `notes = item.get("notes") or ""` до любого метода строки.

### AUDIT-20261003-05 — Частичный PATCH перевода роняет весь список проводок

- **Severity:** High
- **Confidence:** high
- **Location:** `web/backend/app/schemas/transaction.py:31-42`, `web/backend/app/schemas/transaction.py:50-67`, `web/backend/app/api/routes/transactions.py:190-212`, `web/deploy/import_transactions.py:254-257`
- **Reproduction:** Импорт чинит уже существующую строку PATCH-ем только `type` и `category_id`. Если старая строка была переводом, `transfer_account_id` остаётся. `TransactionUpdate` валидатора типа не имеет, `update_transaction` делает commit до сериализации ответа. Следующий `GET /transactions` собирает `TransactionRead`, наследник `TransactionBase`. Валидатор отвергает не-перевод с заполненным `transfer_account_id` и перевод без назначения и без маркера `transfer_direction=`. Для FastAPI 0.141.1 это `ResponseValidationError`, обработчика нет, клиент получает 500. Ломается любая страница, которая читает список, включая недавние операции дашборда. Обычная форма транзакции шлёт полный payload и сама так строку не портит.
- **Evidence:** челленджер проверил на Pydantic 2.10.4: `TransactionPage` с такой строкой даёт `ValidationError`. Тесты закрывают POST, не PATCH.
- **Challenge:** ревьюер `01a101f7` (H6) — SURVIVED, High.
- **Proposed fix:** те же инварианты, что у `TransactionBase`, проверять на эффективном состоянии после PATCH и до commit. Импортный ремонт должен при смене типа сбрасывать `transfer_account_id` или не менять тип перевода частичным телом. Ответ списка не должен быть единственной проверкой.

### AUDIT-20261003-06 — У счёта-назначения журнал не сходится с балансом

- **Severity:** High
- **Confidence:** high
- **Location:** `web/backend/app/api/routes/transactions.py:95-97`, `web/backend/app/services/account_service.py:32-35`, `web/frontend/src/components/accounts/AccountList.tsx:57`, `web/frontend/src/pages/TransactionsPage.tsx:97`
- **Reproduction:** Перевод со счёта A на счёт B одной строкой (`account_id` = A, `transfer_account_id` = B). Баланс B увеличивается. Клик по B открывает `/transactions?account_id=B`. Список фильтрует только `Transaction.account_id == B`. Входящего перевода в журнале нет, сумма строк не равна балансу.
- **Evidence:** `or_` в этом обработчике используется для поиска, не для второй ноги. Клиент сам ноги не склеивает.
- **Challenge:** ревьюер `01a10200` (C2) — SURVIVED, High.
- **Proposed fix:** при фильтре по счёту включать строки, где `account_id` или `transfer_account_id` равен выбранному, и в UI показывать направление.

### AUDIT-20261003-07 — Фильтр счёта на странице транзакций залипает

- **Severity:** High
- **Confidence:** high
- **Location:** `web/frontend/src/pages/TransactionsPage.tsx:50`, `web/frontend/src/pages/TransactionsPage.tsx:97`, `web/frontend/src/App.tsx:53`, `web/frontend/src/lib/navigation.ts:31`, `web/frontend/src/components/layout/Sidebar.tsx:46-48`
- **Reproduction:** Открыть счёт A из списка счетов. Страница монтируется с `account_id` A. Не уходя с маршрута `/transactions`, открыть счёт B или пункт «Транзакции» в сайдбаре (ссылка без query). Компонент не размонтируется: у `Route` нет `key`, инициализатор `useState` второй раз не выполняется, сеттера у `accountId` нет. Эффекты на строках 59, 67 и 104 этот параметр не перечитывают. Список остаётся журналом A, чипа счёта на странице нет. Пользователь правит или смотрит не тот счёт.
- **Evidence:** год и месяц из query тоже снимаются один раз, но у них есть сеттеры и видимый переключатель. У счёта нет ни того, ни другого.
- **Challenge:** ревьюер `01a10200` (C3) — SURVIVED, High. Браузер в этой среде не поднимался; вывод сделан по контракту React Router для того же маршрута.
- **Proposed fix:** читать `account_id` из `searchParams` в рендере или синхронизировать эффектом. Показать чип и дать его сбросить.

### AUDIT-20261003-08 — Кнопка экспорта бэкапа на проде бьёт мимо API

- **Severity:** High
- **Confidence:** high
- **Location:** `web/frontend/src/api/backup.ts:5`, `web/frontend/src/api/client.ts:1-12`, `web/deploy/deploy.sh:27-44`, `web/frontend/nginx.conf:21-23`
- **Reproduction:** Сборка деплоя по умолчанию задаёт `VITE_BASE_PATH=/moneysjdnfksdjn/` и `VITE_API_BASE=/moneysjdnfksdjn/api`. Импорт бэкапа идёт через `api.post` и этот префикс. Экспорт делает `fetch("/api/backup/export")` от корня сайта. На `https://mktorder.com` это не путь приложения (`/moneysjdnfksdjn/api`, как в `web/docs/server-operations.md`). Кнопка получает не-200 и показывает ошибку экспорта. Локальный default `VITE_API_BASE=/api` с путём совпадает, поэтому баг виден именно на префиксе продакшена. `BrowserRouter basename` на абсолютный `fetch` не влияет.
- **Evidence:** в контейнерном `nginx.conf` есть только `location /api/`, rewrite внешнего префикса нет.
- **Challenge:** ревьюер `01a10200` (C4) — SURVIVED, High. Живой URL не запрашивался.
- **Proposed fix:** экспортировать через тот же `API_BASE`, что и остальные вызовы.

### AUDIT-20261003-09 — Регулярный платёж можно провести дважды, и день якоря сползает

- **Severity:** High
- **Confidence:** high
- **Location:** `web/backend/app/services/recurring_service.py:50-68`, `web/backend/app/services/recurring_service.py:146-166`, `web/backend/app/models/recurring.py:39-41`, `web/frontend/src/components/recurring/RecurringList.tsx:72-76`
- **Reproduction:**
  1. Ежемесячный шаблон с якорём 31 января. После первой проводки следующая дата считается от `last_posted_date`, не от `anchor_date`. 31 января даёт 28 февраля, март уже навсегда 28-е. Комментарий модели обещает, что якорь хранит день месяца.
  2. Кнопка «провести» видна и когда платёж не due. `post_recurring` не проверяет `is_active` и `is_due`, не берёт блокировку строки и всегда вставляет `Transaction` датой сегодня. Второй клик в тот же день создаёт вторую проводку на ту же сумму. `last_posted_date` снова сегодня, период вперёд не перескакивает. Кнопки глушатся только пока мутация в полёте, поэтому двойной клик до ререндера и повтор после успеха оба пишут деньги.
  3. Если назначение перевода уже удалено и `transfer_account_id` стал NULL, проведение пишет перевод мимо `TransactionCreate`. Деньги списываются с источника и никуда не приходят. Список проводок после этого попадает в AUDIT-20261003-05 и AUDIT-20261003-11.
- **Evidence:** тестов на recurring в репозитории нет.
- **Challenge:** ревьюер `01a10200` (C5) — SURVIVED, High.
- **Proposed fix:** следующую дату считать от дня `anchor_date`, зажимая его в длину месяца, а не от уже сдвинутого дня. `post_recurring` проводить только активный и due шаблон, один раз на дату, под блокировкой строки. Не вставлять перевод без назначения или маркера.

### AUDIT-20261003-10 — macOS-импорт JSON расходится с серверным импортом и дублирует строки

- **Severity:** High
- **Confidence:** high
- **Location:** `macOSApp/Sources/Aurum/main.swift:1554-1574`, `macOSApp/Sources/Aurum/main.swift:1626-1648`, `web/deploy/import_transactions.py:133-155`, `web/backend/app/api/routes/transactions.py:169-187`
- **Reproduction:** Файл банка, в котором есть `normalized_amount` > 0 и нет поля типа. Серверный `import_transactions.py` считает это доходом. macOS (`JSONImporter.normalize`) считает доходом только типы credit/income/refund/inflow/deposit или отрицательную сумму без типа. Положительная нормализованная сумма без типа уходит на сервер как расход. Перевод и платёж кредитной карты на Mac становятся расходом или отбрасываются (строка 1632; self-test на строке 28 фиксирует отбрасывание карты). Серверный скрипт оставляет исходящий карточный платёж переводом. Если имена счетов совпали с сервером, `importJSONAndSync` делает `bulkCreate`. В `notes` кладётся весь исходный JSON, не маркер `[import:id]`. Уникального внешнего id нет. Второй импорт того же файла создаёт вторую пачку строк.
- **Evidence:** отрицательная сумма без направления как доход — это общий self-test Mac и сырая ветка Python. Сама по себе эта договорённость багом не считается. Баг — расхождение с веткой `normalized_amount` и отсутствие идемпотентности. `swift build` этого дерева завершился с кодом 0. Сценарий против живого API не исполнялся.
- **Challenge:** ревьюер `01a10200` (C6) — SURVIVED, High.
- **Proposed fix:** на Mac использовать те же правила типа и маркера `[import:…]`, что серверный импортёр, и не создавать строку, если маркер уже есть. Либо не синкать JSON, пока правила не совпадут.

### AUDIT-20261003-11 — Удаление счёта ломает перевод на другом счёте

- **Severity:** High
- **Confidence:** high
- **Location:** `web/backend/app/models/transaction.py:17-22`, `web/backend/app/services/account_service.py:84-89`, `web/backend/app/schemas/transaction.py:35-36`, `web/frontend/src/lib/i18n.ts:340-341`, `web/frontend/src/lib/i18n.ts:756-757`
- **Reproduction:** Есть ручной перевод A → B без маркера `transfer_direction=` в заметках.
  1. Удалить B. `transfer_account_id` становится NULL (`ON DELETE SET NULL`), строка остаётся `type=transfer`. Баланс A по-прежнему уменьшается, B уже не получает сумму: деньги исчезают из обоих остатков. `GET /transactions` валидирует `TransactionRead` и отвечает 500, список в вебе не открывается.
  2. Удалить A. Строка перевода удаляется каскадом (`account_id ON DELETE CASCADE`). Баланс B теряет входящую половину. Подтверждение в UI говорит только, что удалятся все транзакции этого счёта, и предлагает архив. Проверки «есть переводы» перед удалением нет.
- **Evidence:** `delete_account` удаляет строку счёта и коммитит. Отдельного запрета нет.
- **Challenge:** ревьюер `01a10200` (C7) — SURVIVED, High.
- **Proposed fix:** не удалять счёт, пока на него ссылаются переводы, либо при удалении назначения отклонять операцию. В тексте подтверждения прямо сказать, что у перевода пропадёт вторая нога. Сломанную уже существующую строку не отдавать 500-кой всего списка.

## Confirmed Medium issues

### AUDIT-20261003-12 — На экране суммы без копеек

- **Severity:** Medium
- **Confidence:** high
- **Location:** `web/frontend/src/lib/format.ts:11-17`, `web/frontend/src/lib/format.ts:20-23`
- **Reproduction:** Проводка 1.40 отображается как 1, 1.60 как 2, 0.40 как 0. `formatSignedCurrency` ставит знак до округления, поэтому −0.40 может выглядеть как 0 без минуса. В базе `Numeric(14, 2)`, поле ввода с `step="0.01"`. В `UPDATES.md` решения «показывать только целые» нет.
- **Evidence:** `maximumFractionDigits: 0` — единственная настройка дроби. Другого форматтера валюты во фронтенде нет.
- **Challenge:** ревьюер `01a101f7` (H3) подтвердил дефект и снизил с High: хранимые деньги не портятся, это только подписи.
- **Proposed fix:** показывать 2 знака после запятой, как хранит API.

### AUDIT-20261003-13 — Дата новой проводки и пресет «5 лет» считаются по UTC

- **Severity:** Medium
- **Confidence:** high
- **Location:** `web/frontend/src/lib/dateRange.ts:10-26`, `web/frontend/src/components/transactions/TransactionFormModal.tsx:19-32`, `web/frontend/src/components/recurring/RecurringFormModal.tsx:18-31`, `web/frontend/src/components/networth/AssetFormModal.tsx:19-27`, `web/frontend/src/components/goals/GoalContributionModal.tsx:15-30`
- **Reproduction:** В Москве 1 октября в 01:00 `toISOString().slice(0, 10)` даёт 30 сентября. Новая проводка, якорь регулярного платежа, дата оценки и взнос в цель получают вчера, если дату не поправить. Дашборд и бюджет при этом выбирают месяц локальными `getFullYear`/`getMonth`, поэтому сохранённая строка попадает в сентябрь. `EMPTY_FORM` считается один раз при загрузке модуля: вкладка, открытая через полночь, продолжает предлагать вчерашнюю дату даже в UTC. Пресет `5y` строит локальную полночь первого числа и снова переводит её в UTC, поэтому восточнее UTC начало диапазона — предыдущий день. Кэшфлоу группирует по месяцам, и на краю появляется урезанный месяц. Пресеты `all` и custom собраны строками и не задеты.
- **Evidence:** локальные компоненты даты уже есть в разборе CSV и в переключателе года дашборда, но не в этих хелперах. Реверт `99ef684` касался серверных «сегодня» для метрик, не этих полей формы.
- **Challenge:** ревьюер `01a101f7` (H4) — дефект подтверждён, до Medium: дату в форме видно до сохранения, сдвиг диапазона — один день.
- **Proposed fix:** собирать `YYYY-MM-DD` из локальных геттеров и заново вычислять «сегодня» при открытии формы, не при импорте модуля.

### AUDIT-20261003-14 — «Праздные» деньги не видят стартовый остаток

- **Severity:** Medium
- **Confidence:** high
- **Location:** `web/backend/app/services/insights_service.py:83-129`
- **Reproduction:** Счёт checking/savings/cash со стартовым остатком выше порога (по умолчанию 5000) и без проводок. Страница счетов показывает остаток. Алерт простаивающих денег его не считает: словарь балансов начинается с 0, `opening_balance` не прибавляется. Комментарий на строках 98-100 обещает ту же формулу, что у `_account_balances`.
- **Evidence:** тест idle cash создаёт доходную проводку, а не стартовый остаток.
- **Challenge:** ревьюер `01a10200` (C8) — не High. Это пропущенный сигнал, не испорченный остаток.
- **Proposed fix:** начинать с `opening_balance`. Датой последней активности брать максимум из проводок и даты открытия, чтобы новый счёт не становился «праздным» в тот же день.

### AUDIT-20261003-15 — Сбой загрузки выглядит как «денег нет»

- **Severity:** Medium
- **Confidence:** high
- **Location:** `web/frontend/src/pages/AccountsPage.tsx:14`, `web/frontend/src/pages/AccountsPage.tsx:61-69`, `web/frontend/src/components/accounts/AccountList.tsx:26-27`, `web/frontend/src/components/networth/NetWorthChart.tsx:67`, `web/frontend/src/components/networth/NetWorthChart.tsx:85-87`, `web/frontend/src/pages/AdvicePage.tsx:50-62`, `web/frontend/src/pages/BudgetPage.tsx:24`
- **Reproduction:** Запрос счетов падает. `AccountsPage` читает только `isLoading` и передаёт `accounts ?? []`. Пользователь видит «счетов ещё нет», рядом с кнопкой создания. Net worth при ошибке показывает `formatCurrency(0)` и «нет данных графика». Советы и бюджет точно так же показывают пустое состояние. Поиск `isError` по `web/frontend/src` находит только `DashboardPage.tsx` и `TransactionsPage.tsx`. Дашборд баннер ошибки рисует, но карточки всё равно подставляют 0.
- **Evidence:** это не порча БД. Опасно тем, что после неудачного рестора или 500 (см. AUDIT-20261003-05 и AUDIT-20261003-11) экран неотличим от пустой базы.
- **Proposed fix:** на денежных страницах ветка `isError` с текстом ошибки и без подстановки нуля или пустого списка.

### AUDIT-20261003-16 — Кредитная карта в списке всегда «долг»

- **Severity:** Medium
- **Confidence:** high
- **Location:** `web/frontend/src/components/accounts/AccountList.tsx:48-73`, `web/frontend/src/components/accounts/AccountFormModal.tsx:66-72`
- **Reproduction:** Карта с положительным балансом (переплата или остаток, введённый без минуса) показывается как `Math.abs` плюс подпись «долг». Красный цвет включается только при балансе < 0. Net worth прибавляет знак как есть, поэтому список и капитал расходятся. Единственная подсказка «для кредитной карты укажите долг со знаком минус» и подписи «Стартовый остаток» / «Дата стартового остатка» зашиты по-русски и не проходят через i18n. В английской локали пользователь этой подсказки не читает.
- **Evidence:** группы категорий на странице транзакций тоже зашиты: `TransactionsPage.tsx:83-84` («Расходы» / «Доходы») при том, что остальной экран переведён.
- **Proposed fix:** для карты показывать знак, слово «долг» только при отрицательном балансе. Подписи формы вынести в словари ru/en.

### AUDIT-20261003-17 — Расход без категории есть в сумме и нет в кольце

- **Severity:** Medium
- **Confidence:** high
- **Location:** `web/backend/app/services/dashboard_service.py:38`, `web/backend/app/services/dashboard_service.py:51-65`
- **Reproduction:** Расход с `category_id = null` входит в карточку «потрачено» и в знаменатель процентов. Кольцо строится внутренним join к `categories`, поэтому эта сумма в долях не появляется и проценты не складываются в 100.
- **Evidence:** `spent` — сумма всех `EXPENSE` за месяц, без фильтра категории (`dashboard_service.py:38`). Доли считаются от этого `spent` (`_percent`). Выборка кольца делает `.join(Category, Category.id == Transaction.category_id)` (`dashboard_service.py:59`), поэтому строка без категории в группировку не попадает.
- **Proposed fix:** отдельная доля «без категории» или вычитать такие суммы из знаменателя кольца и показывать их рядом.

### AUDIT-20261003-18 — Совет о норме сбережений сравнивает неравные месяцы

- **Severity:** Medium
- **Confidence:** high
- **Location:** `web/backend/app/services/advice_service.py:118-138`
- **Reproduction:** 3-го числа совет сравнивает норму сбережений текущего календарного месяца с полным прошлым. Запрос не обрезается по сегодняшнему дню, но в текущем месяце ещё нет проводок за оставшиеся дни, поэтому норма выглядит упавшей или выросшей раньше времени.
- **Evidence:** `_savings_rate_trend_advice` вызывает `get_dashboard_summary` для `(year, month)` и для предыдущего месяца (`advice_service.py:121-123`). Границы месяца — первое и последнее число, не «по сегодня». Порог `SAVINGS_RATE_TREND_THRESHOLD_POINTS` применяется к разнице этих двух полных окон.
- **Proposed fix:** сравнивать только закрытые месяцы или нормировать оба периода на число прошедших дней.

### AUDIT-20261003-19 — Создание счёта отвечает балансом 0, подпись всегда «от нуля»

- **Severity:** Medium
- **Confidence:** high
- **Location:** `web/backend/app/services/account_service.py:63-69`, `web/frontend/src/lib/i18n.ts:352`, `web/frontend/src/lib/i18n.ts:768`, `web/frontend/src/components/accounts/AccountList.tsx:105`
- **Reproduction:** `POST /accounts` со стартовым остатком 10000 возвращает `balance: 0`. Комментарий в коде говорит «проводок ещё нет». Список после инвалидации считает верно, поэтому веб на мгновение скрывает ложь ответа. Подпись `account.balanceDerived` показывается, потому что `balance_is_derived` всегда True: «расчёт от нулевого остатка; банковский остаток не импортирован». Это неверно, если стартовый остаток задан, и подталкивает ввести его ещё раз проводкой.
- **Evidence:** `create_account` заканчивается `_to_read(account, Decimal("0"))` (`account_service.py:69`), хотя `_account_balances` прибавил бы `opening_balance`. `_to_read` всегда ставит `balance_is_derived=True` (строка 50). Подпись в `AccountList.tsx:105` включается, если такой флаг есть хотя бы у одного счёта в группе.
- **Proposed fix:** в ответе создания возвращать баланс из `_account_balances`. Подпись показывать только если стартовый остаток действительно 0 и проводок нет.

### AUDIT-20261003-20 — Тип счёта other пропадает из капитала

- **Severity:** Medium
- **Confidence:** medium
- **Location:** `web/backend/app/services/net_worth_service.py:5-9`, `web/backend/app/services/net_worth_service.py:40`
- **Reproduction:** Перевод с checking на счёт типа `other`. Деньги остаются на `other` и видны в его балансе. В набор капитала входят только checking, savings, cash и credit_card. `other` не актив с оценкой. Сумма net worth уменьшается на сумму перевода.
- **Evidence:** исключение investment описано специально, чтобы не посчитать holdings дважды. Для `other` такой оговорки нет. Если `other` задуман как «не деньги», это не баг. Уверенность поэтому medium.
- **Proposed fix:** либо включить `other` в капитал, либо в форме прямо сказать, что этот тип в капитал не входит.

### AUDIT-20261003-21 — macOS форматирует журнал как USD

- **Severity:** Medium
- **Confidence:** high
- **Location:** `macOSApp/Sources/Aurum/main.swift:266-268`, `macOSApp/Sources/Aurum/main.swift:278`, `macOSApp/Sources/Aurum/main.swift:831`, и те же `.currency(code: "USD")` на строках 846, 889, 987, 1025, 1041, 1097
- **Reproduction:** Валюта настройки RUB. Веб ставит символ рубля на те же числа (конвертации курсов в продукте нет, это подпись). Mac показывает $. Число то же, символ нет. Поле `Account.currency` клиент для форматирования не читает.
- **Evidence:** перечисленные вызовы — `.currency(code: "USD")` и `money()` на строке 831, которая тоже форматирует как USD. Модель ответа счетов на Mac поле валюты содержит, в эти подписи оно не передаётся.
- **Proposed fix:** брать код валюты из настройки приложения, не зашивать USD. Курсы не выдумывать.

### AUDIT-20261003-22 — macOS подменяет удачный снимок пустым при частичном сбое

- **Severity:** Medium
- **Confidence:** high
- **Location:** `macOSApp/Sources/Aurum/main.swift:1460-1489`, `macOSApp/Sources/Aurum/main.swift:1527-1545`
- **Reproduction:** `importCSV` дописывает строки только в память. Надписи говорят «локально» и не говорят, что следующий `refreshRemote` заменяет массив `transactions` ответом сервера. CSV при этом на сервер не уходит. Если счета и транзакции с сервера прочитались, а `budgetStatus()` или `goals()` бросили ошибку, `try?` подставляет `[]` и затирает прошлый удачный список. Активы при той же ошибке предыдущее значение сохраняют. CLI-импорт с `try?` может завершиться нулём, ничего не записав.
- **Evidence:** `refreshRemote` присваивает `budgets = (try? await client.budgetStatus()) ?? []` и то же для `goals` (`main.swift:1471-1478`). `assets` использует `?? assets`, то есть прошлое значение. `transactions` присваивается только внутри успешного `try` и при ошибке всего обновления не затирается; CSV, который ещё не ушёл на сервер, после успешного обновления заменяется серверным списком.
- **Proposed fix:** не заменять бюджеты и цели пустым массивом при ошибке запроса. Перед обновлением предупреждать, что несинхронизированный CSV будет отброшен.

### AUDIT-20261003-23 — Крупный импорт упирается в лимит тела nginx

- **Severity:** Medium
- **Confidence:** medium
- **Location:** `web/frontend/nginx.conf:21-27`, `web/backend/app/schemas/transaction.py:91`, `macOSApp/Sources/Aurum/main.swift:1281`
- **Reproduction:** Схема bulk принимает до 5000 строк. В `nginx.conf` нет `client_max_body_size`, у nginx это около 1 МБ. Большой JSON получает 413 ещё до FastAPI. macOS любой не-2xx показывает как ошибку авторизации.
- **Evidence:** конкретный файл, который стабильно больше 1 МБ, в этом прогоне не измерялся. Уверенность medium.
- **Proposed fix:** поднять лимит под заявленные 5000 строк и на Mac показывать статус HTTP, а не всегда «нужна авторизация».

### AUDIT-20261003-24 — Повторный импорт перевешивает уже существующую категорию

- **Severity:** Medium
- **Confidence:** medium
- **Location:** `web/deploy/import_transactions.py:211-220`, `web/deploy/import_transactions.py:258-260`
- **Reproduction:** Категория с тем же именем уже есть, в том числе дефолтная. Если у новой строки задан другой `parent_id`, скрипт делает PATCH `parent_id`. Если у категории уже есть дети, API отвечает 400, процесс выходит, а предыдущие пачки bulk уже закоммичены по 500 строк.
- **Evidence:** прод-дамп здесь не прогонялся. Уверенность medium, что такой конфликт на реальном файле частый.
- **Proposed fix:** не менять родителя существующей категории вслепую. Останов после 400 не должен оставлять частично импортированный файл без явного отчёта, какие пачки уже записаны.

### AUDIT-20261003-25 — Одинокая запятая в CSV всегда десятичная

- **Severity:** Medium
- **Confidence:** high
- **Location:** `web/frontend/src/lib/csv.ts:92-105`, вызов `parseAmount` в `web/frontend/src/pages/CsvImportPage.tsx:94`
- **Reproduction:** Строка США `1,234` без центов становится 1.234 и уходит как 1.23. `1.234,56`, `1,234.56` и `1 234,56` разбираются верно: правило «последний из двух разделителей — десятичный» для пары символов работает. Ломается только тысячи без дробной части.
- **Evidence:** при одной запятой `parseAmount` делает `value.replace(",", ".")` (`csv.ts:100-101`) и не смотрит, три ли цифры после неё. `CsvImportPage.tsx:94` передаёт результат в сумму импорта.
- **Proposed fix:** если запятая одна и после неё ровно три цифры, считать её разделителем тысяч. То же для одинокой точки.

### AUDIT-20261003-26 — Enter в тегах выбирает не то имя

- **Severity:** Medium
- **Confidence:** high
- **Location:** `web/frontend/src/components/transactions/TagInput.tsx:29-32`, `web/frontend/src/components/transactions/TagInput.tsx:56-59`
- **Reproduction:** Подсказки — первые 8 тегов, в чьё имя входит введённая подстрока, в порядке ответа API. Enter берёт `suggestions[0]`, не точное и не самое короткое совпадение. Запрос `ent` может прикрепить `Current`, если он в списке раньше `Rent`. Точное совпадение используется только когда подсказок нет и тег создаётся.
- **Evidence:** фильтр — `tag.name.toLowerCase().includes(...)` и `.slice(0, 8)` без сортировки (`TagInput.tsx:29-32`). `handleKeyDown` на Enter вызывает `addTag(suggestions[0])`, если массив не пуст (`TagInput.tsx:57-59`). `exactMatch` в этой ветке не читается.
- **Proposed fix:** при точном совпадении брать его; иначе сортировать по началу строки, затем по длине имени.

### AUDIT-20261003-27 — Баланс счетов отстаёт до 30 секунд

- **Severity:** Medium
- **Confidence:** high
- **Location:** `web/frontend/src/main.tsx:9-15`, `web/frontend/src/hooks/useTransactions.ts:16-25`, `web/frontend/src/hooks/useRecurring.ts:16-25`, `web/frontend/src/hooks/useAccounts.ts:13`, `web/frontend/src/hooks/useAccounts.ts:22`
- **Reproduction:** `staleTime` запросов — 30 секунд. Создание и правка проводки и проведение регулярного платежа инвалидируют транзакции, дашборд, net worth, отчёты, бюджеты, алерты, советы и кэшфлоу. Ключ `accounts` не инвалидируется. Правка стартового остатка инвалидирует счета и не инвалидирует `net-worth-summary`. Пользователь, который только что смотрел счета, до 30 секунд видит старый баланс. Это не вечное расхождение: по истечении staleTime запрос уходит снова.
- **Evidence:** `QueryClient` задаёт `staleTime: 30_000` (`main.tsx:12`). Списки инвалидации в `useTransactions` и `useRecurring` ключа `accounts` не содержат. `useUpdateAccount` на успехе инвалидирует только `accounts` (строка 22). Удаление счёта net worth инвалидирует, правка стартового остатка — нет.
- **Proposed fix:** после проводки инвалидировать `accounts`. После смены стартового остатка и оценки актива инвалидировать net worth и историю оценок.

## Lower-confidence findings

### AUDIT-20261003-28 — Переименованная дефолтная категория появляется снова при старте

- **Severity:** Low
- **Confidence:** high
- **Location:** `web/backend/app/db/seed.py:54-76`
- **Reproduction:** Дефолтную категорию можно переименовать, удалить нельзя. При следующем старте посев ищет пару имя+вид. Старого имени нет, вставляется вторая дефолтная категория с исходным именем. Данные проводок не затираются. Это не сброс базы: основной счёт и настройки создаются только если их ещё нет.
- **Evidence:** `seed_default_categories` строит множество `(name, kind)` и пропускает вставку только при точном совпадении (`seed.py:55-60`). Отдельного ключа «эта строка уже посеяна» нет.
- **Proposed fix:** помечать посеянные строки стабильным ключом, не именем.

### AUDIT-20261003-29 — Текст исключения рестора возвращается клиенту

- **Severity:** Low
- **Confidence:** high
- **Location:** `web/backend/app/services/backup_service.py:231-233`
- **Reproduction:** Любое исключение внутри рестора откатывает транзакцию и поднимает HTTP 400 с текстом `Restore failed, no changes were made: {exc}`. Откат настоящий, частично применённого рестора нет. Наружу уходит текст исключения SQLAlchemy или Python.
- **Evidence:** ветка `except Exception` делает `session.rollback()` и `raise HTTPException(400, f"Restore failed, no changes were made: {exc}")` (`backup_service.py:231-233`). Commit стоит выше, в успешном пути.
- **Proposed fix:** клиенту отдавать короткий код ошибки, текст исключения оставлять в логе сервера.

### AUDIT-20261003-30 — Маркер направления перевода ищется подстрокой

- **Severity:** Low
- **Confidence:** medium
- **Location:** `web/backend/app/services/transfer_flow.py:6-8`
- **Reproduction:** Знак перевода — сумма, если в `notes` есть подстрока `transfer_direction=in`, иначе минус. Заметка человека с этой подстрокой переворачивает обе ноги, если у строки ещё и задан связанный счёт. Обычная ручная форма такой заметки не пишет. Нужно само содержимое заметки.
- **Evidence:** `transfer_delta` возвращает `amount`, если `notes and "transfer_direction=in" in notes`, иначе `-amount` (`transfer_flow.py:8`). Это подстрока, не отдельное поле и не токен с границей.
- **Proposed fix:** хранить направление отдельным полем или искать маркер как целый токен в начале заметки.

### AUDIT-20261003-31 — Форма счёта не сохраняет валюту из настроек

- **Severity:** Low
- **Confidence:** medium
- **Location:** `web/backend/app/schemas/account.py:12`, `web/frontend/src/components/accounts/AccountFormModal.tsx` (в теле создания нет `currency`)
- **Reproduction:** `AccountCreate.currency` по умолчанию USD. Форма шлёт имя, тип и стартовый остаток. Настройка валюты на вебе — подпись форматирования, курсы не считаются, поэтому числа не конвертируются неправильно. Расходится сохранённый ISO-код счёта и подпись на экране, если в настройках не USD. Путает ли это на практике, по одному осмотру не доказать: веб код счёта для подписи не читает.
- **Evidence:** `AccountBase.currency` имеет `default="USD"` (`schemas/account.py:12`). `EMPTY_FORM` в `AccountFormModal.tsx` поля `currency` не содержит, создание шлёт этот объект как есть. Отдельного FX-слоя в сервисах нет, поэтому это расхождение подписи, не неправильная конвертация.
- **Proposed fix:** при создании подставлять `default_currency` из настроек. Конвертацию не добавлять, пока её нет в модели.

## Repository coverage report

Аудит смотрел весь репозиторий на `602d1db`, не diff рабочей копии. Дерево на старте было чистым. Области ниже разобраны родителем и отдельными ревьюерами. `node_modules`, `dist`, `.build*` и `output/` как исходники не читались.

| Область | Статус |
| --- | --- |
| Backend routes и зависимости сессии | осмотрено: транзакции, счета, категории, теги, бюджеты, цели, дашборд, отчёты, бэкап, регулярные, настройки, активы, здоровье |
| Сервисы денег, переводов, бэкапа, регулярных | осмотрено: `account_service`, `transfer_flow`, `net_worth_service`, `budget_service`, `dashboard_service`, `reports_service`, `insights_service`, `advice_service`, `backup_service`, `recurring_service`, `cash_flow` |
| Модели, схемы, enum | осмотрено, включая `Transaction`, `Account`, `Recurring`, схемы бэкапа и транзакций |
| Alembic | осмотрено: линейная цепочка до головы `f6a4d8b2e017`, миграции не дропают пользовательские деньги. Тела каждого `upgrade` построчно не перечитывались |
| Сессия БД и seed | осмотрено. Посев не очищает данные |
| Конфиг и lifespan | осмотрено. Пустые `AURUM_BASIC_AUTH_*` — осознанный локальный режим без логина |
| Frontend API, хуки, lib | осмотрено: `client.ts`, `backup.ts`, хуки запросов, `format.ts`, `dateRange.ts`, `csv.ts`, i18n |
| Страницы и компоненты, UI/UX, мобильная вёрстка | осмотрено. Сайдбар ниже `lg` — выезжающая панель (`Sidebar.tsx:93,120`). Диалоги — нижний лист с `max-h-[90vh]` и прокруткой (`Dialog.tsx:30-35`), единственная кнопка сохранения брейкпоинтом не прячется. В `index.css` нет `@media`, которое скрывает сумму или удаление. Отдельного дефекта «на телефоне нельзя сохранить» нет |
| Deploy, Docker, nginx, basic auth | осмотрено: `deploy.sh`, `nginx.conf`, entrypoint basic auth, compose. Override с публикацией порта 8000 на сервер не копируется |
| e2e | спеки прочитаны (`dashboard-recent-transactions`, deeplink, net-worth default range, year-switcher, helpers). Прогон заблокирован: бинаря Playwright нет |
| Скрипты и `deploy/import_transactions.py` | осмотрено, включая `normalize` и обход существующих проводок |
| macOSApp | осмотрено: `main.swift` (пагинация, импорт, refresh, деньги), `Package.swift` (зависимость на локальный `swift_tradingview`), `build_macos.sh` (сборка `.app`, затирка `build_macos.log`). Скрипт не запускался, чтобы не переписать трекаемые артефакты. Вместо него `swift build` в каталог scratch, код 0 |

Пагинация macOS-клиента (страницы по 200, пока набрано `total`) дефектом не является. Здоровье отдаёт `{"status":"ok"}` без секретов. Цепочка Alembic данные не стирает. Отсутствие FX — свойство продукта, не дефект. Пустой basic auth и CORS `*` сами по себе не записаны как дыра: чужой сайт упирается в basic auth nginx, а боевой `.env` отсюда неизвестен.

## Commands/tests executed

Каталог доказательств: `/var/folders/58/526_9ysx7g9bjqkwk8_gmm1c0000gn/T/grok-goal-222e72e57a59/implementer`.

| Команда | Результат |
| --- | --- |
| `docker compose exec backend pytest -v` из `web/` | не запущен как тесты. Лог `pytest.txt`: `service "backend" is not running`, код 1. База `aurum` не использовалась, вторая БД не создавалась |
| `npm ci --no-audit --no-fund` в `web/frontend` | код 0. Нужен был только потому, что `node_modules` отсутствовал. Каталог в gitignore |
| `npm run lint` (`tsc -b --noEmit`) | код 0. Лог `frontend-lint.txt` |
| `npm run build` (`tsc -b && vite build`) | код 0. Лог `frontend-build.txt`. Предупреждение чанка > 500 kB дефектом не считается |
| Playwright | `playwright_bin_exit:1` в `macos-and-e2e.txt`. Спеки не исполнялись |
| `swift build --package-path macOSApp --build-path <scratch>/macos-build` | `SWIFT_EXIT:0` в том же логе. Предупреждения в зависимости `swift_tradingview`, не в Aurum. `build_macos.sh` не запускался |

Ruff, mypy, eslint и bandit в репозитории не заданы и не запускались. Браузер против живого UI не открывался: стек Compose лежит.

## Areas that need further manual investigation

- Поднять Compose и прогнать `docker compose exec backend pytest -v`. Подтвердить тестами AUDIT-20261003-01, 02, 03, 05, 09 и 11. Пока pytest не доказан зелёным или красным.
- Прогнать Playwright (`web/e2e`) после установки браузера. Особенно deeplink со счёта и дефолтный диапазон net worth.
- Открыть прод только для проверки AUDIT-20261003-08: экспорт с `https://mktorder.com/moneysjdnfksdjn/` не должен уходить на `/api/backup/export` корня. Боевой `.env` не читался, поэтому basic auth и CORS на сервере остаются неизвестными и в подтверждённые дыры не записаны.
- Прогнать реальный банковский JSON через Mac и через `import_transactions.py` на копии базы и сравнить типы. Код расходится; доля строк без `normalized_amount` в живых дампах отсюда не видна.
- Посмотреть уже лежащие в проде переводы с `transfer_account_id IS NULL` и без маркера: список мог уже отвечать 500.
- Решить, должен ли тип `other` входить в капитал (AUDIT-20261003-20). Без этого решения это не однозначный баг.
- Калькулятор ROI на вебе и в `main.swift:1097` — локальная арифметика полей, к базе не пишется. Формула отдельно как финансовый дефект не подтверждалась.
