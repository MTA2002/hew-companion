from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_app_lessons_match_server_seed():
    seed = {f.name: f.read_bytes() for f in (ROOT / "backend/seed").glob("*.json")}
    app = {f.name: f.read_bytes() for f in (ROOT / "mobile/assets/lessons").glob("*.json")}
    assert app == seed
