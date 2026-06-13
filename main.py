import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI, Request, status
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from app.config import get_settings
from app.routers import auth, users, discovery, likes, matches, games, chat, notifications, admin

settings = get_settings()
logger = logging.getLogger(__name__)


# ------------------------------------------------------------------ Lifespan


@asynccontextmanager
async def lifespan(app: FastAPI):
    """
    Startup: verify DB connectivity.
    Shutdown: dispose engine connection pool.
    """
    from app.database import engine

    logger.info("MatchQuest API starting up...")

    # Verify database connection
    try:
        async with engine.connect() as conn:
            await conn.execute(__import__("sqlalchemy").text("SELECT 1"))
        logger.info("Database connection verified")
    except Exception as exc:
        logger.error(f"Database connection failed: {exc}")
        raise

    yield

    # Graceful shutdown
    await engine.dispose()
    logger.info("MatchQuest API shut down")


# ------------------------------------------------------------------ App


def create_app() -> FastAPI:
    app = FastAPI(
        title=settings.APP_NAME,
        version=settings.APP_VERSION,
        description="MatchQuest API — unlock connections through gameplay",
        docs_url="/docs" if not settings.is_production else None,
        redoc_url="/redoc" if not settings.is_production else None,
        lifespan=lifespan,
    )

    # -------------------------------------------------------------- CORS
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.ALLOWED_ORIGINS,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    # -------------------------------------------------------------- Exception handlers

    @app.exception_handler(RequestValidationError)
    async def validation_exception_handler(request: Request, exc: RequestValidationError):
        """Return clean 422 validation errors instead of FastAPI defaults."""
        errors = []
        for error in exc.errors():
            field = " -> ".join(str(loc) for loc in error["loc"] if loc != "body")
            errors.append({"field": field, "message": error["msg"]})
        return JSONResponse(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            content={"detail": "Validation error", "errors": errors},
        )

    @app.exception_handler(Exception)
    async def global_exception_handler(request: Request, exc: Exception):
        logger.exception(f"Unhandled exception on {request.method} {request.url}: {exc}")
        return JSONResponse(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            content={"detail": "An unexpected error occurred"},
        )

    # -------------------------------------------------------------- Routers

    API_V1 = "/api/v1"

    app.include_router(auth.router,          prefix=f"{API_V1}/auth",          tags=["Auth"])
    app.include_router(users.router,         prefix=f"{API_V1}/users",         tags=["Users"])
    app.include_router(discovery.router,     prefix=f"{API_V1}/discovery",     tags=["Discovery"])
    app.include_router(likes.router,         prefix=f"{API_V1}/likes",         tags=["Likes"])
    app.include_router(matches.router,       prefix=f"{API_V1}/matches",       tags=["Matches"])
    app.include_router(games.router,         prefix=f"{API_V1}/games",         tags=["Games"])
    app.include_router(chat.router,          prefix=f"{API_V1}/chat",          tags=["Chat"])
    app.include_router(notifications.router, prefix=f"{API_V1}/notifications", tags=["Notifications"])
    app.include_router(admin.router,         prefix=f"{API_V1}/admin",         tags=["Admin"])

    # -------------------------------------------------------------- Health check

    @app.get("/health", tags=["Health"], include_in_schema=False)
    async def health_check():
        return {"status": "ok", "version": settings.APP_VERSION}

    @app.get("/", tags=["Root"], include_in_schema=False)
    async def root():
        return {"app": settings.APP_NAME, "version": settings.APP_VERSION}

    return app


app = create_app()
