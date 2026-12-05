from typing import Literal

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import distinct, func, select
from sqlalchemy.orm import Session, joinedload, selectinload

from app.database import get_db
from app.models import (
    AdmissionRequirement,
    Campus,
    Country,
    FieldOfStudy,
    Program,
    University,
)
from app.schemas import (
    CatalogOptionsOut,
    ModeCategory,
    ProgramDetailOut,
    ProgramListOut,
)

router = APIRouter(tags=["catalog"])

LOAD = (
    joinedload(Program.campus).joinedload(Campus.university),
    joinedload(Program.campus).joinedload(Campus.country),
    joinedload(Program.field),
    selectinload(Program.photo_rows),
)

# итоговая стоимость в SQL: если хоть одна часть NULL, сумма тоже NULL
TOTAL_COST = Program.cost_tuition + Program.cost_food_transport + Program.cost_housing

SortOption = Literal[
    "qs_asc", "qs_desc", "name_asc", "name_desc", "cost_asc", "cost_desc"
]

SORT_ORDER = {
    "qs_asc": Program.qs_rank_min.asc(),
    "qs_desc": Program.qs_rank_min.desc(),
    "name_asc": University.name.asc(),
    "name_desc": University.name.desc(),
    "cost_asc": TOTAL_COST.asc(),
    "cost_desc": TOTAL_COST.desc(),
}


def requirement_within(code: str, my_score: float):
    """Программы, где требуемый балл не выше моего."""
    return Program.admission.any(
        (AdmissionRequirement.code == code)
        & (AdmissionRequirement.numeric_value <= my_score)
    )


@router.get("/catalog/options", response_model=CatalogOptionsOut)
def catalog_options(db: Session = Depends(get_db)):
    return {
        "countries": db.scalars(select(Country).order_by(Country.name)).all(),
        "fields": db.scalars(select(FieldOfStudy).order_by(FieldOfStudy.name)).all(),
    }


@router.get("/programs", response_model=ProgramListOut)
def list_programs(
    country: list[str] = Query(default=[]),
    field: list[str] = Query(default=[]),
    mode: ModeCategory | None = None,
    cost_max: int | None = Query(default=None, ge=0),
    cost_type: Literal["total", "tuition"] = "total",
    ielts: float | None = Query(default=None, ge=0, le=9),
    sat: int | None = Query(default=None, ge=400, le=1600),
    sort: SortOption | None = None,
    limit: int = Query(default=20, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    db: Session = Depends(get_db),
):
    # фильтры собираем один раз: они нужны и для счётчиков, и для списка
    filters = []
    if country:
        filters.append(Campus.country_code.in_(country))
    if field:
        filters.append(Program.field_id.in_(field))
    if mode:
        filters.append(Program.mode == mode)
    if cost_max is not None:
        # ВРЕМЕННО: сравниваются голые числа, валюты не конвертируются
        column = TOTAL_COST if cost_type == "total" else Program.cost_tuition
        filters.append(column <= cost_max)
    if ielts is not None:
        filters.append(requirement_within("ielts", ielts))
    if sat is not None:
        filters.append(requirement_within("sat", sat))

    # счётчики считаются по всей выдаче, а не по одной странице
    count_stmt = (
        select(func.count(Program.id), func.count(distinct(Campus.university_id)))
        .select_from(Program)
        .join(Program.campus)
        .where(*filters)
    )
    total_programs, total_universities = db.execute(count_stmt).one()

    stmt = (
        select(Program)
        .join(Program.campus)
        .join(Campus.university)
        .where(*filters)
        .options(*LOAD)
    )
    if sort:
        stmt = stmt.order_by(SORT_ORDER[sort].nulls_last())
    stmt = stmt.order_by(Program.id).limit(limit).offset(offset)

    return {
        "total_programs": total_programs,
        "total_universities": total_universities,
        "limit": limit,
        "offset": offset,
        "items": db.scalars(stmt).all(),
    }


@router.get("/programs/{program_id}", response_model=ProgramDetailOut)
def get_program(program_id: int, db: Session = Depends(get_db)):
    program = db.get(
        Program, program_id, options=(*LOAD, selectinload(Program.admission))
    )
    if program is None:
        raise HTTPException(status_code=404, detail="Program not found")
    return program
