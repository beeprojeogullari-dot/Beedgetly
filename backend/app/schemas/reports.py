import enum
import uuid
from datetime import date
from decimal import Decimal

from pydantic import BaseModel


class ReportPeriod(str, enum.Enum):
    week = "week"
    month = "month"
    year = "year"


class ReportBucket(BaseModel):
    label: str
    start: date
    end: date
    income: Decimal
    expense: Decimal


class CategorySlice(BaseModel):
    category_id: uuid.UUID
    name: str
    color: str
    amount: Decimal
    share: Decimal


class TcmbIndicators(BaseModel):
    usd: Decimal
    eur: Decimal
    fx_date: date
    inflation_percent: Decimal
    inflation_month: date
    policy_rate: Decimal
    rate_date: date
    # Percent change against the value about one month earlier. None when unknown.
    usd_change: Decimal | None = None
    eur_change: Decimal | None = None
    rate_change: Decimal | None = None
    # Monthly inflation minus the previous month's monthly inflation, in points.
    inflation_change: Decimal | None = None


class PricePoint(BaseModel):
    date: date
    value: Decimal


class InvestmentReturn(BaseModel):
    code: str
    name: str
    change: Decimal | None
    start_date: date | None
    end_date: date | None
    history: list[PricePoint] = []


class InvestmentReturns(BaseModel):
    items: list[InvestmentReturn]


class ReportSummary(BaseModel):
    period: ReportPeriod
    anchor: date
    start: date
    end: date
    income: Decimal
    expense: Decimal
    net: Decimal
    savings_rate: Decimal | None
    series: list[ReportBucket]
    net_series: list[Decimal]
    expense_categories: list[CategorySlice]
    income_categories: list[CategorySlice]
