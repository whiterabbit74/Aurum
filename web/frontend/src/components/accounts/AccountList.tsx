import { Archive, ArchiveRestore, Banknote, CreditCard, Package, Pencil, PiggyBank, TrendingUp, Trash2, Wallet, type LucideIcon } from "lucide-react";
import { Link } from "react-router-dom";
import { formatCurrency } from "@/lib/format";
import { useTranslation, type TranslationKey } from "@/lib/i18n";
import type { Account, AccountType, AccountWithBalance } from "@/types";

interface AccountListProps {
  items: AccountWithBalance[];
  onEdit: (account: Account) => void;
  onToggleArchived: (account: AccountWithBalance) => void;
  onDelete: (account: AccountWithBalance) => void;
}

const TYPE_ICONS: Record<AccountType, LucideIcon> = {
  checking: Wallet,
  savings: PiggyBank,
  credit_card: CreditCard,
  cash: Banknote,
  investment: TrendingUp,
  other: Package,
};

export function AccountList({ items, onEdit, onToggleArchived, onDelete }: AccountListProps) {
  const { t } = useTranslation();

  if (items.length === 0) {
    return <p className="py-10 text-center text-sm text-text-muted">{t("account.empty")}</p>;
  }

  const groups: Array<{ key: "depository" | "credit" | "investment" | "other"; types: AccountType[] }> = [
    { key: "depository", types: ["checking", "savings", "cash"] },
    { key: "credit", types: ["credit_card"] },
    { key: "investment", types: ["investment"] },
    { key: "other", types: ["other"] },
  ];

  return (
    <div className="space-y-5">
      {groups.map((group) => {
        const groupItems = items.filter((account) => group.types.includes(account.type));
        if (groupItems.length === 0) return null;
        return <section key={group.key}>
          <h4 className="mb-1 text-xs font-semibold uppercase tracking-wide text-text-muted">{t(`account.group.${group.key}` as TranslationKey)}</h4>
          <ul className="divide-y divide-gridline">
          {groupItems.map((account) => {
        const Icon = TYPE_ICONS[account.type];
        const balance = Number(account.balance);
        const isCardDebt = account.type === "credit_card" && balance < 0;
        const displayedBalance = isCardDebt ? Math.abs(balance) : balance;

        return (
          <li key={account.id} className={`flex items-center gap-3 py-3 ${account.is_archived ? "opacity-50" : ""}`}>
            <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-surface-2">
              <Icon size={16} className="text-text-secondary" />
            </span>
            <span className="min-w-0 flex-1">
              <span className="flex items-center gap-1.5 truncate text-sm font-medium text-text-primary">
                <Link to={`/transactions?account_id=${account.id}`} className="hover:text-text-primary hover:underline">{account.name}</Link>
                {account.is_archived && (
                  <span className="shrink-0 rounded bg-surface-2 px-1 py-0.5 text-[10px] leading-none text-text-muted">
                    {t("account.archivedBadge")}
                  </span>
                )}
              </span>
              <span className="block truncate text-xs text-text-muted">
                {t(`account.type.${account.type}` as TranslationKey)}
              </span>
            </span>
            <span
              className="shrink-0 text-sm font-medium tabular-nums"
              style={{ color: balance < 0 ? "var(--danger)" : "var(--text-primary)" }}
            >
              {formatCurrency(displayedBalance)}
              {isCardDebt && <span className="ml-1 text-xs font-normal text-text-muted">{t("account.debt")}</span>}
            </span>
            <span className="flex shrink-0 gap-1">
              <button
                type="button"
                aria-label={account.is_archived ? t("account.unarchiveLabel") : t("account.archiveLabel")}
                onClick={() => onToggleArchived(account)}
                className="rounded-md p-1.5 text-text-muted hover:bg-surface-2 hover:text-text-primary"
              >
                {account.is_archived ? <ArchiveRestore size={15} /> : <Archive size={15} />}
              </button>
              <button
                type="button"
                aria-label={t("common.edit")}
                onClick={() => onEdit(account)}
                className="rounded-md p-1.5 text-text-muted hover:bg-surface-2 hover:text-text-primary"
              >
                <Pencil size={15} />
              </button>
              <button
                type="button"
                aria-label={t("common.delete")}
                onClick={() => onDelete(account)}
                className="rounded-md p-1.5 text-text-muted hover:bg-surface-2 hover:text-danger"
              >
                <Trash2 size={15} />
              </button>
            </span>
          </li>
        );
          })}
          </ul>
          {groupItems.some((account) => account.balance_is_derived) && <p className="mt-2 text-xs text-text-muted">{t("account.balanceDerived")}</p>}
        </section>;
      })}
    </div>
  );
}
