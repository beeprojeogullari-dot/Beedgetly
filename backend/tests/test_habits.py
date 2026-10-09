from datetime import timedelta
from decimal import Decimal

import httpx

from app.core.time import today_local
from tests.test_fixed_expenses import profile_body
from tests.test_transactions import money, register


async def test_habits_require_auth_and_seed_system_types(client: httpx.AsyncClient) -> None:
    assert (await client.get("/habits/types")).status_code == 401
    headers = await register(client, "uid-1", "alis")
    types = (await client.get("/habits/types", headers=headers)).json()
    assert [item["name"] for item in types] == [
        "Alkol",
        "Bahis/Kumar",
        "Enerji İçeceği",
        "Fast Food",
        "Sigara",
    ]
    assert all(item["is_system"] for item in types)
    assert types[0]["unit_label"] == "kadeh"


async def test_custom_habit_is_private_and_log_cost_is_quantity_times_price(client: httpx.AsyncClient) -> None:
    owner = await register(client, "uid-1", "kayit")
    other = await register(client, "uid-2", "diger")
    await client.put("/me/profile", json=profile_body("20000.00"), headers=owner)
    created = await client.post(
        "/habits/types",
        json={"name": "Kahve", "icon": "local_cafe", "unit_label": "bardak", "default_unit_cost": "40.00"},
        headers=owner,
    )
    assert created.status_code == 201, created.text
    habit_id = created.json()["id"]
    assert created.json()["is_system"] is False

    hidden = (await client.get("/habits/types", headers=other)).json()
    assert "Kahve" not in [item["name"] for item in hidden]
    clash = await client.post(
        "/habits/types",
        json={"name": "sigara", "icon": "bolt", "unit_label": "paket"},
        headers=owner,
    )
    assert clash.status_code == 409

    today = today_local()
    saved = await client.post(
        "/habits/logs",
        json={"habit_type_id": habit_id, "occurred_on": today.isoformat(), "quantity": "2.50", "unit_cost": "40.00"},
        headers=owner,
    )
    assert saved.status_code == 201, saved.text
    assert money(saved.json()["total_cost"]) == "100.00"
    log_id = saved.json()["id"]

    future = await client.post(
        "/habits/logs",
        json={
            "habit_type_id": habit_id,
            "occurred_on": (today + timedelta(days=1)).isoformat(),
            "quantity": "1",
            "unit_cost": "10",
        },
        headers=owner,
    )
    assert future.status_code == 422

    stolen = await client.delete(f"/habits/logs/{log_id}", headers=other)
    assert stolen.status_code == 404

    edited = await client.put(
        f"/habits/logs/{log_id}",
        json={"habit_type_id": habit_id, "occurred_on": today.isoformat(), "quantity": "1", "unit_cost": "40"},
        headers=owner,
    )
    assert edited.status_code == 200
    assert money(edited.json()["total_cost"]) == "40.00"

    summary = await client.get(
        "/habits/summary",
        params={"period": "day", "anchor": today.isoformat()},
        headers=owner,
    )
    assert summary.status_code == 200, summary.text
    body = summary.json()
    assert money(body["total_cost"]) == "40.00"
    assert money(body["annualized_cost"]) == "480.00"
    assert Decimal(str(body["income_share"])) == Decimal("0.002")
    assert body["by_type"][0]["name"] == "Kahve"
    assert Decimal(str(body["by_type"][0]["share"])) == Decimal("1")
    today_bucket = next(item for item in body["series"] if item["start"] == today.isoformat())
    assert money(today_bucket["cost"]) == "40.00"
    assert money(today_bucket["quantity"]) == "1.00"

    other_summary = await client.get(
        "/habits/summary",
        params={"period": "day", "anchor": today.isoformat()},
        headers=other,
    )
    assert money(other_summary.json()["total_cost"]) == "0.00"
    assert other_summary.json()["income_share"] is None

    removed = await client.delete(f"/habits/logs/{log_id}", headers=owner)
    assert removed.status_code == 204


async def test_year_summary_annualizes_as_the_year_total(client: httpx.AsyncClient) -> None:
    headers = await register(client, "uid-1", "yil")
    types = (await client.get("/habits/types", headers=headers)).json()
    smoking = next(item for item in types if item["name"] == "Sigara")
    today = today_local()
    day = today.replace(month=1, day=15) if today.month > 1 else today.replace(year=today.year - 1, month=1, day=15)
    saved = await client.post(
        "/habits/logs",
        json={
            "habit_type_id": smoking["id"],
            "occurred_on": day.isoformat(),
            "quantity": "1",
            "unit_cost": smoking["default_unit_cost"],
        },
        headers=headers,
    )
    assert saved.status_code == 201, saved.text
    summary = await client.get(
        "/habits/summary",
        params={"period": "month", "anchor": day.isoformat()},
        headers=headers,
    )
    body = summary.json()
    assert len(body["series"]) == 12
    assert body["series"][0]["label"] == "Oca"
    assert money(body["series"][0]["cost"]) == money(smoking["default_unit_cost"])
    assert money(body["total_cost"]) == money(body["annualized_cost"])
    assert money(body["series"][5]["cost"]) == "0.00"
