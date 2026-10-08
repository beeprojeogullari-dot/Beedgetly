"""Users and profiles.

Revision ID: 0002_users
Revises: 0001_extensions
"""

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision = "0002_users"
down_revision = "0001_extensions"
branch_labels = None
depends_on = None

gender = postgresql.ENUM("female", "male", "prefer_not", name="gender", create_type=False)
education = postgresql.ENUM(
    "primary", "high_school", "associate", "bachelor", "master", "doctorate",
    name="education",
    create_type=False,
)


def upgrade() -> None:
    gender.create(op.get_bind(), checkfirst=True)
    education.create(op.get_bind(), checkfirst=True)

    op.create_table(
        "users",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, server_default=sa.text("gen_random_uuid()")),
        sa.Column("firebase_uid", sa.String(128), nullable=False, unique=True),
        sa.Column("username", postgresql.CITEXT(), nullable=False, unique=True),
        sa.Column("email", sa.String(320), nullable=False),
        sa.Column("profile_completed", sa.Boolean(), nullable=False, server_default=sa.false()),
        sa.Column("coins", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.CheckConstraint("coins >= 0", name="ck_users_coins_non_negative"),
    )

    op.create_table(
        "user_profiles",
        sa.Column("user_id", postgresql.UUID(as_uuid=True), sa.ForeignKey("users.id", ondelete="CASCADE"), primary_key=True),
        sa.Column("monthly_income", sa.Numeric(14, 2), nullable=False),
        sa.Column("occupation", sa.String(80), nullable=False),
        sa.Column("gender", gender, nullable=False),
        sa.Column("education", education, nullable=False),
        sa.Column("title", sa.String(80), nullable=True),
        sa.Column("age", sa.Integer(), nullable=False),
        sa.Column("city", sa.String(40), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.CheckConstraint("age BETWEEN 13 AND 100", name="ck_user_profiles_age"),
        sa.CheckConstraint("monthly_income >= 0", name="ck_user_profiles_income"),
    )


def downgrade() -> None:
    op.drop_table("user_profiles")
    op.drop_table("users")
    education.drop(op.get_bind(), checkfirst=True)
    gender.drop(op.get_bind(), checkfirst=True)
