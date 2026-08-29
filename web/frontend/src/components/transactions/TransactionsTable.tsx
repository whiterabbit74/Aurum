import { useState } from "react";
import { ArrowLeftRight, CalendarSearch, Pencil, StickyNote, Trash2 } from "lucide-react";
import { Dialog } from "@/components/ui/Dialog";
import { getCategoryIcon } from "@/lib/icons";
import { formatCurrency, formatTransactionDate } from "@/lib/format";
import { useTranslation } from "@/lib/i18n";
import { translateCategoryName } from "@/lib/categoryLabels";
import type { Transaction } from "@/types";

interface TransactionsTableProps {
  items: Transaction[];
  onEdit: (transaction: Transaction) => void;
  onDelete: (transaction: Transaction) => void;
  /** Present only while showing search results, which span every month —
   * lets a row's date carry the year and offers a way to jump back to
   * browsing that transaction's month instead of just listing it flat. */
  onJumpToMonth?: (transaction: Transaction) => void;
}

export function TransactionsTable({ items, onEdit, onDelete, onJumpToMonth }: TransactionsTableProps) {
  const { t } = useTranslation();
  const [noteTransaction, setNoteTransaction] = useState<Transaction | null>(null);

  if (items.length === 0) {
    return (
      <p className="py-12 text-center text-sm text-text-muted">
        {onJumpToMonth ? t("transactions.searchNoneFound") : t("transactions.noneFound")}
      </p>
    );
  }

  return (
    <>
      <div className="hidden items-center gap-3 border-b border-gridline pb-2 text-xs font-medium text-text-muted md:flex">
        <span className="w-9 shrink-0" />
        <span className="min-w-0 flex-1">{t("transactions.description")}</span>
        <span className="w-24">{t("transactions.type")}</span>
        <span className="w-32">{t("transactions.category")}</span>
        <span className="w-36">{t("transactions.account")}</span>
        <span className="w-28 text-right">{t("transactions.amount")}</span>
        <span className="w-24" />
      </div>
      <ul className="divide-y divide-gridline">
        {items.map((tx) => {
          const isTransfer = tx.type === "transfer";
          const isExpense = tx.type === "expense";
          const Icon = isTransfer ? ArrowLeftRight : getCategoryIcon(tx.category?.icon);
          const color = isTransfer ? "var(--text-muted)" : isExpense ? tx.category?.color ?? "var(--text-muted)" : "var(--success)";
          const typeLabel = isTransfer ? t("transactions.transfer") : isExpense ? t("transactions.expense") : t("transactions.income");

          return (
            <li key={tx.id} className="group flex items-center gap-3 py-3">
              <span
                className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full"
                style={{ backgroundColor: typeof color === "string" && color.startsWith("#") ? `${color}26` : "var(--surface-2)" }}
              >
                <Icon size={16} style={{ color }} />
              </span>

              <span className="min-w-0 flex-1">
                <span className="block truncate text-sm font-medium text-text-primary">{tx.description}</span>
                <span className="block truncate text-xs text-text-muted">
                  {formatTransactionDate(tx.date, Boolean(onJumpToMonth))} · {tx.account.name}
                  {isTransfer && tx.transfer_account_id ? ` ${t("transactions.transferSuffix")}` : ""}
                  {tx.category ? <span className="md:hidden"> · {translateCategoryName(tx.category.name)}</span> : ""}
                  {tx.tags.length > 0 ? ` · ${tx.tags.map((tag) => tag.name).join(", ")}` : ""}
                </span>
              </span>

              <span className={`hidden w-24 shrink-0 rounded-full px-2 py-1 text-xs font-medium md:block ${isTransfer ? "bg-surface-2 text-text-muted" : isExpense ? "bg-danger/10 text-danger" : "bg-success/10 text-success"}`}>
                {typeLabel}
              </span>
              <span className="hidden w-32 shrink-0 truncate text-xs text-text-muted md:block">
                {tx.category ? translateCategoryName(tx.category.name) : "—"}
              </span>
              <span className="hidden w-36 shrink-0 truncate text-xs text-text-muted md:block">{tx.account.name}</span>

              <span
                className={`shrink-0 text-sm font-medium tabular-nums ${
                  isTransfer ? "text-text-muted" : isExpense ? "text-danger" : "text-success"
                }`}
              >
                <span className="mr-1 text-xs md:hidden">{typeLabel}</span>
                {isTransfer ? "" : isExpense ? "−" : "+"}
                {formatCurrency(tx.amount)}
              </span>

              <span className="flex shrink-0 gap-1">
                {onJumpToMonth && (
                  <button
                    type="button"
                    aria-label={t("transactions.jumpToMonth")}
                    onClick={() => onJumpToMonth(tx)}
                    className="rounded-md p-1.5 text-text-muted hover:bg-surface-2 hover:text-text-primary"
                  >
                    <CalendarSearch size={15} />
                  </button>
                )}
                {tx.notes && (
                  <button
                    type="button"
                    aria-label={t("transactions.viewNote")}
                    onClick={() => setNoteTransaction(tx)}
                    className="rounded-md p-1.5 text-text-muted hover:bg-surface-2 hover:text-text-primary"
                  >
                    <StickyNote size={15} />
                  </button>
                )}
                <button
                  type="button"
                  aria-label={t("common.edit")}
                  onClick={() => onEdit(tx)}
                  className="rounded-md p-1.5 text-text-muted hover:bg-surface-2 hover:text-text-primary"
                >
                  <Pencil size={15} />
                </button>
                <button
                  type="button"
                  aria-label={t("common.delete")}
                  onClick={() => onDelete(tx)}
                  className="rounded-md p-1.5 text-text-muted hover:bg-surface-2 hover:text-danger"
                >
                  <Trash2 size={15} />
                </button>
              </span>
            </li>
          );
        })}
      </ul>

      <Dialog
        open={noteTransaction !== null}
        onClose={() => setNoteTransaction(null)}
        title={t("transactions.noteDialogTitle")}
      >
        <p className="whitespace-pre-wrap text-sm text-text-primary">{noteTransaction?.notes}</p>
      </Dialog>
    </>
  );
}
