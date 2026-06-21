"""production warranty flow

Revision ID: 0001_production_warranty_flow
Revises:
Create Date: 2026-06-02 00:00:00.000000
"""

from __future__ import annotations

from alembic import op

revision = "0001_production_warranty_flow"
down_revision = None
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.execute(
        """
        CREATE TABLE IF NOT EXISTS users (
            id VARCHAR(36) PRIMARY KEY,
            full_name VARCHAR(160) NOT NULL,
            phone VARCHAR(40) NOT NULL UNIQUE,
            email VARCHAR(180),
            city VARCHAR(120),
            password_hash VARCHAR(255),
            is_active BOOLEAN NOT NULL DEFAULT TRUE,
            created_at TIMESTAMPTZ DEFAULT now()
        )
        """
    )
    op.execute("ALTER TABLE users ADD COLUMN IF NOT EXISTS password_hash VARCHAR(255)")
    op.execute("ALTER TABLE users ADD COLUMN IF NOT EXISTS is_active BOOLEAN NOT NULL DEFAULT TRUE")
    op.execute("CREATE UNIQUE INDEX IF NOT EXISTS ix_users_phone ON users (phone)")
    op.execute("CREATE INDEX IF NOT EXISTS ix_users_email ON users (email)")

    op.execute(
        """
        CREATE TABLE IF NOT EXISTS admin_users (
            id VARCHAR(36) PRIMARY KEY,
            username VARCHAR(80) NOT NULL UNIQUE,
            password_hash VARCHAR(255) NOT NULL,
            is_active BOOLEAN NOT NULL DEFAULT TRUE,
            created_at TIMESTAMPTZ DEFAULT now()
        )
        """
    )
    op.execute("CREATE UNIQUE INDEX IF NOT EXISTS ix_admin_users_username ON admin_users (username)")

    op.execute(
        """
        CREATE TABLE IF NOT EXISTS products (
            id VARCHAR(36) PRIMARY KEY,
            sku VARCHAR(80) NOT NULL UNIQUE,
            brand VARCHAR(80) NOT NULL,
            name VARCHAR(180) NOT NULL,
            category VARCHAR(120) NOT NULL,
            warranty_months INTEGER NOT NULL DEFAULT 12,
            image_url TEXT
        )
        """
    )
    op.execute("CREATE UNIQUE INDEX IF NOT EXISTS ix_products_sku ON products (sku)")

    op.execute(
        """
        CREATE TABLE IF NOT EXISTS file_assets (
            id VARCHAR(36) PRIMARY KEY,
            owner_user_id VARCHAR(36) REFERENCES users(id),
            filename VARCHAR(240) NOT NULL,
            content_type VARCHAR(120) NOT NULL,
            size INTEGER NOT NULL,
            data BYTEA NOT NULL,
            created_at TIMESTAMPTZ DEFAULT now()
        )
        """
    )
    op.execute("CREATE INDEX IF NOT EXISTS ix_file_assets_owner_user_id ON file_assets (owner_user_id)")

    op.execute(
        """
        CREATE TABLE IF NOT EXISTS warranty_registrations (
            id VARCHAR(36) PRIMARY KEY,
            user_id VARCHAR(36) NOT NULL REFERENCES users(id),
            product_id VARCHAR(36) REFERENCES products(id),
            product_name VARCHAR(180) NOT NULL,
            brand VARCHAR(80),
            serial_number VARCHAR(120) NOT NULL,
            marketplace VARCHAR(80) NOT NULL,
            purchase_city VARCHAR(120) NOT NULL,
            purchase_date DATE NOT NULL,
            receipt_url TEXT,
            review_screenshot_url TEXT,
            review_file_id VARCHAR(36) REFERENCES file_assets(id),
            status VARCHAR(20) NOT NULL DEFAULT 'submitted',
            bonus_points INTEGER NOT NULL DEFAULT 1000,
            note TEXT,
            warranty_number VARCHAR(40) UNIQUE,
            approved_at TIMESTAMPTZ,
            expires_at DATE,
            reviewed_by_admin_id VARCHAR(36) REFERENCES admin_users(id),
            rejection_reason TEXT,
            certificate_file_id VARCHAR(36) REFERENCES file_assets(id),
            created_at TIMESTAMPTZ DEFAULT now()
        )
        """
    )
    op.execute("ALTER TABLE warranty_registrations ADD COLUMN IF NOT EXISTS review_file_id VARCHAR(36)")
    op.execute("ALTER TABLE warranty_registrations ADD COLUMN IF NOT EXISTS warranty_number VARCHAR(40)")
    op.execute("ALTER TABLE warranty_registrations ADD COLUMN IF NOT EXISTS approved_at TIMESTAMPTZ")
    op.execute("ALTER TABLE warranty_registrations ADD COLUMN IF NOT EXISTS expires_at DATE")
    op.execute("ALTER TABLE warranty_registrations ADD COLUMN IF NOT EXISTS reviewed_by_admin_id VARCHAR(36)")
    op.execute("ALTER TABLE warranty_registrations ADD COLUMN IF NOT EXISTS rejection_reason TEXT")
    op.execute("ALTER TABLE warranty_registrations ADD COLUMN IF NOT EXISTS certificate_file_id VARCHAR(36)")
    op.execute("CREATE INDEX IF NOT EXISTS ix_warranty_registrations_user_id ON warranty_registrations (user_id)")
    op.execute("CREATE INDEX IF NOT EXISTS ix_warranty_registrations_serial_number ON warranty_registrations (serial_number)")
    op.execute("CREATE INDEX IF NOT EXISTS ix_warranty_registrations_status ON warranty_registrations (status)")
    op.execute("CREATE UNIQUE INDEX IF NOT EXISTS ix_warranty_registrations_warranty_number ON warranty_registrations (warranty_number)")

    op.execute(
        """
        DO $$
        BEGIN
            IF NOT EXISTS (
                SELECT 1 FROM pg_constraint WHERE conname = 'fk_warranty_review_file_id'
            ) THEN
                ALTER TABLE warranty_registrations
                    ADD CONSTRAINT fk_warranty_review_file_id
                    FOREIGN KEY (review_file_id) REFERENCES file_assets(id);
            END IF;
            IF NOT EXISTS (
                SELECT 1 FROM pg_constraint WHERE conname = 'fk_warranty_reviewed_by_admin_id'
            ) THEN
                ALTER TABLE warranty_registrations
                    ADD CONSTRAINT fk_warranty_reviewed_by_admin_id
                    FOREIGN KEY (reviewed_by_admin_id) REFERENCES admin_users(id);
            END IF;
            IF NOT EXISTS (
                SELECT 1 FROM pg_constraint WHERE conname = 'fk_warranty_certificate_file_id'
            ) THEN
                ALTER TABLE warranty_registrations
                    ADD CONSTRAINT fk_warranty_certificate_file_id
                    FOREIGN KEY (certificate_file_id) REFERENCES file_assets(id);
            END IF;
        END $$;
        """
    )

    op.execute(
        """
        CREATE TABLE IF NOT EXISTS warranty_audit_events (
            id VARCHAR(36) PRIMARY KEY,
            warranty_id VARCHAR(36) NOT NULL REFERENCES warranty_registrations(id),
            admin_user_id VARCHAR(36) REFERENCES admin_users(id),
            from_status VARCHAR(40),
            to_status VARCHAR(40) NOT NULL,
            note TEXT,
            created_at TIMESTAMPTZ DEFAULT now()
        )
        """
    )
    op.execute("CREATE INDEX IF NOT EXISTS ix_warranty_audit_events_warranty_id ON warranty_audit_events (warranty_id)")
    op.execute("CREATE INDEX IF NOT EXISTS ix_warranty_audit_events_admin_user_id ON warranty_audit_events (admin_user_id)")

    op.execute(
        """
        CREATE TABLE IF NOT EXISTS audience_leads (
            id VARCHAR(36) PRIMARY KEY,
            full_name VARCHAR(160) NOT NULL,
            phone VARCHAR(40) NOT NULL,
            email VARCHAR(180),
            source VARCHAR(20) NOT NULL DEFAULT 'warranty',
            interest VARCHAR(180),
            created_at TIMESTAMPTZ DEFAULT now()
        )
        """
    )
    op.execute("CREATE INDEX IF NOT EXISTS ix_audience_leads_phone ON audience_leads (phone)")

    op.execute(
        """
        CREATE TABLE IF NOT EXISTS email_verifications (
            id VARCHAR(36) PRIMARY KEY,
            email VARCHAR(180) NOT NULL,
            code VARCHAR(12) NOT NULL,
            expires_at TIMESTAMPTZ NOT NULL,
            verified_at TIMESTAMPTZ,
            created_at TIMESTAMPTZ DEFAULT now()
        )
        """
    )
    op.execute("CREATE INDEX IF NOT EXISTS ix_email_verifications_email ON email_verifications (email)")
    op.execute("CREATE INDEX IF NOT EXISTS ix_email_verifications_expires_at ON email_verifications (expires_at)")


def downgrade() -> None:
    op.execute("DROP TABLE IF EXISTS warranty_audit_events")
    op.execute("ALTER TABLE warranty_registrations DROP COLUMN IF EXISTS certificate_file_id")
    op.execute("ALTER TABLE warranty_registrations DROP COLUMN IF EXISTS rejection_reason")
    op.execute("ALTER TABLE warranty_registrations DROP COLUMN IF EXISTS reviewed_by_admin_id")
    op.execute("ALTER TABLE warranty_registrations DROP COLUMN IF EXISTS expires_at")
    op.execute("ALTER TABLE warranty_registrations DROP COLUMN IF EXISTS approved_at")
    op.execute("ALTER TABLE warranty_registrations DROP COLUMN IF EXISTS warranty_number")
    op.execute("ALTER TABLE warranty_registrations DROP COLUMN IF EXISTS review_file_id")
    op.execute("DROP TABLE IF EXISTS file_assets")
    op.execute("DROP TABLE IF EXISTS admin_users")
    op.execute("ALTER TABLE users DROP COLUMN IF EXISTS is_active")
    op.execute("ALTER TABLE users DROP COLUMN IF EXISTS password_hash")
