from sqlalchemy import ForeignKey, String
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base


class University(Base):
    __tablename__ = "universities"

    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(200))

    programs: Mapped[list["Program"]] = relationship(back_populates="university")


class Program(Base):
    __tablename__ = "programs"

    id: Mapped[int] = mapped_column(primary_key=True)
    program_name: Mapped[str] = mapped_column(String(200))
    university_id: Mapped[int] = mapped_column(ForeignKey("universities.id"))  # В БАЗЕ: просто номер

    university: Mapped[University] = relationship(back_populates="programs")  # мост к вузу для Python