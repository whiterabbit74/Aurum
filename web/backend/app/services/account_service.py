"""Account CRUD, plus each account's live balance — summed from its
Transaction rows (income adds, expense subtracts, a transfer moves the
amount from the source account to the destination account) rather than
stored, the same "derive it, don't duplicate it" approach
net_worth_service.py uses for Cash.
"""
from collections import defaultdict
from datetime import date
from decimal import Decimal

from fastapi import HTTPException
from sqlalchemy import delete as sql_delete, exists, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.account import Account
from app.models.enums import TransactionType
from app.models.recurring import RecurringTransaction
from app.models.transaction import Transaction
from app.schemas.account import AccountCreate, AccountUpdate, AccountWithBalance
from app.services.transfer_flow import transfer_delta


async def _account_balances(session: AsyncSession) -> dict[int, Decimal]:
    # Same "as of today" cutoff as net worth. A future-dated opening or
    # transaction stays out of the live balance until that day, so the
    # accounts page and the chart don't disagree.
    today = date.today()
    result = await session.execute(
        select(Transaction.date, Transaction.type, Transaction.amount, Transaction.account_id, Transaction.transfer_account_id, Transaction.notes)
    )
    accounts_result = await session.execute(select(Account.id, Account.opening_balance, Account.opening_balance_date))
    balances: dict[int, Decimal] = defaultdict(Decimal)
    for account_id, opening, opening_date in accounts_result.all():
        if opening_date is None or opening_date <= today:
            balances[account_id] = opening or Decimal("0")
    for tx_date, tx_type, amount, account_id, transfer_account_id, row_notes in result.all():
        if tx_date > today:
            continue
        if tx_type == TransactionType.INCOME:
            balances[account_id] += amount
        elif tx_type == TransactionType.EXPENSE:
            balances[account_id] -= amount
        elif tx_type == TransactionType.TRANSFER:
            delta = transfer_delta(amount, row_notes, transfer_account_id)
            balances[account_id] += delta
            if transfer_account_id is not None:
                balances[transfer_account_id] -= delta
    return balances


def _to_read(account: Account, balance: Decimal) -> AccountWithBalance:
    return AccountWithBalance(
        id=account.id,
        name=account.name,
        type=account.type,
        currency=account.currency,
        color=account.color,
        is_archived=account.is_archived,
        opening_balance=account.opening_balance,
        opening_balance_date=account.opening_balance_date,
        balance=balance,
        balance_is_derived=True,
    )


async def list_accounts(session: AsyncSession, include_archived: bool) -> list[AccountWithBalance]:
    stmt = select(Account).order_by(Account.name)
    if not include_archived:
        stmt = stmt.where(Account.is_archived.is_(False))
    accounts = (await session.execute(stmt)).scalars().all()
    balances = await _account_balances(session)
    return [_to_read(account, balances.get(account.id, Decimal("0"))) for account in accounts]


async def create_account(session: AsyncSession, payload: AccountCreate) -> AccountWithBalance:
    account = Account(**payload.model_dump())
    session.add(account)
    await session.commit()
    await session.refresh(account)
    # No transactions yet, but the opening balance is already part of the
    # derived balance. Returning 0 here made the create response lie.
    balances = await _account_balances(session)
    return _to_read(account, balances.get(account.id, Decimal("0")))


async def update_account(session: AsyncSession, account_id: int, payload: AccountUpdate) -> AccountWithBalance:
    account = await session.get(Account, account_id)
    if account is None:
        raise HTTPException(status_code=404, detail="Account not found")
    for field, value in payload.model_dump(exclude_unset=True).items():
        setattr(account, field, value)
    await session.commit()
    await session.refresh(account)
    balances = await _account_balances(session)
    return _to_read(account, balances.get(account.id, Decimal("0")))


async def delete_account(session: AsyncSession, account_id: int) -> None:
    account = await session.get(Account, account_id)
    if account is None:
        raise HTTPException(status_code=404, detail="Account not found")
    # Deleting the source cascades the transfer away (the other account loses
    # the incoming half). Deleting the destination nulls transfer_account_id
    # and leaves a transfer row the ledger cannot display. Archive instead.
    # One statement, so a transfer committed after the check cannot sneak
    # through and leave a one-sided row behind.
    transfer_exists = exists(
        select(Transaction.id).where(
            Transaction.type == TransactionType.TRANSFER,
            or_(Transaction.account_id == account_id, Transaction.transfer_account_id == account_id),
        )
    )
    recurring_exists = exists(
        select(RecurringTransaction.id).where(
            RecurringTransaction.type == TransactionType.TRANSFER,
            or_(RecurringTransaction.account_id == account_id, RecurringTransaction.transfer_account_id == account_id),
        )
    )
    result = await session.execute(
        sql_delete(Account).where(Account.id == account_id, ~transfer_exists, ~recurring_exists)
    )
    if result.rowcount == 0:
        raise HTTPException(
            status_code=409,
            detail="This account is part of a transfer. Delete those transfers first, or archive the account.",
        )
    await session.commit()
