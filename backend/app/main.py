from contextlib import asynccontextmanager

from fastapi import FastAPI

from .bootstrap import bootstrap
from .routers import admin, assess, sync


@asynccontextmanager
async def lifespan(_: FastAPI):
    bootstrap()  # idempotent; the container also runs it once before starting workers
    yield


app = FastAPI(
    title="HEW Companion API",
    description="Offline-first decision support and micro-learning backend for Health Extension Workers.",
    version="0.1.0",
    lifespan=lifespan,
)
app.include_router(assess.router)
app.include_router(sync.router)
app.include_router(admin.router)


@app.get("/health", tags=["ops"])
def health() -> dict:
    return {"status": "ok"}
