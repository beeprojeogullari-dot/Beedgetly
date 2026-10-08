from fastapi import FastAPI, HTTPException
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException
from starlette.requests import Request

_DEFAULT_MESSAGES = {
    400: ("bad_request", "Geçersiz istek."),
    401: ("unauthorized", "Oturum gerekli."),
    403: ("forbidden", "Bu işlem için yetkin yok."),
    404: ("not_found", "Kayıt bulunamadı."),
    409: ("conflict", "Kayıt zaten mevcut."),
    422: ("validation_error", "Girilen bilgiler geçersiz."),
}


class AppError(HTTPException):
    def __init__(self, status_code: int, code: str, message: str) -> None:
        super().__init__(status_code=status_code, detail={"code": code, "message": message})


def _body(status_code: int, detail: object) -> dict:
    if isinstance(detail, dict) and "code" in detail and "message" in detail:
        return {"code": detail["code"], "message": detail["message"]}
    code, message = _DEFAULT_MESSAGES.get(status_code, ("error", "Bir hata oluştu."))
    return {"code": code, "message": message}


def install_error_handlers(app: FastAPI) -> None:
    @app.exception_handler(StarletteHTTPException)
    async def http_error(_request: Request, exc: StarletteHTTPException) -> JSONResponse:
        return JSONResponse(
            status_code=exc.status_code,
            content=_body(exc.status_code, exc.detail),
            headers=getattr(exc, "headers", None),
        )

    @app.exception_handler(RequestValidationError)
    async def validation_error(_request: Request, exc: RequestValidationError) -> JSONResponse:
        first = exc.errors()[0] if exc.errors() else {}
        field = ".".join(str(p) for p in first.get("loc", ()) if p not in ("body", "query", "path"))
        raw = str(first.get("msg", ""))
        if first.get("type") == "value_error" and raw.startswith("Value error, "):
            message = raw.removeprefix("Value error, ")
        elif field:
            message = f"Geçersiz alan: {field}."
        else:
            message = "Girilen bilgiler geçersiz."
        return JSONResponse(status_code=422, content={"code": "validation_error", "message": message})
