from functools import lru_cache
from typing import List

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        case_sensitive=False,
    )

    # ------------------------------------------------------------------ App
    APP_NAME: str = "MatchQuest"
    APP_VERSION: str = "1.0.0"
    ENVIRONMENT: str = "development"
    DEBUG: bool = False

    # ------------------------------------------------------------------ Server
    HOST: str = "0.0.0.0"
    PORT: int = 8000
    ALLOWED_ORIGINS: List[str] = ["*"]

    # ------------------------------------------------------------------ Database
    DATABASE_URL: str = "postgresql+asyncpg://postgres:postgres@localhost:5432/matchquest"
    DATABASE_POOL_SIZE: int = 10
    DATABASE_MAX_OVERFLOW: int = 20
    DATABASE_POOL_TIMEOUT: int = 30

    # ------------------------------------------------------------------ JWT
    JWT_SECRET_KEY: str = "change-this-in-production-use-a-long-random-string"
    JWT_ALGORITHM: str = "HS256"
    JWT_ACCESS_TOKEN_EXPIRE_MINUTES: int = 15
    JWT_REFRESH_TOKEN_EXPIRE_DAYS: int = 30

    # ------------------------------------------------------------------ Google OAuth
    GOOGLE_CLIENT_ID: str = ""
    GOOGLE_CLIENT_SECRET: str = ""

    # ------------------------------------------------------------------ Cloudinary
    CLOUDINARY_CLOUD_NAME: str = ""
    CLOUDINARY_API_KEY: str = ""
    CLOUDINARY_API_SECRET: str = ""
    CLOUDINARY_UPLOAD_PRESET: str = "matchquest_photos"

    # ------------------------------------------------------------------ Firebase (FCM)
    FIREBASE_CREDENTIALS_PATH: str = ""
    FIREBASE_PROJECT_ID: str = ""

    # ------------------------------------------------------------------ Redis
    REDIS_URL: str = "redis://localhost:6379/0"

    # ------------------------------------------------------------------ Limits
    MAX_PHOTOS_PER_USER: int = 6
    DAILY_LIKES_FREE: int = 20
    DAILY_LIKES_PREMIUM: int = 100
    MAX_DISTANCE_KM: int = 500

    # ------------------------------------------------------------------ XP Thresholds
    XP_LEVEL_1: int = 100
    XP_LEVEL_2: int = 250
    XP_LEVEL_3: int = 500
    XP_LEVEL_4: int = 800
    XP_LEVEL_5: int = 1200

    # ------------------------------------------------------------------ Game XP rewards
    XP_THIS_OR_THAT: int = 30
    XP_ICEBREAKER: int = 40
    XP_COMPATIBILITY_QUIZ: int = 60
    XP_EMOJI_CHALLENGE: int = 25
    XP_GUESS_MY_ANSWER: int = 50

    @property
    def is_production(self) -> bool:
        return self.ENVIRONMENT == "production"

    @property
    def is_development(self) -> bool:
        return self.ENVIRONMENT == "development"


@lru_cache
def get_settings() -> Settings:
    return Settings()
