from pydantic_settings import BaseSettings, SettingsConfigDict

class Settings(BaseSettings):
    postgres_password: str
    db_port: int = 5434

    model_config = SettingsConfigDict(
        env_file=".env",
        extra="ignore"
    )

    @property
    def database_url(self) -> str:
        return (
            f"postgresql+psycopg://postgres:"
            f"{self.postgres_password}"
            f"@localhost:{self.db_port}/clinic"
        )

settings = Settings()