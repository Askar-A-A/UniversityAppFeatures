from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import select
from sqlalchemy.orm import Session, joinedload, selectinload

from app.database import get_db
from app.models import Campus, Country, FieldOfStudy, Program
from app.schemas import CatalogOptionsOut, ProgramOut

router = APIRouter(tags=["catalog"])

LOAD = (
    joinedload(Program.campus).joinedload(Campus.university),
    joinedload(Program.campus).joinedload(Campus.country),
    joinedload(Program.field),
    selectinload(Program.photo_rows),
)


@router.get("/catalog/options", response_model=CatalogOptionsOut)
def catalog_options(db: Session = Depends(get_db)):
    return {
        "countries": db.scalars(select(Country).order_by(Country.name)).all(),
        "fields": db.scalars(select(FieldOfStudy).order_by(FieldOfStudy.name)).all(),
    }


@router.get("/programs", response_model=list[ProgramOut])
def list_programs(
    country: list[str] = Query(default=[]),
    field: list[str] = Query(default=[]),
    db: Session = Depends(get_db),
):
    stmt = select(Program).options(*LOAD).order_by(Program.id)
    if country:
        stmt = stmt.join(Program.campus).where(Campus.country_code.in_(country))
    if field:
        stmt = stmt.where(Program.field_id.in_(field))
    return db.scalars(stmt).all()


@router.get("/programs/{program_id}", response_model=ProgramOut)
def get_program(program_id: int, db: Session = Depends(get_db)):
    program = db.get(Program, program_id, options=LOAD)
    if program is None:
        raise HTTPException(status_code=404, detail="Program not found")
    return program