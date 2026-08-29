from decimal import Decimal

from httpx import AsyncClient

from tests.helpers import money, txn_payload


async def test_net_worth_includes_credit_card_liability(client: AsyncClient, account_id, categories):
    credit = await client.post("/accounts", json={"name": "Credit", "type": "credit_card", "currency": "USD"})
    await client.post(
        "/transactions",
        json=txn_payload(credit.json()["id"], type="expense", amount="100.00", category_id=categories["Groceries"]["id"], date="2022-01-01"),
    )

    response = await client.get("/net-worth/summary", params={"range": "all"})

    assert response.is_success
    assert money(response.json()["current"]) == Decimal("-100.00")
