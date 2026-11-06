"""Limit gender to female and male.

Profiles that chose prefer_not are removed and their owners re-enter onboarding.

Revision ID: 0009_gender_binary
Revises: 0008_unlimited_coins
"""

from alembic import op

revision = "0009_gender_binary"
down_revision = "0008_unlimited_coins"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.execute(
        "UPDATE users SET profile_completed = false "
        "WHERE id IN (SELECT user_id FROM user_profiles WHERE gender = 'prefer_not')"
    )
    op.execute("DELETE FROM user_profiles WHERE gender = 'prefer_not'")
    op.execute("ALTER TYPE gender RENAME TO gender_old")
    op.execute("CREATE TYPE gender AS ENUM ('female', 'male')")
    op.execute(
        "ALTER TABLE user_profiles ALTER COLUMN gender TYPE gender USING gender::text::gender"
    )
    op.execute("DROP TYPE gender_old")


def downgrade() -> None:
    op.execute("ALTER TYPE gender RENAME TO gender_old")
    op.execute("CREATE TYPE gender AS ENUM ('female', 'male', 'prefer_not')")
    op.execute(
        "ALTER TABLE user_profiles ALTER COLUMN gender TYPE gender USING gender::text::gender"
    )
    op.execute("DROP TYPE gender_old")
