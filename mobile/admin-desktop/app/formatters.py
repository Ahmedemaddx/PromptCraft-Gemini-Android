"""Arabic formatting helpers for countries, Android SDKs, ABIs, timestamps, and CSV export."""

from __future__ import annotations

import csv
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

COUNTRY_NAMES_AR: dict[str, str] = {
    "EG": "مصر",
    "SA": "السعودية",
    "AE": "الإمارات",
    "KW": "الكويت",
    "QA": "قطر",
    "BH": "البحرين",
    "OM": "عُمان",
    "JO": "الأردن",
    "PS": "فلسطين",
    "LB": "لبنان",
    "SY": "سوريا",
    "IQ": "العراق",
    "YE": "اليمن",
    "LY": "ليبيا",
    "TN": "تونس",
    "DZ": "الجزائر",
    "MA": "المغرب",
    "SD": "السودان",
    "MR": "موريتانيا",
    "SO": "الصومال",
    "DJ": "جيبوتي",
    "US": "الولايات المتحدة",
    "GB": "المملكة المتحدة",
    "DE": "ألمانيا",
    "FR": "فرنسا",
    "TR": "تركيا",
    "CA": "كندا",
    "NL": "هولندا",
    "IT": "إيطاليا",
    "ES": "إسبانيا",
    "SE": "السويد",
    "IN": "الهند",
    "PK": "باكستان",
    "ID": "إندونيسيا",
    "MY": "ماليزيا",
    "BR": "البرازيل",
    "AU": "أستراليا",
    "XX": "غير محدد",
}

SDK_TO_ANDROID: dict[int, str] = {
    37: "Android 17",
    36: "Android 16",
    35: "Android 15",
    34: "Android 14",
    33: "Android 13",
    32: "Android 12L",
    31: "Android 12",
    30: "Android 11",
    29: "Android 10",
    28: "Android 9",
    27: "Android 8.1",
    26: "Android 8.0",
    25: "Android 7.1",
    24: "Android 7.0",
}


def country_flag(code: str) -> str:
    clean = (code or "").strip().upper()
    if len(clean) != 2 or not clean.isalpha() or clean == "XX":
        return "🌍"
    base = 127397
    return chr(base + ord(clean[0])) + chr(base + ord(clean[1]))


def format_country_ar(code: str) -> str:
    clean = (code or "XX").strip().upper()
    name = COUNTRY_NAMES_AR.get(clean, clean)
    return f"{name} ({clean})" if name != clean else clean


def format_country_name_only(code: str) -> str:
    clean = (code or "XX").strip().upper()
    return COUNTRY_NAMES_AR.get(clean, clean)


def format_android_version(sdk: Any) -> str:
    try:
        n = int(sdk or 0)
    except Exception:
        return "غير معروف"
    if n <= 0:
        return "غير معروف"
    label = SDK_TO_ANDROID.get(n, f"SDK {n}")
    return f"{label} (API {n})"


def format_abi_label(abi: str) -> str:
    low = (abi or "").strip().lower()
    if "arm64" in low:
        return "64-bit (arm64-v8a)"
    if "armeabi" in low or "v7a" in low:
        return "32-bit (armeabi-v7a)"
    if "x86_64" in low:
        return "محاكي / x86_64"
    if "x86" in low:
        return "محاكي / x86"
    return abi or "غير معروف"


def format_relative_time_ar(iso_str: str) -> str:
    if not iso_str:
        return "-"
    try:
        dt = datetime.fromisoformat(iso_str.replace("Z", "+00:00"))
        now = datetime.now(timezone.utc)
        diff = now - dt.astimezone(timezone.utc)
        secs = max(0, int(diff.total_seconds()))
        if secs < 60:
            return "الآن"
        if secs < 3600:
            return f"منذ {secs // 60} دقيقة"
        if secs < 86400:
            return f"منذ {secs // 3600} ساعة"
        days = secs // 86400
        if days < 30:
            return f"منذ {days} يوم"
        local_dt = dt.astimezone()
        return local_dt.strftime("%Y-%m-%d %H:%M")
    except Exception:
        return iso_str[:16]


def format_local_time(iso_str: str) -> str:
    if not iso_str:
        return "-"
    try:
        dt = datetime.fromisoformat(iso_str.replace("Z", "+00:00")).astimezone()
        return dt.strftime("%Y-%m-%d  %I:%M %p")
    except Exception:
        return iso_str


def format_int(val: Any) -> str:
    try:
        return f"{int(val or 0):,}"
    except Exception:
        return "0"


def format_mb(size_bytes: Any) -> str:
    try:
        return f"{int(size_bytes or 0) / (1024 * 1024):.1f} MB"
    except Exception:
        return "-"


def export_devices_csv(devices: list[dict[str, Any]], target_path: str | Path) -> int:
    path = Path(target_path)
    fieldnames = [
        "device_id",
        "device_model",
        "country",
        "city",
        "android_sdk",
        "abi",
        "app_version",
        "build_number",
        "app_lang",
        "uses_personal_key",
        "total_extracts",
        "total_fusions",
        "total_refines",
        "first_seen_at",
        "last_seen_at",
    ]
    with path.open("w", encoding="utf-8-sig", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames)
        writer.writeheader()
        for dev in devices:
            row = {k: dev.get(k, "") for k in fieldnames}
            writer.writerow(row)
    return len(devices)
