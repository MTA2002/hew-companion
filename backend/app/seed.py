import json
from pathlib import Path

from sqlalchemy import select
from sqlalchemy.orm import Session

from .models import LearningModule, utcnow

SEED_DIR = Path(__file__).resolve().parent.parent / "seed"


def seed_modules(db: Session) -> None:
    for path in sorted(SEED_DIR.glob("*.json")):
        data = json.loads(path.read_text(encoding="utf-8"))
        mod = db.scalar(select(LearningModule).where(LearningModule.slug == data["slug"]))
        if mod and mod.version >= data["version"]:
            continue
        mod = mod or LearningModule(slug=data["slug"])
        mod.title, mod.language, mod.version = data["title"], data["language"], data["version"]
        mod.content = {"lessons": data["lessons"], "quiz": data["quiz"]}
        mod.updated_at = utcnow()
        db.add(mod)
    db.commit()
