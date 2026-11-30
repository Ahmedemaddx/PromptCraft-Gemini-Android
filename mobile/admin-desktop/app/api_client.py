"""Non-blocking HTTPS client and QThread workers for Prompt Gemini Cloudflare Worker."""

from __future__ import annotations

import json
import ssl
import urllib.error
import urllib.request
from typing import Any

from PyQt6.QtCore import QThread, pyqtSignal


class AdminApiError(Exception):
    def __init__(self, message: str, status_code: int = 0) -> None:
        super().__init__(message)
        self.status_code = status_code


def _request_json(
    method: str,
    url: str,
    password: str,
    payload: dict[str, Any] | None = None,
    timeout: float = 20.0,
) -> dict[str, Any]:
    headers = {
        "Accept": "application/json",
        "Authorization": f"Bearer {password.strip()}",
        "User-Agent": "PromptGemini-DesktopAdmin/1.0",
    }
    data_bytes: bytes | None = None
    if payload is not None:
        data_bytes = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        headers["Content-Type"] = "application/json; charset=utf-8"

    req = urllib.request.Request(
        url=url,
        data=data_bytes,
        headers=headers,
        method=method.upper(),
    )
    ctx = ssl.create_default_context()
    try:
        with urllib.request.urlopen(req, timeout=timeout, context=ctx) as resp:
            raw = resp.read().decode("utf-8", errors="replace")
            parsed = json.loads(raw) if raw.strip() else {}
            if not isinstance(parsed, dict):
                return {"data": parsed}
            return parsed
    except urllib.error.HTTPError as e:
        body = ""
        try:
            body = e.read().decode("utf-8", errors="replace")
            parsed = json.loads(body)
            msg = str(parsed.get("error") or parsed.get("message") or f"HTTP {e.code}")
        except Exception:
            msg = f"HTTP {e.code}"
        if e.code == 401:
            raise AdminApiError("كلمة مرور الإدارة غير صحيحة (401 Unauthorized)", 401) from e
        raise AdminApiError(msg, e.code) from e
    except urllib.error.URLError as e:
        raise AdminApiError(f"تعذّر الاتصال بالسيرفر: {e.reason}") from e
    except Exception as e:
        raise AdminApiError(f"خطأ غير متوقع: {e}") from e


def fetch_admin_stats(base_url: str, password: str) -> dict[str, Any]:
    clean = base_url.strip().rstrip("/")
    return _request_json("GET", f"{clean}/admin/api/stats", password)


def save_admin_config(
    base_url: str,
    password: str,
    config_payload: dict[str, Any],
) -> dict[str, Any]:
    clean = base_url.strip().rstrip("/")
    return _request_json("POST", f"{clean}/admin/api/config", password, payload=config_payload)


class StatsWorker(QThread):
    """Fetches live analytics JSON off the UI thread."""

    loaded = pyqtSignal(dict)
    failed = pyqtSignal(str, int)

    def __init__(self, base_url: str, password: str, parent=None) -> None:
        super().__init__(parent)
        self._base_url = base_url
        self._password = password

    def run(self) -> None:
        try:
            data = fetch_admin_stats(self._base_url, self._password)
            self.loaded.emit(data)
        except AdminApiError as e:
            self.failed.emit(str(e), e.status_code)
        except Exception as e:
            self.failed.emit(str(e), 0)


class ConfigSaveWorker(QThread):
    """Saves remote app configuration to Cloudflare D1 off the UI thread."""

    saved = pyqtSignal()
    failed = pyqtSignal(str, int)

    def __init__(
        self,
        base_url: str,
        password: str,
        payload: dict[str, Any],
        parent=None,
    ) -> None:
        super().__init__(parent)
        self._base_url = base_url
        self._password = password
        self._payload = payload

    def run(self) -> None:
        try:
            save_admin_config(self._base_url, self._password, self._payload)
            self.saved.emit()
        except AdminApiError as e:
            self.failed.emit(str(e), e.status_code)
        except Exception as e:
            self.failed.emit(str(e), 0)
