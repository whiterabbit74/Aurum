# apps/Aurum

Смотрел `web/` и `macOSApp/` без `node_modules`, `.build-macos`, `output`, `.git`, `.playwright-cli`. Бэкап, сиды и проверки денег не резал.

web/frontend/src/api/assets.ts:L1-26: yagni: этот файл и такие же обёртки accounts.ts, budgets.ts, categories.ts, goals.ts, recurring.ts, tags.ts, settings.ts, advice.ts, dashboard.ts, insights.ts, netWorth.ts, плюс тонкие функции в transactions.ts, cashFlow.ts и reports.ts, только возвращают api.get/post/patch/delete. Хук вызывает api.* напрямую, около 210 строк.
web/frontend/src/lib/currency.ts:L14-59: native: таблица русских и английских названий 39 валют. Intl.DisplayNames с type "currency", в файле оставить только коды.
web/backend/scripts/capitalize_transaction_descriptions.py:L1-41: delete: одноразовый бэкафилл регистра описаний. Ничего, новые записи капитализирует валидатор схем.
web/frontend/src/components/layout/Sidebar.tsx:L22-43: yagni: ветка item.disabled и бейдж «скоро», ни один NAV_ITEMS не disabled. Обычный NavLink, убрать поле disabled и ключи nav.comingSoon.
web/frontend/src/lib/i18n.ts:L409-420: delete: ключи months.jan–dec и английская копия L821-832 никто не читает. Подписи месяцев уже в getMonthLabels.
macOSApp/Sources/Aurum/main.swift:L1702-1730: native: LightweightChartsNative на одну линию капитала. Swift Charts, Chart и LineMark, пакет swift_tradingview убрать из Package.swift.
web/frontend/src/components/cashflow/CashFlowChart.tsx:L12-35: shrink: monthKey, formatMonthLabel и computeYearTicks совпадают с CategorySpendingChart.tsx:L13-41. Одна тройка функций в lib/format.ts.
web/backend/app/services/recurring_service.py:L28-47: shrink: _TYPE_TO_CATEGORY_KIND и _ensure_category_matches_type повторяют api/routes/transactions.py:L38-62. Одна функция, recurring её вызывает.
web/frontend/src/hooks/useTransactions.ts:L16-25: shrink: тот же список invalidateQueries в useRecurring.ts:L17-25 и useAccounts.ts:L35-43. Одна invalidateFinance(queryClient).
macOSApp/Sources/Aurum/main.swift:L1391-1404: delete: currentMonth* и transactionsForCurrentMonth никто не вызывает, monthlySpend на L1387 совпадает с totalExpenses. Ничего.
macOSApp/Sources/Aurum/main.swift:L1626-1664: yagni: normalize перебирает десятки синонимов ключей (payee, vendor, store, пять id, location_*). Поля банка: date, amount или normalized_amount, name или merchant_name.
macOSApp/Sources/Aurum/main.swift:L1815-1828: delete: EmptySectionView нигде не создаётся. Ничего.
web/frontend/src/components/ui/Badge.tsx:L1-13: delete: компонент нигде не импортируется. Ничего.
macOSApp/Sources/Aurum/main.swift:L1419-1433: yagni: cumulativeCashFlow и локальная сборка capitalHistory, когда сервер уже отдаёт series. Свойство capitalHistory возвращает remoteCapitalHistory.
web/backend/app/services/advice_service.py:L28-34: shrink: _month_bounds и _previous_month повторяются в budget_service.py:L23-25 и insights_service.py:L40-41, _next_month — в cash_flow_service.py:L18-19 и reports_service.py:L26-27. Одни три функции рядом с dashboard_service.
web/backend/app/api/deps.py:L1-12: yagni: get_session только переотдаёт get_db, DbSession не используется. Depends(get_db) из app.db.session.
macOSApp/Sources/Aurum/main.swift:L12-21: delete: флаг --import-path никто не вызывает, банковский импорт уже в deploy/import_transactions.py и в ImportView. Ничего.
web/frontend/src/hooks/useTags.ts:L16-25: delete: useDeleteTag никто не вызывает. Ничего.
web/frontend/src/hooks/useAssets.ts:L17-19: delete: useAssetValuations никто не вызывает, карточка истории уже берёт fetchAssetValuations. Ничего.
web/frontend/src/lib/i18n.ts:L226-226: delete: reports.incomeGroup и английская копия L642 никто не читает. Ничего.
web/frontend/src/lib/utils.ts:L1-5: native: clsx только склеивает аргументы перед twMerge. twMerge от отфильтрованных строк, пакет clsx убрать.
net: -541 lines, -2 deps possible.
