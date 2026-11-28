from datetime import date

from fastapi import APIRouter, Query

from app.core.db import DbSession
from app.core.security import CurrentUser
from app.schemas.reports import InvestmentReturns, ReportPeriod, ReportSummary, TcmbIndicators
from app.services import investments, reports, tcmb

router = APIRouter(prefix="/reports", tags=["reports"])


@router.get("/summary", response_model=ReportSummary)
async def report_summary(
    user: CurrentUser,
    db: DbSession,
    period: ReportPeriod = Query(description="week, month veya year"),
    anchor: date = Query(description="Dönemin içindeki herhangi bir gün (YYYY-MM-DD)"),
) -> ReportSummary:
    return await reports.summary(db, user, period, anchor)


@router.get("/indicators", response_model=TcmbIndicators)
async def report_indicators(user: CurrentUser) -> TcmbIndicators:
    del user
    return await tcmb.current_indicators()


@router.get("/investments", response_model=InvestmentReturns)
async def report_investments(user: CurrentUser) -> InvestmentReturns:
    del user
    return await investments.current_returns()
