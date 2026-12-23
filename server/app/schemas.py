from datetime import datetime
from typing import Annotated, Literal

from pydantic import BaseModel, ConfigDict, EmailStr, Field, StringConstraints

ModeCategory = Literal["smooth", "balanced", "focused"]


class OrmModel(BaseModel):
    model_config = ConfigDict(from_attributes=True)


class UniversityOut(OrmModel):
    id: int
    name: str


class UniversityDetailOut(UniversityOut):
    website: str | None


class CountryOut(OrmModel):
    code: str
    name: str


class FieldOut(OrmModel):
    id: str
    name: str


class RangeOut(BaseModel):
    min: int
    max: int


class QsOut(BaseModel):
    subject: str | None
    year: int | None
    rank: RangeOut


class MoneyOut(BaseModel):
    amount: int
    currency: str


class VibeOut(BaseModel):
    title: str
    imdb_url: str | None


class SeasonOut(BaseModel):
    name: str
    months: int
    avg_temp_c: float


class LifeOut(BaseModel):
    seasons: list[SeasonOut]
    nature: list[str]
    city_type: str | None
    campus: str | None
    housing: Literal["guaranteed", "not_guaranteed"] | None
    vibe: VibeOut | None


class ModeOut(BaseModel):
    category: ModeCategory | None
    study_hours_per_week: int | None
    holidays_weeks_per_year: int | None
    duration_years: int | None


class AdmissionOut(OrmModel):
    code: str
    label: str
    value: str | None


class CostOut(BaseModel):
    tuition: MoneyOut | None
    food_transport: MoneyOut | None
    housing: MoneyOut | None
    total: MoneyOut | None


class ProgramBaseOut(OrmModel):
    """Общее для списка и карточки."""

    id: int
    program_name: str
    degree: str | None
    country: CountryOut
    city: str
    field: FieldOut
    photos: list[str]
    qs: QsOut | None


class ProgramOut(ProgramBaseOut):
    """Короткая карточка в выдаче."""

    university: UniversityOut
    vibe: VibeOut | None
    mode: ModeCategory | None
    cost_per_year: MoneyOut | None


class ProgramDetailOut(ProgramBaseOut):
    """Полная карточка: GET /programs/{id}."""

    university: UniversityDetailOut
    apply_url: str | None
    life: LifeOut
    # в JSON поле называется mode, а берётся из Program.mode_details
    mode: ModeOut = Field(validation_alias="mode_details")
    alumni: list[str]
    future: list[str]
    admission: list[AdmissionOut]
    cost: CostOut


class ProgramListOut(BaseModel):
    total_programs: int
    total_universities: int
    limit: int
    offset: int
    items: list[ProgramOut]


class CatalogOptionsOut(BaseModel):
    countries: list[CountryOut]
    fields: list[FieldOut]


# ---------- auth ----------


class RegisterIn(BaseModel):
    email: EmailStr
    username: str = Field(min_length=3, max_length=30, pattern=r"^[A-Za-z0-9_]+$")
    password: str = Field(min_length=8, max_length=128)


class LoginIn(BaseModel):
    email: EmailStr
    password: str = Field(max_length=128)


class UserOut(OrmModel):
    id: int
    email: str
    username: str


class TokenOut(BaseModel):
    access_token: str
    token_type: Literal["bearer"] = "bearer"
    user: UserOut


# ---------- boards (STUB: данные в памяти сервера) ----------

BoardName = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=100)]
NoteText = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=1000)]


class BoardNameIn(BaseModel):
    name: BoardName


class BoardItemIn(BaseModel):
    program_id: int


class NoteIn(BaseModel):
    text: NoteText


class MemberIn(BaseModel):
    username: str


class MemberOut(BaseModel):
    id: int
    username: str


class NoteOut(BaseModel):
    id: int
    author: MemberOut
    text: str
    created_at: datetime


class BoardRefOut(BaseModel):
    id: int
    name: str
    is_system: bool


class BoardSummaryOut(BoardRefOut):
    item_count: int
    covers: list[str]  # до 4 фото для коллажа
    role: Literal["owner", "member"]


class BoardsOut(BaseModel):
    saved: BoardSummaryOut
    boards: list[BoardSummaryOut]


class BoardItemOut(BaseModel):
    program: ProgramOut
    added_at: datetime
    notes: list[NoteOut]


class BoardDetailOut(BoardSummaryOut):
    owner: MemberOut
    members: list[MemberOut]
    items: list[BoardItemOut]


class CompareOut(BaseModel):
    board_id: int
    # в том порядке, в каком запрошены: порядок колонок не меняется
    programs: list[ProgramDetailOut]
