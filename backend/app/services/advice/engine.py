from dataclasses import dataclass
from datetime import date
from decimal import ROUND_HALF_UP, Decimal

from app.services.advice.templates import CATALOG, DAILY_TIPS, DISCLAIMER, LITERACY_NOTES, TEMPLATES

_CENT = Decimal("0.01")


@dataclass(frozen=True)
class Snapshot:
    recorded_income: Decimal
    expense: Decimal
    savings_rate: Decimal | None
    top_category: str | None
    top_share: Decimal | None
    fixed_ratio: Decimal | None
    habit_share: Decimal | None
    habit_yearly: Decimal
    emergency_target: Decimal
    emergency_saved: Decimal
    trend_category: str | None
    trend_change: Decimal | None


@dataclass(frozen=True)
class Advice:
    id: str
    milestone_level: int
    severity: str
    title: str
    body: str
    locked: bool


def _tl(value: Decimal) -> str:
    quantized = value.quantize(_CENT, rounding=ROUND_HALF_UP)
    sign = "-" if quantized < 0 else ""
    quantized = abs(quantized)
    whole, frac = f"{quantized:.2f}".split(".")
    groups: list[str] = []
    while whole:
        groups.append(whole[-3:])
        whole = whole[:-3]
    return sign + ".".join(reversed(groups)) + "," + frac


def _pct(value: Decimal) -> str:
    return str(int((value * 100).quantize(Decimal("1"), rounding=ROUND_HALF_UP)))


def render(snapshot: Snapshot, open_level: int, locked_names: list[tuple[int, str]], day: date) -> list[Advice]:
    """Advice the user can read, then one locked preview per closed level."""
    items: list[Advice] = [
        Advice(
            id="daily-tip",
            milestone_level=0,
            severity="info",
            title="Günün notu",
            body=DAILY_TIPS[day.toordinal() % len(DAILY_TIPS)],
            locked=False,
        )
    ]
    if open_level >= 1:
        items.extend(_level_one(snapshot))
    if open_level >= 2:
        items.extend(_level_two(snapshot))
    if open_level >= 3:
        items.extend(_level_three(snapshot))
    if open_level >= 4:
        items.extend(_level_four(snapshot))
    if open_level >= 5:
        note = LITERACY_NOTES[day.toordinal() % len(LITERACY_NOTES)]
        items.append(
            Advice(
                id="literacy",
                milestone_level=5,
                severity="info",
                title=TEMPLATES["literacy_title"],
                body=note,
                locked=False,
            )
        )
    for level, name in locked_names:
        if level <= open_level:
            continue
        items.append(
            Advice(
                id=f"locked-{level}",
                milestone_level=level,
                severity="info",
                title=TEMPLATES["locked_title"].format(name=name),
                body="",
                locked=True,
            )
        )
    items.extend(
        Advice(code, 0, "info", title, body, False) for code, title, body in CATALOG
    )
    return items


def _level_one(snapshot: Snapshot) -> list[Advice]:
    found: list[Advice] = []
    income = snapshot.recorded_income
    if snapshot.expense > income:
        over = snapshot.expense - income
        if snapshot.top_category:
            body = TEMPLATES["overspend_body"].format(
                over=_tl(over),
                category=snapshot.top_category,
                share=_pct(snapshot.top_share or Decimal("0")),
            )
        else:
            body = TEMPLATES["overspend_body_plain"].format(over=_tl(over))
        found.append(
            Advice("overspend", 1, "warning", TEMPLATES["overspend_title"], body, False)
        )
    if snapshot.top_category and snapshot.top_share is not None and snapshot.top_share > Decimal("0.40"):
        found.append(
            Advice(
                "category-share",
                1,
                "warning",
                TEMPLATES["share_title"],
                TEMPLATES["share_body"].format(share=_pct(snapshot.top_share), category=snapshot.top_category),
                False,
            )
        )
    if snapshot.savings_rate is not None and snapshot.savings_rate >= Decimal("0.20"):
        found.append(
            Advice(
                "saving-rate",
                1,
                "positive",
                TEMPLATES["saving_title"],
                TEMPLATES["saving_body"].format(ratio=_pct(snapshot.savings_rate)),
                False,
            )
        )
    return found


def _level_two(snapshot: Snapshot) -> list[Advice]:
    target = snapshot.emergency_target
    if target <= 0 or snapshot.emergency_saved >= target:
        return []
    ratio = snapshot.emergency_saved / target
    return [
        Advice(
            "emergency-buffer",
            2,
            "info",
            TEMPLATES["buffer_title"],
            TEMPLATES["buffer_body"].format(target=_tl(target), ratio=_pct(ratio)),
            False,
        )
    ]


def _level_three(snapshot: Snapshot) -> list[Advice]:
    if snapshot.fixed_ratio is None or snapshot.fixed_ratio <= Decimal("0.50"):
        return []
    return [
        Advice(
            "fixed-ratio",
            3,
            "warning",
            TEMPLATES["fixed_title"],
            TEMPLATES["fixed_body"].format(ratio=_pct(snapshot.fixed_ratio)),
            False,
        )
    ]


def _level_four(snapshot: Snapshot) -> list[Advice]:
    found: list[Advice] = []
    if snapshot.habit_share is not None and snapshot.habit_share > Decimal("0.05"):
        found.append(
            Advice(
                "habit-share",
                4,
                "info",
                TEMPLATES["habit_title"],
                TEMPLATES["habit_body"].format(ratio=_pct(snapshot.habit_share), yearly=_tl(snapshot.habit_yearly)),
                False,
            )
        )
    if snapshot.trend_category and snapshot.trend_change is not None and snapshot.trend_change > 0:
        found.append(
            Advice(
                "category-trend",
                4,
                "warning",
                TEMPLATES["trend_title"],
                TEMPLATES["trend_body"].format(category=snapshot.trend_category, change=_pct(snapshot.trend_change)),
                False,
            )
        )
    return found


def disclaimer() -> str:
    return DISCLAIMER
