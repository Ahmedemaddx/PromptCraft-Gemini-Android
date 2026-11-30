"""Local user settings storage (%APPDATA%\\PromptGeminiAdmin\\settings.json).

Never stores credentials inside the git repository.
"""

from __future__ import annotations

import json
import os
from dataclasses import asdict, dataclass
from pathlib import Path

DEFAULT_WORKER_URL = "https://prompt-gemini-api.byteahmed.workers.dev"


@dataclass
class AdminSettings:
    worker_url: str = DEFAULT_WORKER_URL
    admin_password: str = ""
    remember_password: bool = True
    auto_refresh_seconds: int = 60  # 0 = disabled


def get_config_dir() -> Path:
    appdata = os.environ.get("APPDATA")
    if appdata:
        base = Path(appdata) / "PromptGeminiAdmin"
    else:
        base = Path.home() / ".prompt_gemini_admin"
    base.mkdir(parents=True, exist_ok=True)
    return base


def get_config_path() -> Path:
    return get_config_dir() / "settings.json"


def load_settings() -> AdminSettings:
    path = get_config_path()
    if not path.exists():
        return AdminSettings()
    try:
        raw = json.loads(path.read_text(encoding="utf-8"))
        if not isinstance(raw, dict):
            return AdminSettings()
        url = str(raw.get("worker_url") or DEFAULT_WORKER_URL).strip().rstrip("/")
        pw = str(raw.get("admin_password") or "").strip()
        rem = bool(raw.get("remember_password", True))
        refresh = int(raw.get("auto_refresh_seconds", 60))
        if refresh not in (0, 30, 60, 180, 300):
            refresh = 60
        return AdminSettings(
            worker_url=url or DEFAULT_WORKER_URL,
            admin_password=pw if rem else "",
            remember_password=rem,
            auto_refresh_seconds=refresh,
        )
    except Exception:
        return AdminSettings()


def save_settings(settings: AdminSettings) -> None:
    path = get_config_path()
    data = asdict(settings)
    data["worker_url"] = (settings.worker_url or DEFAULT_WORKER_URL).strip().rstrip("/")
    if not settings.remember_password:
        data["admin_password"] = ""
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")
