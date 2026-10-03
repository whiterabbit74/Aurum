from decimal import Decimal

from app.services.transfer_flow import transfer_delta


def test_imported_transfer_direction_is_signed():
    assert transfer_delta(Decimal("14000"), "transfer_direction=out") == Decimal("-14000")
    assert transfer_delta(Decimal("1000"), "transfer_direction=in") == Decimal("1000")
    assert transfer_delta(Decimal("50"), None) == Decimal("-50")
    assert transfer_delta(Decimal("100"), "see transfer_direction=in", 2) == Decimal("-100")
