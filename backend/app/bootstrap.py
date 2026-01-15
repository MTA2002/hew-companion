"""Create tables and load learning content. Run once before the web workers start:

    python -m app.bootstrap
"""
from sqlalchemy.exc import IntegrityError

from .db import Base, SessionLocal, engine
from .seed import seed_modules


def bootstrap() -> None:
    Base.metadata.create_all(engine)
    with SessionLocal() as db:
        try:
            seed_modules(db)
        except IntegrityError:  # another process seeded at the same moment
            db.rollback()


if __name__ == "__main__":
    bootstrap()
    print("database ready")
