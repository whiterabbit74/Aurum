"""Direction for imported transfers whose other account is unavailable."""
from __future__ import annotations

import re
from decimal import Decimal

from app.models.enums import TransactionType

# The marker is a token written by the importer (`transfer_direction=in · …`),
# not a substring that can hide inside a person's note.
_TRANSFER_DIRECTION_IN = re.compile(r"(?:^|[^\w])transfer_direction=in(?:$|[^\w])")


def transfer_delta(amount: Decimal, notes: str | None, transfer_account_id: int | None = None) -> Decimal:
    """Return the signed account movement; legacy transfers default outgoing.

    The import marker only applies to a one-sided row. A real second account
    already carries the opposite leg, so a note that happens to contain the
    token must not flip both sides.
    """
    if transfer_account_id is not None:
        return -amount
    return amount if notes and _TRANSFER_DIRECTION_IN.search(notes) else -amount


def ensure_transfer_shape(
    tx_type: TransactionType,
    account_id: int,
    transfer_account_id: int | None,
    category_id: int | None,
    notes: str | None,
) -> None:
    """Same rules as a new transfer. Raises ValueError so callers can turn it
    into a 400 before the row is committed. Reads do not use this: a row that
    is already broken must not take down the whole transaction list."""
    if tx_type == TransactionType.TRANSFER and not transfer_account_id and "transfer_direction=" not in (notes or ""):
        raise ValueError("transfer_account_id is required for manual transfer transactions")
    if tx_type == TransactionType.TRANSFER and transfer_account_id == account_id:
        raise ValueError("transfer_account_id must differ from account_id")
    if tx_type != TransactionType.TRANSFER and transfer_account_id:
        raise ValueError("transfer_account_id is only valid for transfer transactions")
    if tx_type == TransactionType.TRANSFER and category_id:
        raise ValueError("category_id is not valid for transfer transactions")
