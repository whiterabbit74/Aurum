"""Seeds the default category set on first boot.

The expense categories are assigned hues from the dataviz skill's validated
8-slot categorical palette, in the palette's fixed slot order (never
reordered/cycled) so the dashboard donut chart is colorblind-safe out of the
box. See CLAUDE.md-adjacent design notes in UPDATES.md for the source.
"""
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.models.account import Account
from app.models.category import Category
from app.models.enums import AccountType, CategoryKind
from app.models.settings import AppSettings

# (seed_key, name, icon, color) — list order doubles as sort_order / palette slot.
# seed_key stays on the row after a rename or a color change.
DEFAULT_EXPENSE_CATEGORIES = [
    ("housing", "Housing & Utilities", "home", "#2a78d6"),  # slot 1 blue
    ("groceries", "Groceries", "shopping-basket", "#1baf7a"),  # slot 3 aqua
    ("dining", "Dining Out", "utensils", "#eb6834"),  # slot 2 orange
    ("transportation", "Transportation", "car", "#4a3aa7"),  # slot 7 violet
    ("health", "Health & Fitness", "heart-pulse", "#e34948"),  # slot 8 red
    ("shopping", "Shopping", "shopping-bag", "#eda100"),  # slot 4 yellow
    ("entertainment", "Entertainment", "clapperboard", "#e87ba4"),  # slot 5 magenta
    ("subscriptions", "Subscriptions", "repeat", "#008300"),  # slot 6 green
]

DEFAULT_INCOME_CATEGORIES = [
    ("salary", "Salary", "banknote", "#2a78d6"),
    ("freelance", "Freelance", "briefcase", "#1baf7a"),
    ("investments", "Investments", "trending-up", "#4a3aa7"),
    ("gifts_income", "Gifts", "gift", "#e87ba4"),
    ("business", "Business Income", "building-2", "#eb6834"),
    ("rental", "Rental Income", "key", "#eda100"),
    ("benefits", "Benefits", "hand-coins", "#008300"),
    ("item_sales", "Item Sales", "tag", "#e34948"),
    ("other_income", "Other Income", "plus-circle", "#898781"),
    ("interest", "Interest Income", "percent", "#1baf7a"),
    ("tax_refunds", "Tax Refunds", "receipt", "#eda100"),
    ("cash_back", "Cash Back & Rewards", "badge-dollar-sign", "#008300"),
    ("refunds", "Refunds", "rotate-ccw", "#e87ba4"),
]

EXTRA_EXPENSE_CATEGORIES = [
    ("services", "Services", "wrench", "#008300"),
    ("travel", "Travel", "plane", "#eda100"),
    ("financial", "Financial", "landmark", "#e34948"),
    ("gifts", "Gifts & Donations", "gift", "#e87ba4"),
    ("other_expenses", "Other Expenses", "ellipsis", "#898781"),
]


async def seed_default_categories(session: AsyncSession) -> None:
    rows = list((await session.execute(select(Category))).scalars().all())
    seen_keys = {row.seed_key for row in rows if row.seed_key}
    by_name = {(row.name, row.kind): row for row in rows}
    # Rows seeded before seed_key existed, or renamed without a recolor, still
    # match icon+color+kind once. After this boot they carry seed_key.
    unmarked = [row for row in rows if row.is_default and row.seed_key is None]
    order = max((row.sort_order for row in rows), default=-1) + 1
    dirty = False

    def adopt(key: str, name: str, icon: str, color: str, kind: CategoryKind) -> None:
        nonlocal order, dirty
        if key in seen_keys:
            return
        match = by_name.get((name, kind))
        if match is None:
            match = next((row for row in unmarked if (row.icon, row.color, row.kind) == (icon, color, kind)), None)
        if match is not None and match.seed_key not in (None, key):
            match = None
        if match is not None:
            match.seed_key = key
            seen_keys.add(key)
            if match in unmarked:
                unmarked.remove(match)
            dirty = True
            return
        session.add(
            Category(
                name=name, kind=kind, icon=icon, color=color, sort_order=order, is_default=True, seed_key=key
            )
        )
        seen_keys.add(key)
        order += 1
        dirty = True

    for key, name, icon, color in DEFAULT_EXPENSE_CATEGORIES + EXTRA_EXPENSE_CATEGORIES:
        adopt(key, name, icon, color, CategoryKind.EXPENSE)
    for key, name, icon, color in DEFAULT_INCOME_CATEGORIES:
        adopt(key, name, icon, color, CategoryKind.INCOME)
    if dirty:
        await session.commit()


async def seed_default_account(session: AsyncSession) -> None:
    """Creates one starter account so the Transactions form always has a
    destination to post to, even before the (future) accounts management UI
    ships."""
    existing = await session.execute(select(Account.id).limit(1))
    if existing.first() is not None:
        return

    session.add(
        Account(
            name="Main Account",
            type=AccountType.CHECKING,
            currency=get_settings().default_currency,
            color="#2a78d6",
        )
    )
    await session.commit()


async def seed_default_app_settings(session: AsyncSession) -> None:
    """Ensures the singleton app_settings row (id=1) exists — the migration
    already inserts it, but this makes app boot self-healing if that row is
    ever missing (e.g. a DB restored from a pre-currency-setting backup)."""
    existing = await session.get(AppSettings, 1)
    if existing is not None:
        return

    session.add(AppSettings(id=1, currency=get_settings().default_currency))
    await session.commit()
