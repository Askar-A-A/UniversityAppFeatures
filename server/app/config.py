from pydantic_settings import BaseSettings


class Settings(BaseSettings):
    database_url: str
    secret_key: str  # подпись токенов; только в .env, не в коде
    token_expire_days: int = 7


settings = Settings()
