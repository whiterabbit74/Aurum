import { useEffect, useState } from "react";
import { Dialog } from "@/components/ui/Dialog";
import { Button } from "@/components/ui/Button";
import { Input, Label, Select } from "@/components/ui/Input";
import { useCreateAccount, useUpdateAccount } from "@/hooks/useAccounts";
import { useAppSettings } from "@/hooks/useSettings";
import { useTranslation, type TranslationKey } from "@/lib/i18n";
import type { Account, AccountType } from "@/types";

interface AccountFormModalProps {
  open: boolean;
  onClose: () => void;
  account?: Account | null;
}

const ACCOUNT_TYPES: AccountType[] = ["checking", "savings", "credit_card", "cash", "investment", "other"];

const EMPTY_FORM = { name: "", type: "checking" as AccountType, opening_balance: "0", opening_balance_date: "" };

export function AccountFormModal({ open, onClose, account }: AccountFormModalProps) {
  const { t } = useTranslation();
  const { data: settings } = useAppSettings();
  const createAccount = useCreateAccount();
  const updateAccount = useUpdateAccount();

  const [form, setForm] = useState(EMPTY_FORM);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!open) return;
    setForm(account ? { name: account.name, type: account.type, opening_balance: account.opening_balance, opening_balance_date: account.opening_balance_date ?? "" } : EMPTY_FORM);
    setError(null);
  }, [open, account]);

  const isSaving = createAccount.isPending || updateAccount.isPending;

  async function handleSubmit(event: React.FormEvent) {
    event.preventDefault();
    setError(null);

    try {
      const opening_balance = form.opening_balance === "" ? "0" : form.opening_balance;
      if (account) {
        await updateAccount.mutateAsync({
          id: account.id,
          input: { ...form, opening_balance, opening_balance_date: form.opening_balance_date || null },
        });
      } else {
        await createAccount.mutateAsync({
          ...form,
          opening_balance,
          currency: settings?.currency,
          opening_balance_date: form.opening_balance_date || null,
        });
      }
      onClose();
    } catch {
      setError(t("account.form.saveError"));
    }
  }

  return (
    <Dialog open={open} onClose={onClose} title={account ? t("account.form.editTitle") : t("account.form.newTitle")}>
      <form onSubmit={handleSubmit} className="space-y-3">
        <div>
          <Label htmlFor="account-name">{t("account.form.nameLabel")}</Label>
          <Input
            id="account-name"
            required
            placeholder={t("account.form.namePlaceholder")}
            value={form.name}
            onChange={(event) => setForm((prev) => ({ ...prev, name: event.target.value }))}
          />
        </div>

        <div>
          <Label htmlFor="account-opening-balance">{t("account.form.openingBalance")}</Label>
          <Input id="account-opening-balance" type="number" step="0.01" value={form.opening_balance} onChange={(event) => setForm((prev) => ({ ...prev, opening_balance: event.target.value }))} />
          <p className="mt-1 text-xs text-text-muted">{t("account.form.openingHint")}</p>
        </div>

        <div>
          <Label htmlFor="account-opening-date">{t("account.form.openingDate")}</Label>
          <Input id="account-opening-date" type="date" value={form.opening_balance_date} onChange={(event) => setForm((prev) => ({ ...prev, opening_balance_date: event.target.value }))} />
        </div>

        <div>
          <Label htmlFor="account-type">{t("account.form.typeLabel")}</Label>
          <Select
            id="account-type"
            value={form.type}
            onChange={(event) => setForm((prev) => ({ ...prev, type: event.target.value as AccountType }))}
          >
            {ACCOUNT_TYPES.map((type) => (
              <option key={type} value={type}>
                {t(`account.type.${type}` as TranslationKey)}
              </option>
            ))}
          </Select>
        </div>

        {error && <p className="text-sm text-danger">{error}</p>}

        <div className="flex justify-end gap-2 pt-2">
          <Button type="button" variant="ghost" onClick={onClose}>
            {t("common.cancel")}
          </Button>
          <Button type="submit" disabled={isSaving}>
            {isSaving ? t("common.saving") : t("common.save")}
          </Button>
        </div>
      </form>
    </Dialog>
  );
}
