import { useQueries } from "@tanstack/react-query";
import { fetchAssetValuations } from "@/api/assets";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/Card";
import { formatCurrency, formatTransactionDate } from "@/lib/format";
import { useTranslation } from "@/lib/i18n";
import type { Asset, AssetValuation } from "@/types";

interface InvestmentHistoryCardProps {
  assets: Asset[];
}

export function InvestmentHistoryCard({ assets }: InvestmentHistoryCardProps) {
  const { t } = useTranslation();
  const investments = assets.filter((asset) => asset.asset_class === "investments");
  const queries = useQueries({
    queries: investments.map((asset) => ({
      queryKey: ["asset-valuations", asset.id],
      queryFn: () => fetchAssetValuations(asset.id),
    })),
  });
  const loading = queries.some((query) => query.isLoading);
  const failed = queries.some((query) => query.isError);

  return (
    <Card>
      <CardHeader>
        <CardTitle>{t("netWorth.investmentHistoryTitle")}</CardTitle>
      </CardHeader>
      <CardContent>
        {loading ? (
          <p className="py-6 text-center text-sm text-text-muted">{t("common.loading")}</p>
        ) : failed ? (
          <p className="py-6 text-center text-sm text-danger">{t("common.loadError")}</p>
        ) : investments.length === 0 ? (
          <p className="py-6 text-center text-sm text-text-muted">{t("netWorth.investmentHistoryEmpty")}</p>
        ) : (
          <div className="space-y-5">
            {investments.map((asset, index) => {
              const valuations = (queries[index]?.data ?? []) as AssetValuation[];
              return (
                <section key={asset.id}>
                  <div className="mb-2 flex items-baseline justify-between gap-3">
                    <h3 className="min-w-0 truncate text-sm font-medium text-text-primary">{asset.name}</h3>
                    <span className="shrink-0 text-sm font-semibold tabular-nums text-text-primary">
                      {formatCurrency(asset.current_value)}
                    </span>
                  </div>
                  {valuations.length === 0 ? (
                    <p className="text-sm text-text-muted">{t("netWorth.investmentHistoryEmpty")}</p>
                  ) : (
                    <ul className="grid grid-cols-2 gap-x-6 divide-y divide-gridline text-sm sm:grid-cols-3 lg:grid-cols-4">
                      {valuations.map((valuation) => (
                        <li key={valuation.id} className="flex justify-between gap-2 py-2">
                          <span className="text-text-secondary">{formatTransactionDate(valuation.as_of_date)}</span>
                          <span className="tabular-nums text-text-primary">{formatCurrency(valuation.value)}</span>
                        </li>
                      ))}
                    </ul>
                  )}
                </section>
              );
            })}
          </div>
        )}
      </CardContent>
    </Card>
  );
}
