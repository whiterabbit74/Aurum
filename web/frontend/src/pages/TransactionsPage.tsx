import { useEffect, useRef, useState } from "react";
import { Link, useSearchParams } from "react-router-dom";
import { FileUp, Plus, Search, X } from "lucide-react";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/Card";
import { Button } from "@/components/ui/Button";
import { Input, Select } from "@/components/ui/Input";
import { MonthSelector } from "@/components/layout/MonthSelector";
import { YearSelector } from "@/components/layout/YearSelector";
import { TransactionsTable } from "@/components/transactions/TransactionsTable";
import { TransactionFormModal } from "@/components/transactions/TransactionFormModal";
import { useTransactions, useDeleteTransaction, useTransactionYears } from "@/hooks/useTransactions";
import { useAccounts } from "@/hooks/useAccounts";
import { useCategories } from "@/hooks/useCategories";
import { useTags } from "@/hooks/useTags";
import type { TransactionSort } from "@/api/transactions";
import { ApiError } from "@/api/client";
import { useTranslation } from "@/lib/i18n";
import { translateCategoryName } from "@/lib/categoryLabels";
import type { Transaction, TransactionType } from "@/types";

const PAGE_SIZE_KEY = "aurum:transactions-page-size";
const PAGE_SIZE_OPTIONS = [20, 50, 100, 200] as const;

/** Parses a query-param month, falling back to `fallback` for anything
 * missing or out of range (e.g. a hand-edited URL). Must check `value`
 * for null before `Number()` — `Number(null)` is 0, not NaN, so a missing
 * param would otherwise silently pass the integer check and clamp to 1. */
function parseMonthParam(value: string | null, fallback: number): number {
  if (value === null) return fallback;
  const parsed = Number(value);
  return Number.isInteger(parsed) && parsed >= 1 && parsed <= 12 ? parsed : fallback;
}

function parseYearParam(value: string | null, fallback: number): number {
  if (value === null) return fallback;
  const parsed = Number(value);
  return Number.isInteger(parsed) && parsed > 0 ? parsed : fallback;
}

export function TransactionsPage() {
  const { t } = useTranslation();
  const now = new Date();
  // Deep-linked from the Dashboard's "All transactions" link, which carries
  // the month/year the user was already looking at (?year=&month=) so this
  // page doesn't reset back to the current month.
  const [searchParams, setSearchParams] = useSearchParams();
  const [year, setYear] = useState(() => parseYearParam(searchParams.get("year"), now.getFullYear()));
  const [month, setMonth] = useState(() => parseMonthParam(searchParams.get("month"), now.getMonth() + 1));
  const [type, setType] = useState<TransactionType | "">("");
  const [categoryId, setCategoryId] = useState<string>(() => searchParams.get("category_id") ?? "");
  const [categoryParentId, setCategoryParentId] = useState<string>("");
  const accountId = searchParams.get("account_id") ?? "";
  const [tagId, setTagId] = useState<string>("");
  const [sort, setSort] = useState<TransactionSort>("date_desc");
  const [page, setPage] = useState(1);
  const [pageSize, setPageSize] = useState(() => {
    const stored = Number(localStorage.getItem(PAGE_SIZE_KEY));
    return PAGE_SIZE_OPTIONS.includes(stored as (typeof PAGE_SIZE_OPTIONS)[number]) ? stored : 20;
  });

  useEffect(() => {
    localStorage.setItem(PAGE_SIZE_KEY, String(pageSize));
  }, [pageSize]);

  // Mount already read the query. Later navigations to the same route
  // (sidebar "Transactions", a category deep link) must apply the new query
  // because this page does not remount. A local month change does not touch
  // the query, so it is left alone.
  const previousSearch = useRef<string | null>(null);
  useEffect(() => {
    const current = searchParams.toString();
    const previous = previousSearch.current;
    previousSearch.current = current;
    if (previous === null) return;
    const previousParams = new URLSearchParams(previous);
    const hadDeepLink = previousParams.has("year") || previousParams.has("month") || previousParams.has("category_id");
    const hasDeepLink = searchParams.has("year") || searchParams.has("month") || searchParams.has("category_id");
    if (!hadDeepLink && !hasDeepLink) return;
    const today = new Date();
    setYear(parseYearParam(searchParams.get("year"), today.getFullYear()));
    setMonth(parseMonthParam(searchParams.get("month"), today.getMonth() + 1));
    const nextCategory = searchParams.get("category_id") ?? "";
    setCategoryId(nextCategory);
    if (!nextCategory) setCategoryParentId("");
    setPage(1);
  }, [searchParams]);

  // Raw text follows every keystroke; the debounced value is what actually
  // drives the query, so we're not refetching on every character typed.
  const [searchInput, setSearchInput] = useState("");
  const [search, setSearch] = useState("");
  useEffect(() => {
    const timeout = setTimeout(() => {
      setSearch(searchInput.trim().slice(0, 255));
      setPage(1);
    }, 300);
    return () => clearTimeout(timeout);
  }, [searchInput]);
  const isSearching = search.length > 0;

  const [modalOpen, setModalOpen] = useState(false);
  const [editingTransaction, setEditingTransaction] = useState<Transaction | null>(null);

  const { data: categories } = useCategories();
  const { data: filterAccounts } = useAccounts(true);
  const filteredAccountName = filterAccounts?.find((account) => String(account.id) === accountId)?.name ?? accountId;
  const { data: tags } = useTags();
  const { data: years } = useTransactionYears();
  const categoryGroups = [
    { kind: "expense" as const, label: t("transactions.expense") },
    { kind: "income" as const, label: t("transactions.income") },
  ].filter((group) => !type || group.kind === type).map((group) => ({
    ...group,
    categories: (categories ?? []).filter((category) => category.kind === group.kind && category.parent_id === null),
  })).filter((group) => group.categories.length > 0);
  const { data, isLoading, isError } = useTransactions({
    // A search looks for a purchase from an unknown month, so it must span
    // every period instead of being boxed into the currently selected one.
    year: isSearching ? undefined : year,
    month: isSearching ? undefined : month,
    search: isSearching ? search : undefined,
    type: type || undefined,
    category_id: categoryId ? Number(categoryId) : undefined,
    account_id: accountId ? Number(accountId) : undefined,
    tag_id: tagId ? Number(tagId) : undefined,
    sort,
    page,
    page_size: pageSize,
  });

  useEffect(() => {
    if (!categories || !categoryId) return;
    const selected = categories.find((category) => String(category.id) === categoryId);
    if (!selected) return;
    setCategoryParentId(String(selected.parent_id ?? selected.id));
  }, [categories, categoryId]);
  const deleteTransaction = useDeleteTransaction();

  const totalPages = data ? Math.max(1, Math.ceil(data.total / pageSize)) : 1;

  useEffect(() => {
    if (data && page > totalPages) setPage(totalPages);
  }, [data, page, totalPages]);

  function openCreateModal() {
    setEditingTransaction(null);
    setModalOpen(true);
  }

  function openEditModal(transaction: Transaction) {
    setEditingTransaction(transaction);
    setModalOpen(true);
  }

  function handleDelete(transaction: Transaction) {
    if (window.confirm(t("transactions.confirmDelete", { description: transaction.description }))) {
      deleteTransaction.mutate(transaction.id, {
        onError: (error) => window.alert(error instanceof ApiError ? error.message : t("transactions.failedToLoad")),
      });
    }
  }

  /** Leaves search mode and switches the month/year selectors to whichever
   * month the picked transaction is in, so the user lands back in the normal
   * browsing view with it in context instead of a flat result list. */
  function handleJumpToMonth(transaction: Transaction) {
    const date = new Date(`${transaction.date}T00:00:00`);
    setYear(date.getFullYear());
    setMonth(date.getMonth() + 1);
    setSearchInput("");
    setSearch("");
    setPage(1);
  }

  return (
    <div className="space-y-5">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div className="flex min-w-0 flex-1 items-center gap-3">
          <div className={`min-w-0 flex-1 ${isSearching ? "pointer-events-none opacity-50" : ""}`}>
            <MonthSelector
              month={month}
              onChange={(value) => {
                setMonth(value);
                setPage(1);
                const next = new URLSearchParams(searchParams);
                next.set("year", String(year));
                next.set("month", String(value));
                setSearchParams(next, { replace: true });
              }}
            />
          </div>
          <div className={isSearching ? "pointer-events-none opacity-50" : ""}>
            <YearSelector
              years={years ?? [now.getFullYear()]}
              year={year}
              onChange={(value) => {
                setYear(value);
                setPage(1);
                const next = new URLSearchParams(searchParams);
                next.set("year", String(value));
                next.set("month", String(month));
                setSearchParams(next, { replace: true });
              }}
            />
          </div>
        </div>
        <div className="flex gap-2">
          <Link to="/transactions/import" className="flex-1 sm:flex-none">
            <Button variant="secondary" className="w-full sm:w-auto">
              <FileUp size={16} />
              {t("transactions.importButton")}
            </Button>
          </Link>
          <Button onClick={openCreateModal} className="flex-1 sm:w-auto">
            <Plus size={16} />
            {t("transactions.addButton")}
          </Button>
        </div>
      </div>

      <div className="relative">
        <Search size={16} className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 text-text-muted" />
        <Input
          value={searchInput}
          onChange={(event) => setSearchInput(event.target.value)}
          placeholder={t("transactions.searchPlaceholder")}
          className="pl-9 pr-9"
        />
        {searchInput && (
          <button
            type="button"
            aria-label={t("common.clear")}
            onClick={() => {
              setSearchInput("");
              setSearch("");
              setPage(1);
            }}
            className="absolute right-2 top-1/2 -translate-y-1/2 rounded-md p-1 text-text-muted hover:bg-surface-2 hover:text-text-primary"
          >
            <X size={15} />
          </button>
        )}
      </div>
      {isSearching && <p className="text-xs text-text-muted">{t("transactions.searchAcrossAllTime")}</p>}
      {accountId && (
        <button
          type="button"
          className="inline-flex items-center gap-1 rounded-full bg-surface-2 px-2.5 py-1 text-xs text-text-secondary"
          onClick={() => {
            const next = new URLSearchParams(searchParams);
            next.delete("account_id");
            setSearchParams(next);
            setPage(1);
          }}
        >
          {t("transactions.filteredAccount", { name: filteredAccountName })}
          <span aria-hidden="true">×</span>
        </button>
      )}

      <div className="flex flex-col gap-3 sm:flex-row">
        <Select
          aria-label={t("transactions.type")}
          value={type}
          onChange={(event) => {
            setType(event.target.value as TransactionType | "");
            setCategoryParentId("");
            setCategoryId("");
            setPage(1);
            const next = new URLSearchParams(searchParams);
            next.delete("category_id");
            setSearchParams(next, { replace: true });
          }}
          className="sm:w-48"
        >
          <option value="">{t("transactions.allTypes")}</option>
          <option value="expense">{t("transactions.expense")}</option>
          <option value="income">{t("transactions.income")}</option>
          <option value="transfer">{t("transactions.transfer")}</option>
        </Select>
        <Select
          aria-label={t("transactions.category")}
          value={categoryParentId}
          onChange={(event) => {
            setCategoryParentId(event.target.value);
            setCategoryId(event.target.value);
            setPage(1);
            const next = new URLSearchParams(searchParams);
            if (event.target.value) next.set("category_id", event.target.value);
            else next.delete("category_id");
            setSearchParams(next, { replace: true });
          }}
          className="sm:w-56"
        >
          <option value="">{t("transactions.allCategories")}</option>
          {categoryGroups.map((group) => (
            <optgroup key={group.kind} label={group.label}>
              {group.categories.map((category) => (
                <option key={category.id} value={category.id}>
                  {translateCategoryName(category.name)}
                </option>
              ))}
            </optgroup>
          ))}
        </Select>
        {categoryParentId && (
          <Select
            value={categoryId !== categoryParentId ? categoryId : ""}
            onChange={(event) => {
              const nextCategory = event.target.value || categoryParentId;
              setCategoryId(nextCategory);
              setPage(1);
              const next = new URLSearchParams(searchParams);
              if (nextCategory) next.set("category_id", nextCategory);
              else next.delete("category_id");
              setSearchParams(next, { replace: true });
            }}
            className="sm:w-56"
            aria-label={t("transactions.subcategory")}
          >
            <option value="">{t("transactions.allSubcategories")}</option>
            {categories?.filter((category) => String(category.parent_id) === categoryParentId).map((category) => (
              <option key={category.id} value={category.id}>
                {translateCategoryName(category.name)}
              </option>
            ))}
          </Select>
        )}
        {tags && tags.length > 0 && (
          <Select
            value={tagId}
            onChange={(event) => {
              setTagId(event.target.value);
              setPage(1);
            }}
            className="sm:w-48"
          >
            <option value="">{t("transactions.allTags")}</option>
            {tags.map((tag) => (
              <option key={tag.id} value={tag.id}>
                {tag.name}
              </option>
            ))}
          </Select>
        )}
        <Select
          value={sort}
          onChange={(event) => {
            setSort(event.target.value as TransactionSort);
            setPage(1);
          }}
          className="sm:w-56"
        >
          <option value="date_desc">{t("transactions.sortDateDesc")}</option>
          <option value="amount_desc">{t("transactions.sortAmountDesc")}</option>
          <option value="amount_asc">{t("transactions.sortAmountAsc")}</option>
        </Select>
        <Select
          value={pageSize}
          onChange={(event) => {
            setPageSize(Number(event.target.value));
            setPage(1);
          }}
          className="sm:w-40"
          aria-label={t("transactions.rowsPerPage")}
        >
          {PAGE_SIZE_OPTIONS.map((size) => (
            <option key={size} value={size}>{size} / {t("transactions.rows")}</option>
          ))}
        </Select>
      </div>

      <Card>
        <CardHeader>
          <CardTitle>{t("nav.transactions")}</CardTitle>
          {data && <span className="text-xs text-text-muted">{t("common.totalCount", { count: data.total })}</span>}
        </CardHeader>
        <CardContent>
          {isError ? (
            <p className="py-6 text-center text-sm text-danger">{t("transactions.failedToLoad")}</p>
          ) : isLoading ? (
            <p className="py-12 text-center text-sm text-text-muted">{t("common.loading")}</p>
          ) : (
            <TransactionsTable
              items={data?.items ?? []}
              onEdit={openEditModal}
              onDelete={handleDelete}
              onJumpToMonth={isSearching ? handleJumpToMonth : undefined}
            />
          )}

          {totalPages > 1 && (
            <div className="mt-4 flex items-center justify-center gap-3 text-sm">
              <Button variant="secondary" disabled={page <= 1} onClick={() => setPage((p) => p - 1)}>
                {t("common.back")}
              </Button>
              <span className="text-text-muted">{t("common.pageOf", { page, total: totalPages })}</span>
              <Button variant="secondary" disabled={page >= totalPages} onClick={() => setPage((p) => p + 1)}>
                {t("common.next")}
              </Button>
            </div>
          )}
        </CardContent>
      </Card>

      <TransactionFormModal open={modalOpen} onClose={() => setModalOpen(false)} transaction={editingTransaction} />
    </div>
  );
}
