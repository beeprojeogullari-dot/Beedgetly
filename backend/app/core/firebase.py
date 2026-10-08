from pathlib import Path

import firebase_admin
from firebase_admin import auth, credentials

from app.core.config import settings

_app: firebase_admin.App | None = None


def init_firebase() -> firebase_admin.App | None:
    global _app
    if _app is not None:
        return _app
    path = Path(settings.firebase_credentials_path)
    if not path.is_file():
        return None
    cred = credentials.Certificate(str(path))
    _app = firebase_admin.initialize_app(cred)
    return _app


def verify_id_token(token: str) -> dict | None:
    app = init_firebase()
    if app is None:
        return None
    try:
        return auth.verify_id_token(token, app=app)
    except Exception:
        return None


def delete_firebase_user(uid: str) -> None:
    app = init_firebase()
    if app is None:
        raise RuntimeError("Firebase is not configured")
    try:
        auth.delete_user(uid, app=app)
    except auth.UserNotFoundError:
        pass
