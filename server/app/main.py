from fastapi import FastAPI

from app import models  
from app.database import Base, engine
from app.routers import catalog, health

Base.metadata.create_all(bind=engine)

app = FastAPI(title="UniversityApp API")
app.include_router(health.router)
app.include_router(catalog.router)