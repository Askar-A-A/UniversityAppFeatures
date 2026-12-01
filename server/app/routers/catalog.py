from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session, joinedload

from app.database import get_db
from app.models import Program
from app.schemas import ProgramOut

router = APIRouter(tags=["catalog"])


@router.get("/programs", response_model=list[ProgramOut])
def list_programs(db: Session = Depends(get_db)):
    stmt = select(Program).options(joinedload(Program.university))
    return db.scalars(stmt).all()


@router.get("/programs/{program_id}", response_model=ProgramOut)
def get_program(program_id: int, db: Session = Depends(get_db)):
    program = db.get(Program, program_id, options=[joinedload(Program.university)])
    if program is None:
        raise HTTPException(status_code=404, detail="Program not found")
    return program