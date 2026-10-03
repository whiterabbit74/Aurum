#!/usr/bin/env python3
"""Import the bank JSON exports into Aurum's API without third-party packages."""

from __future__ import annotations

import base64
import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

API_URL = os.environ.get("AURUM_API_URL", "https://mktorder.com/moneysjdnfksdjn/api").rstrip("/")
API_USER = os.environ.get("AURUM_API_USER", "aurum")
API_PASSWORD = os.environ.get("AURUM_API_PASSWORD")
BATCH_SIZE = 500


def api(path: str, method: str = "GET", payload: object | None = None) -> object:
    if not API_PASSWORD:
        raise SystemExit("Set AURUM_API_PASSWORD in the environment; never put it in this file.")
    body = None if payload is None else json.dumps(payload).encode()
    request = urllib.request.Request(f"{API_URL}{path}", data=body, method=method)
    token = base64.b64encode(f"{API_USER}:{API_PASSWORD}".encode()).decode()
    request.add_header("Authorization", f"Basic {token}")
    request.add_header("Content-Type", "application/json")
    request.add_header("User-Agent", "Aurum-deploy-import/1.0")
    for attempt in range(3):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                if response.status == 204:
                    return None
                return json.load(response)
        except urllib.error.HTTPError as error:
            detail = error.read().decode(errors="replace")
            raise SystemExit(f"API {method} {path} failed ({error.code}): {detail}") from error
        except urllib.error.URLError:
            if attempt == 2:
                raise
            time.sleep(2 ** attempt)


def rows(path: Path) -> list[dict]:
    value = json.loads(path.read_text())
    if isinstance(value, list):
        return value
    if isinstance(value, dict) and isinstance(value.get("transactions"), list):
        return value["transactions"]
    raise SystemExit(f"{path}: expected a JSON array or an object with transactions")


def dedupe_linked_transfers(source_rows: list[tuple[str, dict]]) -> list[tuple[str, dict]]:
    """Keep one source row for bank exports that contain both sides of a transfer."""
    pairs: dict[tuple, list[tuple[str, dict]]] = {}
    standalone: list[tuple[str, dict]] = []
    for source, row in source_rows:
        transaction_id = row.get("transaction_id") or row.get("id")
        linked_id = row.get("transfer_transaction_id")
        if transaction_id and linked_id:
            key = tuple(sorted((str(transaction_id), str(linked_id))))
            pairs.setdefault(key, []).append((source, row))
            continue
        # Both legs of one transfer, without a shared id, still move each
        # account twice if both are imported as full transfers.
        primary = str(row.get("corrected_primary") or row.get("personal_finance_category_primary") or "").lower()
        detailed = str(row.get("corrected_detailed") or row.get("personal_finance_category_detailed") or "").lower()
        other = row.get("transfer_to_account_id")
        amount = row.get("normalized_amount", row.get("amount"))
        if other and amount is not None and (primary == "transfers" or "credit_card_payment" in detailed):
            leg_key = (
                str(row.get("date") or ""),
                f"{abs(float(amount)):.2f}",
                tuple(sorted((str(row.get("account_id") or ""), str(other)))),
            )
            pairs.setdefault(leg_key, []).append((source, row))
            continue
        standalone.append((source, row))

    selected = standalone[:]
    for candidates in pairs.values():
        negative = [item for item in candidates if float(item[1].get("normalized_amount", item[1].get("amount", 0))) < 0]
        selected.append((negative or candidates)[0])
    return selected


def account_type(value: str | None) -> str:
    return value if value in {"checking", "savings", "credit_card", "cash", "investment", "other"} else "other"


def account_name(row: dict) -> str:
    institution = str(row.get("institution") or "Imported")
    name = str(row.get("account_name") or "Account")
    last4 = str(row.get("last4") or "")
    suffix = f" ···{last4}" if last4 else ""
    return f"{institution} — {name}{suffix}"[:100]


def transfer_target_name(row: dict) -> str | None:
    institution = row.get("transfer_target_institution")
    name = row.get("transfer_target_account_name")
    last4 = row.get("transfer_target_last4")
    if not (institution or name or last4):
        return None
    return account_name({"institution": institution, "account_name": name, "last4": last4})


def category_name(row: dict, income: bool) -> str | None:
    primary = str(row.get("corrected_primary") or row.get("personal_finance_category_primary") or "").lower()
    detailed = str(row.get("corrected_detailed") or row.get("personal_finance_category_detailed") or "").lower()
    if not detailed or primary == "transfers":
        return None
    # The bank's detailed category is the source of truth. We only make it
    # readable for the UI; no local category taxonomy is imposed on imports.
    return detailed.replace("_", " ").title()[:100]


def parent_category_name(row: dict, income: bool) -> str | None:
    primary = str(row.get("corrected_primary") or row.get("personal_finance_category_primary") or "").lower()
    if primary == "transfers":
        return None
    if primary == "income":
        return "Income"
    if primary == "other":
        return "Other Income" if income else "Other Expenses"
    return {
        "bills_utilities": "Housing & Utilities",
        "dining_drinks": "Dining Out",
        "gifts_donations": "Gifts & Donations",
        "health_wellness": "Health & Fitness",
    }.get(primary, primary.replace("_", " ").title() if primary else None)


def normalize(row: dict, source: str, accounts: dict[str, int], categories: dict[tuple[str, str], int]) -> dict | None:
    detailed = str(row.get("corrected_detailed") or row.get("personal_finance_category_detailed") or "").lower()
    name = str(row.get("name") or row.get("merchant_name") or "Imported transaction").strip()
    is_card_payment = "credit_card_payment" in detailed or (
        "payment" in name.lower() and detailed.startswith("transfers_")
    )
    raw_amount = row.get("normalized_amount", row.get("amount"))
    if raw_amount is None:
        return None
    amount = abs(float(raw_amount))
    if amount == 0:
        return None
    has_normalized_amount = "normalized_amount" in row
    raw_value = float(raw_amount)
    # A credit-card payment appears twice in the bank export: the outgoing
    # checking row and the incoming card row. Keep only the outgoing row so a
    # A credit-card payment appears twice in the bank export. Keep only the
    # outgoing row; it remains a transfer even when the destination card is
    # outside this export.
    if is_card_payment:
        target_source_id = row.get("transfer_to_account_id") or transfer_target_name(row)
        if not has_normalized_amount or raw_value >= 0:
            return None
    income = (raw_value >= 0) if has_normalized_amount else raw_value < 0
    primary = str(row.get("corrected_primary") or row.get("personal_finance_category_primary") or "").lower()
    source_account_id = str(row.get("account_id") or account_name(row))
    account_id = accounts[source_account_id]
    target_source_id = row.get("transfer_to_account_id") or transfer_target_name(row)
    is_transfer = is_card_payment or primary == "transfers"
    tx_type = "transfer" if is_transfer else ("income" if income else "expense")
    category = category_name(row, income)
    category_id = None if tx_type == "transfer" or category is None else categories[(tx_type, category)]
    external_id = row.get("transaction_id") or row.get("id")
    marker = (
        f"[import:{external_id}]"
        if external_id
        else f"[import:{source}:{row.get('date')}:{amount:.2f}:{name[:80]}]"
    )
    transfer_marker = f"transfer_direction={'in' if raw_value >= 0 else 'out'} · " if is_transfer else ""
    return {
        "account_id": account_id,
        "category_id": category_id,
        "transfer_account_id": accounts.get(str(target_source_id)) if is_transfer else None,
        "type": tx_type,
        "amount": f"{amount:.2f}",
        "description": name[:255],
        "merchant": str(row.get("merchant_name") or "")[:150] or None,
        "notes": (
            f"{marker} · {source} · "
            f"source_category={row.get('corrected_detailed') or row.get('personal_finance_category_detailed') or 'uncategorized'} · "
            + transfer_marker
            + f"source_record={json.dumps(row, ensure_ascii=False, separators=(',', ':'))}"
        ),
        "date": str(row.get("date") or "")[:10],
    }


def main() -> None:
    if len(sys.argv) < 2:
        raise SystemExit("Usage: AURUM_API_PASSWORD='...' ./deploy/import_transactions.py /path/to/*.json")
    files = [Path(item) for item in sys.argv[1:] if not item.startswith("--")]
    source_rows = dedupe_linked_transfers([(path.name, row) for path in files for row in rows(path)])
    remote_accounts = api("/accounts?include_archived=true")
    accounts = {str(item["name"]): item["id"] for item in remote_accounts}  # type: ignore[index]
    source_accounts = {}
    for source, row in source_rows:
        source_accounts.setdefault(str(row.get("account_id") or account_name(row)), account_name(row))
    for source_id, name in source_accounts.items():
        if name not in accounts:
            item = api("/accounts", "POST", {"name": name, "type": account_type(next(row for source, row in source_rows if str(row.get("account_id") or account_name(row)) == source_id).get("account_type"))})
            accounts[name] = item["id"]  # type: ignore[index]
    accounts_by_source = {source_id: accounts[name] for source_id, name in source_accounts.items()}
    accounts_by_source.update({name: accounts[name] for name in source_accounts.values()})
    categories_remote = api("/categories")
    category_rows = {(item["kind"], item["name"]): item for item in categories_remote}  # type: ignore[index]
    categories = {key: item["id"] for key, item in category_rows.items()}
    category_colors = ["#2a78d6", "#1baf7a", "#eb6834", "#4a3aa7", "#e34948", "#eda100", "#e87ba4", "#008300"]
    next_order = max((int(item.get("sort_order", 0)) for item in categories_remote), default=-1) + 1  # type: ignore[union-attr]
    for _, row in source_rows:
        raw_amount = row.get("normalized_amount", row.get("amount"))
        if raw_amount is None:
            continue
        raw_value = float(raw_amount)
        income = (raw_value >= 0) if "normalized_amount" in row else raw_value < 0
        name = category_name(row, income)
        kind = "income" if income else "expense"
        parent_name = parent_category_name(row, income)
        parent_id = categories.get((kind, parent_name)) if parent_name else None
        if parent_name and parent_id is None:
            parent = api("/categories", "POST", {"name": parent_name, "kind": kind, "icon": "folder", "color": category_colors[next_order % len(category_colors)], "sort_order": next_order})
            parent_id = parent["id"]  # type: ignore[index]
            category_rows[(kind, parent_name)] = parent  # type: ignore[assignment]
            categories[(kind, parent_name)] = parent_id
            next_order += 1
        if name:
            existing = category_rows.get((kind, name))
            if existing is None:
                created = api("/categories", "POST", {"name": name, "kind": kind, "icon": "tag", "color": category_colors[next_order % len(category_colors)], "sort_order": next_order, "parent_id": parent_id})
                category_rows[(kind, name)] = created  # type: ignore[assignment]
                categories[(kind, name)] = created["id"]  # type: ignore[index]
                next_order += 1
            elif parent_id and existing.get("parent_id") != parent_id:
                # Leave the existing category where it is. Reparenting a
                # default that already has children is a 400, and that 400
                # used to abort after earlier batches had already committed.
                pass
    normalized = []
    for source, row in source_rows:
        normalized_row = normalize(row, source, accounts_by_source, categories)
        if normalized_row:
            normalized.append(normalized_row)
    existing: set[str] = set()
    existing_by_marker: dict[str, dict] = {}
    page = 1
    while True:
        response = api(f"/transactions?page={page}&page_size=200&sort=date_desc")
        for item in response["items"]:  # type: ignore[index]
            notes = item.get("notes") or ""
            existing.add(notes)
            if notes.startswith("[import:"):
                existing_by_marker[notes.split(" · ", 1)[0]] = item
        if len(existing) >= response["total"] or not response["items"]:  # type: ignore[index]
            break
        page += 1
    if "--replace" in sys.argv:
        for item in existing_by_marker.values():
            api(f"/transactions/{item['id']}", "DELETE")
        existing.clear()
        existing_by_marker.clear()
    pending = []
    repaired = 0
    for item in normalized:
        marker = item["notes"].split(" · ", 1)[0]
        old = existing_by_marker.get(marker)
        if old is None:
            pending.append(item)
            continue
        # Reconcile only imported rows. This corrects categories after a
        # taxonomy change while leaving manually entered transactions alone.
        desired = {
            "type": item["type"],
            "category_id": item["category_id"],
            "transfer_account_id": item["transfer_account_id"],
            "notes": item["notes"],
        }
        # A type-only patch used to leave transfer_account_id on a non-transfer
        # (or drop the destination off a transfer). The API now rejects that.
        if (
            old.get("type", "").lower() != desired["type"]
            or old.get("category_id") != desired["category_id"]
            or old.get("transfer_account_id") != desired["transfer_account_id"]
        ):
            api(f"/transactions/{old['id']}", "PATCH", desired)
            repaired += 1
    for offset in range(0, len(pending), BATCH_SIZE):
        batch = pending[offset : offset + BATCH_SIZE]
        api("/transactions/bulk", "POST", {"items": batch})
        print(f"imported {min(offset + len(batch), len(pending))}/{len(pending)}")
    print(f"files={len(files)} source_rows={len(source_rows)} skipped={len(source_rows) - len(normalized)} repaired={repaired} created={len(pending)}")


if __name__ == "__main__":
    main()
