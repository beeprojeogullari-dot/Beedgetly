import uuid

from pydantic import BaseModel


class AchievementOut(BaseModel):
    id: uuid.UUID
    code: str
    name: str
    description: str
    reward_coins: int
    unlocked: bool
    badge_asset_key: str | None = None


class AchievementList(BaseModel):
    coins: int
    items: list[AchievementOut]


class MilestoneOut(BaseModel):
    id: uuid.UUID
    code: str
    order_index: int
    name: str
    description: str
    price_coins: int
    unlocked: bool
    available: bool


class MilestoneList(BaseModel):
    coins: int
    items: list[MilestoneOut]


class UnlockOut(BaseModel):
    coins: int
    item: MilestoneOut


class AdviceOut(BaseModel):
    id: str
    milestone_level: int
    severity: str
    title: str
    body: str
    locked: bool


class AdviceList(BaseModel):
    disclaimer: str
    items: list[AdviceOut]
