import { useLocation } from "react-router-dom";
import { Menu } from "lucide-react";
import { NAV_ITEMS } from "@/lib/navigation";
import { useTranslation } from "@/lib/i18n";
import { useTheme, type Theme } from "@/lib/theme";
import { Select } from "@/components/ui/Input";

interface TopbarProps {
  onOpenMobileNav: () => void;
}

export function Topbar({ onOpenMobileNav }: TopbarProps) {
  const location = useLocation();
  const { t } = useTranslation();
  const { theme, setTheme } = useTheme();
  const activeItem = NAV_ITEMS.find((item) => (item.to === "/" ? location.pathname === "/" : location.pathname.startsWith(item.to)));

  return (
    <header className="sticky top-0 z-30 flex items-center gap-3 border-b border-border bg-surface-0/95 px-4 py-3.5 backdrop-blur sm:px-6 lg:px-8">
      <button
        type="button"
        onClick={onOpenMobileNav}
        aria-label={t("topbar.openMenu")}
        className="rounded-md p-1.5 text-text-secondary hover:bg-surface-2 lg:hidden"
      >
        <Menu size={20} />
      </button>
      <h1 className="text-lg font-semibold text-text-primary">{activeItem ? t(activeItem.labelKey) : "Aurum"}</h1>
      <div className="ml-auto flex items-center gap-2">
        <label htmlFor="topbar-theme" className="hidden text-xs text-text-muted sm:block">
          {t("settings.theme")}
        </label>
        <Select
          id="topbar-theme"
          aria-label={t("settings.theme")}
          value={theme}
          onChange={(event) => setTheme(event.target.value as Theme)}
          className="h-8 w-auto min-w-24 py-0 text-xs"
        >
          <option value="system">{t("settings.themeSystem")}</option>
          <option value="light">{t("settings.themeLight")}</option>
          <option value="dark">{t("settings.themeDark")}</option>
        </Select>
      </div>
    </header>
  );
}
