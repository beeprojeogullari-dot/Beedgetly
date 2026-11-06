from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    app_env: str = "dev"
    api_prefix: str = "/api/v1"
    database_url: str = "postgresql+asyncpg://beedgetly:beedgetly@localhost:5432/beedgetly"
    cors_origins: str = "http://localhost,http://127.0.0.1"
    firebase_credentials_path: str = "./firebase-service-account.json"
    firebase_project_id: str = "beedgetly"
    firebase_web_api_key: str = "AIzaSyCF1gVBlFIGPbpANKIhBRpj1iAV8LfYLDQ"
    tz: str = "Europe/Istanbul"
    tcmb_evds_key: str = ""

    streak_max_days: int = 21
    streak_daily_coins: int = 5
    streak_bonus_day7: int = 10
    streak_bonus_day14: int = 20
    streak_bonus_day21: int = 50

    @property
    def cors_origin_list(self) -> list[str]:
        return [item.strip() for item in self.cors_origins.split(",") if item.strip()]


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
