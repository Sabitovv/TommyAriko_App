"""remove phone fields

Revision ID: 0002_remove_phone_fields
Revises: 0001_production_warranty_flow
Create Date: 2026-06-17 00:00:00.000000
"""

from __future__ import annotations

from alembic import op

revision = "0002_remove_phone_fields"
down_revision = "0001_production_warranty_flow"
branch_labels = None
depends_on = None


def upgrade() -> None:
    # Убираем UNIQUE-индекс на users.phone
    op.execute("DROP INDEX IF EXISTS ix_users_phone")
    # Делаем поле phone nullable (на случай если были NOT NULL)
    op.execute("ALTER TABLE users ALTER COLUMN phone DROP NOT NULL")
    op.execute("ALTER TABLE audience_leads ALTER COLUMN phone DROP NOT NULL")


def downgrade() -> None:
    op.execute("ALTER TABLE audience_leads ALTER COLUMN phone SET NOT NULL")
    op.execute("ALTER TABLE users ALTER COLUMN phone SET NOT NULL")
    op.execute("CREATE UNIQUE INDEX IF NOT EXISTS ix_users_phone ON users (phone)")
