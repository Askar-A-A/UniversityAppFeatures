from pydantic import BaseModel, ConfigDict


class OrmModel(BaseModel):
    model_config = ConfigDict(from_attributes=True)


class UniversityOut(OrmModel):
    id: int
    name: str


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


class ProgramOut(OrmModel):
    id: int
    program_name: str
    qs: QsOut | None
    cost_per_year: MoneyOut | None
    photos: list[str]
    university: UniversityOut
    country: CountryOut
    city: str
    field: FieldOut


class CatalogOptionsOut(BaseModel):
    countries: list[CountryOut]
    fields: list[FieldOut]