"""Direction for imported transfers whose other account is unavailable."""
from __future__ import annotations
from decimal import Decimal


def transfer_delta(amount: Decimal, notes: str | None) -> Decimal:
    """Return the signed account movement; legacy transfers default outgoing."""
    return amount if notes and "transfer_direction=in" in notes else -amount
