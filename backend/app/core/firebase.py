from pathlib import Path

import firebase_admin
import httpx
from firebase_admin import auth, credentials
from google.auth.credentials import AnonymousCredentials

from app.core.config import settings

_app: firebase_admin.App | None = None
_admin_credentials = False


def init_firebase() -> firebase_admin.App | None:
    global _app, _admin_credentials
    if _app is not None:
        return _app
    path = Path(settings.firebase_credentials_path)
    if path.is_file():
        cred = credentials.Certificate(str(path))
        _app = firebase_admin.initialize_app(cred)
        _admin_credentials = True
        return _app
    project_id = settings.firebase_project_id.strip()
    if not project_id:
        return None
    # ID token imzası Google'ın açık anahtarıyla doğrulanır; servis hesabı yalnızca
    # kullanıcı silme gibi yönetim çağrıları için gerekir.
    _app = firebase_admin.initialize_app(AnonymousCredentials(), {"projectId": project_id})
    _admin_credentials = False
    return _app


def verify_id_token(token: str) -> dict | None:
    app = init_firebase()
    if app is None:
        return None
    try:
        return auth.verify_id_token(token, app=app)
    except Exception:
        return None


def has_admin_credentials() -> bool:
    init_firebase()
    return _admin_credentials


def ensure_email_user(email: str, password: str) -> str:
    """Create the email user, or reset the password when the account already exists."""
    app = init_firebase()
    if app is None or not _admin_credentials:
        raise RuntimeError("Firebase admin credentials are not configured")
    try:
        user = auth.get_user_by_email(email, app=app)
    except auth.UserNotFoundError:
        created = auth.create_user(email=email, password=password, email_verified=True, app=app)
        return created.uid
    auth.update_user(user.uid, password=password, email_verified=True, app=app)
    return user.uid


def email_user_uid(email: str, password: str) -> str:
    """Resolve the uid of an email/password account, creating it when missing.

    Uses the public client API, so it works without a service account. An existing
    account with a different password cannot be reset this way.
    """
    if has_admin_credentials():
        return ensure_email_user(email, password)
    key = settings.firebase_web_api_key.strip()
    if not key:
        raise RuntimeError("Firebase web API key is not configured")
    body = {"email": email, "password": password, "returnSecureToken": True}
    base = "https://identitytoolkit.googleapis.com/v1/accounts"
    with httpx.Client(timeout=20) as client:
        signed_in = client.post(f"{base}:signInWithPassword", params={"key": key}, json=body)
        if signed_in.status_code == 200:
            return signed_in.json()["localId"]
        signed_up = client.post(f"{base}:signUp", params={"key": key}, json=body)
        if signed_up.status_code == 200:
            return signed_up.json()["localId"]
        reason = signed_up.json().get("error", {}).get("message", signed_up.status_code)
        raise RuntimeError(f"Firebase account could not be resolved: {reason}")


def delete_firebase_user(uid: str) -> None:
    app = init_firebase()
    if app is None or not _admin_credentials:
        raise RuntimeError("Firebase admin credentials are not configured")
    try:
        auth.delete_user(uid, app=app)
    except auth.UserNotFoundError:
        pass
