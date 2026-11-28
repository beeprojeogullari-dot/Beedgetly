import re
import uuid
from decimal import Decimal

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.core.cities import CITY_SET
from app.models import Education, Gender

USERNAME_RE = re.compile(r"^[a-zçğıöşü0-9_.]{3,20}$")


def normalize_username(value: str) -> str:
    """Trim, drop a leading @, and lowercase. İ maps to i without a combining dot."""
    value = value.strip().removeprefix("@")
    return value.replace("İ", "i").lower()


def is_valid_username(value: str) -> bool:
    return bool(USERNAME_RE.fullmatch(value))


class UsernameAvailability(BaseModel):
    username: str
    valid: bool
    available: bool


class RegisterIn(BaseModel):
    username: str
    accepted_privacy_notice: bool = Field(False, validate_default=True)
    accepted_explicit_consent: bool = Field(False, validate_default=True)
    accepted_terms: bool = Field(False, validate_default=True)
    commercial_messages: bool = False

    @field_validator("accepted_privacy_notice", "accepted_explicit_consent", "accepted_terms")
    @classmethod
    def _required_consent(cls, value: bool) -> bool:
        if not value:
            raise ValueError(
                "Kayıt için Aydınlatma Metni, Açık Rıza Metni ve Kullanım Koşulları onaylanmalı."
            )
        return value

    @field_validator("username")
    @classmethod
    def _username(cls, value: str) -> str:
        value = normalize_username(value)
        if not is_valid_username(value):
            raise ValueError("Kullanıcı adı 3-20 karakter olmalı; harf, rakam, _ ve . içerebilir.")
        return value


class MeOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    username: str
    email: str
    profile_completed: bool
    coins: int


class ProfileIn(BaseModel):
    monthly_income: Decimal = Field(ge=0, max_digits=14, decimal_places=2)
    occupation: str = Field(min_length=2, max_length=80)
    gender: Gender
    education: Education
    title: str | None = Field(default=None, max_length=80)
    age: int = Field(ge=13, le=100)
    city: str

    @field_validator("occupation")
    @classmethod
    def _occupation(cls, value: str) -> str:
        value = value.strip()
        if len(value) < 2:
            raise ValueError("Meslek en az 2 karakter olmalı.")
        return value

    @field_validator("title")
    @classmethod
    def _title(cls, value: str | None) -> str | None:
        if value is None:
            return None
        value = value.strip()
        return value or None

    @field_validator("city")
    @classmethod
    def _city(cls, value: str) -> str:
        value = value.strip()
        if value not in CITY_SET:
            raise ValueError("Geçerli bir il seçmelisin.")
        return value


class ProfileOut(ProfileIn):
    model_config = ConfigDict(from_attributes=True)
