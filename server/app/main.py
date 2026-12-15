from fastapi import FastAPI

from app.routers import auth, boards, catalog, health


app = FastAPI(title="UniversityApp API")
app.include_router(health.router)
app.include_router(auth.router)
app.include_router(boards.router)
app.include_router(catalog.router)