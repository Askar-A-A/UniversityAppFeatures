from fastapi import FastAPI

from app.routers import catalog, health


app = FastAPI(title="UniversityApp API")
app.include_router(health.router)
app.include_router(catalog.router)