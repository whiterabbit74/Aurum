"""add category seed_key

Revision ID: a1c3e8b74d02
Revises: f6a4d8b2e017
Create Date: 2026-10-03 08:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = "a1c3e8b74d02"
down_revision: Union[str, None] = "f6a4d8b2e017"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column("categories", sa.Column("seed_key", sa.String(length=50), nullable=True))
    op.create_unique_constraint("uq_categories_seed_key", "categories", ["seed_key"])


def downgrade() -> None:
    op.drop_constraint("uq_categories_seed_key", "categories", type_="unique")
    op.drop_column("categories", "seed_key")
