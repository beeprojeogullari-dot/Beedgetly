import enum
import uuid
from datetime import datetime
from decimal import Decimal

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    DateTime,
    Enum,
    ForeignKey,
    Integer,
    Numeric,
    String,
    func,
)
from sqlalchemy.dialects.postgresql import CITEXT, UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base, CreatedAt, UUIDPk


class Gender(str, enum.Enum):
    female = "female"
    male = "male"


class Education(str, enum.Enum):
    primary = "primary"
    high_school = "high_school"
    associate = "associate"
    bachelor = "bachelor"
    master = "master"
    doctorate = "doctorate"


class User(UUIDPk, CreatedAt, Base):
    __tablename__ = "users"
    __table_args__ = (CheckConstraint("coins >= 0", name="ck_users_coins_non_negative"),)

    firebase_uid: Mapped[str] = mapped_column(String(128), unique=True, nullable=False)
    username: Mapped[str] = mapped_column(CITEXT, unique=True, nullable=False)
    email: Mapped[str] = mapped_column(String(320), nullable=False)
    profile_completed: Mapped[bool] = mapped_column(Boolean, nullable=False, server_default="false")
    coins: Mapped[int] = mapped_column(Integer, nullable=False, server_default="0")
    unlimited_coins: Mapped[bool] = mapped_column(Boolean, nullable=False, server_default="false", default=False)
    privacy_notice_accepted_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    explicit_consent_accepted_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    terms_accepted_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    commercial_messages_consent_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))

    profile: Mapped["UserProfile | None"] = relationship(
        back_populates="user", uselist=False, cascade="all, delete-orphan", passive_deletes=True
    )


class UserProfile(Base):
    __tablename__ = "user_profiles"
    __table_args__ = (
        CheckConstraint("age BETWEEN 13 AND 100", name="ck_user_profiles_age"),
        CheckConstraint("monthly_income >= 0", name="ck_user_profiles_income"),
    )

    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), primary_key=True
    )
    monthly_income: Mapped[Decimal] = mapped_column(Numeric(14, 2), nullable=False)
    occupation: Mapped[str] = mapped_column(String(80), nullable=False)
    gender: Mapped[Gender] = mapped_column(Enum(Gender, name="gender"), nullable=False)
    education: Mapped[Education] = mapped_column(Enum(Education, name="education"), nullable=False)
    title: Mapped[str | None] = mapped_column(String(80), nullable=True)
    age: Mapped[int] = mapped_column(Integer, nullable=False)
    city: Mapped[str] = mapped_column(String(40), nullable=False)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), nullable=False
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), onupdate=func.now(), nullable=False
    )

    user: Mapped[User] = relationship(back_populates="profile")
