from typing import Literal

from pydantic import BaseModel, ConfigDict, EmailStr, Field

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
