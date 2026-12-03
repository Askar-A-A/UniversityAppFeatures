from sqlalchemy import ForeignKey, String
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base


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


class Campus(Base):
    __tablename__ = "campuses"

    id: Mapped[int] = mapped_column(primary_key=True)
    city: Mapped[str] = mapped_column(String(100))
    university_id: Mapped[int] = mapped_column(ForeignKey("universities.id"))
    country_code: Mapped[str] = mapped_column(ForeignKey("countries.code"))

    university: Mapped[University] = relationship()
    country: Mapped[Country] = relationship()

class Photo(Base):
    __tablename__ = "photos"

    id: Mapped[int] = mapped_column(primary_key=True)
    program_id: Mapped[int] = mapped_column(ForeignKey("programs.id"))
    url: Mapped[str] = mapped_column(String(500))
    position: Mapped[int] = mapped_column(default=0)
    
class Program(Base):
    __tablename__ = "programs"

    id: Mapped[int] = mapped_column(primary_key=True)
    program_name: Mapped[str] = mapped_column(String(200))
    campus_id: Mapped[int] = mapped_column(ForeignKey("campuses.id"))
    field_id: Mapped[str] = mapped_column(ForeignKey("fields.id"))

    qs_subject: Mapped[str | None] = mapped_column(String(200))
    qs_year: Mapped[int | None]
    qs_rank_min: Mapped[int | None]
    qs_rank_max: Mapped[int | None]
    cost_amount: Mapped[int | None]
    cost_currency: Mapped[str | None] = mapped_column(String(3))

    campus: Mapped[Campus] = relationship()
    field: Mapped[FieldOfStudy] = relationship()
    photo_rows: Mapped[list[Photo]] = relationship(order_by=Photo.position)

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
    def qs(self) -> dict | None:
        if self.qs_rank_min is None:
            return None
        return {
            "subject": self.qs_subject,
            "year": self.qs_year,
            "rank": {"min": self.qs_rank_min, "max": self.qs_rank_max},
        }

    @property
    def cost_per_year(self) -> dict | None:
        if self.cost_amount is None:
            return None
        return {"amount": self.cost_amount, "currency": self.cost_currency}

    @property
    def photos(self) -> list[str]:
        return [photo.url for photo in self.photo_rows]