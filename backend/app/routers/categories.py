from uuid import UUID

from fastapi import APIRouter, Response, status

from app.core.db import DbSession
from app.core.errors import AppError
from app.core.security import CurrentUser
from app.models.finance import CategoryKind
from app.schemas.finance import CategoryIn, CategoryOut, CategoryUpdate
from app.services import categories

router = APIRouter(prefix="/categories", tags=["categories"])


def _uuid(value: str) -> UUID:
    try:
        return UUID(value)
    except ValueError:
        raise AppError(404, "not_found", "Kategori bulunamadı.") from None


@router.get("", response_model=list[CategoryOut])
async def list_categories(
    user: CurrentUser,
    db: DbSession,
    kind: CategoryKind | None = None,
) -> list[CategoryOut]:
    rows = await categories.list_categories(db, user, kind)
    return [CategoryOut.model_validate(row) for row in rows]


@router.post("", response_model=CategoryOut, status_code=status.HTTP_201_CREATED)
async def create_category(body: CategoryIn, user: CurrentUser, db: DbSession) -> CategoryOut:
    return CategoryOut.model_validate(await categories.create_category(db, user, body))


@router.put("/{category_id}", response_model=CategoryOut)
async def update_category(category_id: str, body: CategoryUpdate, user: CurrentUser, db: DbSession) -> CategoryOut:
    category = await categories.update_category(db, user, _uuid(category_id), body)
    return CategoryOut.model_validate(category)


@router.delete("/{category_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_category(category_id: str, user: CurrentUser, db: DbSession) -> Response:
    await categories.delete_category(db, user, _uuid(category_id))
    return Response(status_code=status.HTTP_204_NO_CONTENT)
