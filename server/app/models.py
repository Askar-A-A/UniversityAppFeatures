from datetime import datetime

from sqlalchemy import (
    JSON,
    DateTime,
    ForeignKey,
    ForeignKeyConstraint,
    Index,
    String,
    func,
    text,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base


def json_list() -> Mapped[list]:
    """Колонка-список: всегда [], никогда null (так в контракте)."""
    return mapped_column(JSON, default=list, server_default=text("'[]'"))


class User(Base):
    __tablename__ = "users"

    id: Mapped[int] = mapped_column(primary_key=True)
    # email и username хранятся в нижнем регистре; unique держит сама база
    email: Mapped[str] = mapped_column(String(254), unique=True)
    username: Mapped[str] = mapped_column(String(30), unique=True)
    password_hash: Mapped[str] = mapped_column(String(255))
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now()
    )


class Board(Base):
    __tablename__ = "boards"
    # у пользователя только одна системная доска Saved: следит сама база
    __table_args__ = (
        Index(
            "uq_boards_one_saved_per_owner",
            "owner_id",
            unique=True,
            postgresql_where=text("is_system"),
            sqlite_where=text("is_system"),
        ),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    owner_id: Mapped[int] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), index=True
    )
    name: Mapped[str] = mapped_column(String(100))
    is_system: Mapped[bool] = mapped_column(default=False)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now()
    )


class BoardItem(Base):
    """Программа на доске. Составной ключ не даёт добавить её дважды."""

    __tablename__ = "board_items"

    board_id: Mapped[int] = mapped_column(
        ForeignKey("boards.id", ondelete="CASCADE"), primary_key=True
    )
    program_id: Mapped[int] = mapped_column(
        ForeignKey("programs.id", ondelete="CASCADE"), primary_key=True
    )
    added_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))


class BoardMember(Base):
    __tablename__ = "board_members"

    board_id: Mapped[int] = mapped_column(
        ForeignKey("boards.id", ondelete="CASCADE"), primary_key=True
    )
    user_id: Mapped[int] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), primary_key=True, index=True
    )


class BoardNote(Base):
    __tablename__ = "board_notes"
    # заметка привязана к программе НА доске: убрали программу, ушли и заметки
    __table_args__ = (
        ForeignKeyConstraint(
            ["board_id", "program_id"],
            ["board_items.board_id", "board_items.program_id"],
            ondelete="CASCADE",
        ),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    board_id: Mapped[int] = mapped_column(index=True)
    program_id: Mapped[int]
    author_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    text: Mapped[str] = mapped_column(String(1000))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))


class Country(Base):
    __tablename__ = "countries"

    code: Mapped[str] = mapped_column(String(2), primary_key=True)
    name: Mapped[str] = mapped_column(String(100))


class FieldOfStudy(Base):
    __tablename__ = "fields"

    id: Mapped[str] = mapped_column(String(50), primary_key=True)
    name: Mapped[str] = mapped_column(String(100))


class University(Base):
    __tablename__ = "universities"

    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(200))
    website: Mapped[str | None] = mapped_column(String(500))


class Campus(Base):
    __tablename__ = "campuses"

    id: Mapped[int] = mapped_column(primary_key=True)
    city: Mapped[str] = mapped_column(String(100))
    university_id: Mapped[int] = mapped_column(ForeignKey("universities.id"))
    country_code: Mapped[str] = mapped_column(ForeignKey("countries.code"))

    # Life: климат и город относятся к кампусу, а не к программе
    seasons: Mapped[list] = json_list()
    nature: Mapped[list] = json_list()
    city_type: Mapped[str | None] = mapped_column(String(100))
    description: Mapped[str | None] = mapped_column(String(200))

    university: Mapped[University] = relationship()
    country: Mapped[Country] = relationship()


class Photo(Base):
    __tablename__ = "photos"

    id: Mapped[int] = mapped_column(primary_key=True)
    program_id: Mapped[int] = mapped_column(ForeignKey("programs.id"))
    url: Mapped[str] = mapped_column(String(500))
    position: Mapped[int] = mapped_column(default=0)


class AdmissionRequirement(Base):
    __tablename__ = "admission_requirements"

    id: Mapped[int] = mapped_column(primary_key=True)
    program_id: Mapped[int] = mapped_column(ForeignKey("programs.id"))
    code: Mapped[str] = mapped_column(String(50))
    label: Mapped[str] = mapped_column(String(100))
    value: Mapped[str | None] = mapped_column(String(200))  # что показать
    numeric_value: Mapped[float | None]  # по чему фильтровать (IELTS, SAT)
    position: Mapped[int] = mapped_column(default=0)


class Program(Base):
    __tablename__ = "programs"

    id: Mapped[int] = mapped_column(primary_key=True)
    program_name: Mapped[str] = mapped_column(String(200))
    campus_id: Mapped[int] = mapped_column(ForeignKey("campuses.id"))
    field_id: Mapped[str] = mapped_column(ForeignKey("fields.id"))
    degree: Mapped[str | None] = mapped_column(String(20))
    apply_url: Mapped[str | None] = mapped_column(String(500))

    qs_subject: Mapped[str | None] = mapped_column(String(200))
    qs_year: Mapped[int | None]
    qs_rank_min: Mapped[int | None]
    qs_rank_max: Mapped[int | None]

    # стоимость за год, всё в одной валюте
    cost_tuition: Mapped[int | None]
    cost_food_transport: Mapped[int | None]
    cost_housing: Mapped[int | None]
    cost_currency: Mapped[str | None] = mapped_column(String(3))

    mode: Mapped[str | None] = mapped_column(String(20))
    study_hours_per_week: Mapped[int | None]
    holidays_weeks_per_year: Mapped[int | None]
    duration_years: Mapped[int | None]

    housing: Mapped[str | None] = mapped_column(String(20))
    vibe_title: Mapped[str | None] = mapped_column(String(200))
    vibe_imdb_url: Mapped[str | None] = mapped_column(String(500))
    alumni: Mapped[list] = json_list()
    future: Mapped[list] = json_list()

    campus: Mapped[Campus] = relationship()
    field: Mapped[FieldOfStudy] = relationship()
    photo_rows: Mapped[list[Photo]] = relationship(order_by=Photo.position)
    admission: Mapped[list[AdmissionRequirement]] = relationship(
        order_by=AdmissionRequirement.position
    )

    # ---- всё ниже: сборка кусков для JSON ----

    @property
    def university(self) -> University:
        return self.campus.university

    @property
    def country(self) -> Country:
        return self.campus.country

    @property
    def city(self) -> str:
        return self.campus.city

    @property
    def photos(self) -> list[str]:
        return [photo.url for photo in self.photo_rows]

    @property
    def qs(self) -> dict | None:
        if self.qs_rank_min is None:
            return None
        return {
            "subject": self.qs_subject,
            "year": self.qs_year,
            "rank": {"min": self.qs_rank_min, "max": self.qs_rank_max},
        }

    def _money(self, amount: int | None) -> dict | None:
        if amount is None or self.cost_currency is None:
            return None
        return {"amount": amount, "currency": self.cost_currency}

    @property
    def cost_per_year(self) -> dict | None:
        """Итог. Если хоть одной части нет, итога нет: неполная сумма врёт."""
        parts = (self.cost_tuition, self.cost_food_transport, self.cost_housing)
        if any(part is None for part in parts):
            return None
        return self._money(sum(parts))

    @property
    def cost(self) -> dict:
        return {
            "tuition": self._money(self.cost_tuition),
            "food_transport": self._money(self.cost_food_transport),
            "housing": self._money(self.cost_housing),
            "total": self.cost_per_year,
        }

    @property
    def vibe(self) -> dict | None:
        if self.vibe_title is None:
            return None
        return {"title": self.vibe_title, "imdb_url": self.vibe_imdb_url}

    @property
    def life(self) -> dict:
        return {
            "seasons": self.campus.seasons,
            "nature": self.campus.nature,
            "city_type": self.campus.city_type,
            "campus": self.campus.description,
            "housing": self.housing,
            "vibe": self.vibe,
        }

    @property
    def mode_details(self) -> dict:
        return {
            "category": self.mode,
            "study_hours_per_week": self.study_hours_per_week,
            "holidays_weeks_per_year": self.holidays_weeks_per_year,
            "duration_years": self.duration_years,
        }
