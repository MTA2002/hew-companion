"""Runtime configuration, read from environment variables (12-factor style)."""
import os
from dataclasses import dataclass


@dataclass(frozen=True)
class Settings:
    database_url: str = os.getenv("DATABASE_URL", "sqlite:///./hew_companion.db")
    # OpenAI-compatible chat completions endpoint (works with most LLM gateways).
    llm_base_url: str | None = os.getenv("LLM_BASE_URL")
    llm_api_key: str | None = os.getenv("LLM_API_KEY")
    llm_model: str = os.getenv("LLM_MODEL", "gpt-4o-mini")
    llm_timeout_s: float = float(os.getenv("LLM_TIMEOUT_S", "8"))
    dhis2_base_url: str | None = os.getenv("DHIS2_BASE_URL")
    dhis2_username: str | None = os.getenv("DHIS2_USERNAME")
    dhis2_password: str | None = os.getenv("DHIS2_PASSWORD")
    dhis2_dataset_uid: str = os.getenv("DHIS2_DATASET_UID", "hewMonthly01")
    admin_token: str = os.getenv("ADMIN_TOKEN", "change-me")


settings = Settings()
