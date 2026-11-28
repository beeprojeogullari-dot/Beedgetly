"""Record when a user accepted the legal texts at registration.

Existing users keep NULL in every column.

Revision ID: 0010_user_consents
Revises: 0009_gender_binary
"""

import sqlalchemy as sa
from alembic import op

revision = "0010_user_consents"
down_revision = "0009_gender_binary"
branch_labels = None
depends_on = None

COLUMNS = (
    "privacy_notice_accepted_at",
    "explicit_consent_accepted_at",
    "terms_accepted_at",
    "commercial_messages_consent_at",
)


def upgrade() -> None:
    for name in COLUMNS:
        op.add_column("users", sa.Column(name, sa.DateTime(timezone=True), nullable=True))


def downgrade() -> None:
    for name in reversed(COLUMNS):
        op.drop_column("users", name)
