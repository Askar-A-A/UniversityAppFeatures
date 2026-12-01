from pydantic import BaseModel, ConfigDict


class UniversityOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    name: str


class ProgramOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    program_name: str
    university: UniversityOut  