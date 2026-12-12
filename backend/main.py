<<<<<<< HEAD
"""Lightweight FastF1 HTTP API backend (strictly in-memory, zero database/disk cache)."""

from __future__ import annotations

import asyncio
from collections import OrderedDict
from datetime import datetime, timedelta
import math
import os
import threading
from typing import Any, Optional

import fastf1
from fastapi import FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
import numpy as np
import pandas as pd
import requests

# Strictly disable FastF1 disk caching to honor zero-persistence requirements.
fastf1.Cache.set_disabled()
fastf1.Cache._no_cached_warned = True  # Prevent _ensure_caching() from creating default disk cache.

# Never block an HTTP server thread waiting on stdin for F1 account credentials.
def _non_interactive_credentials() -> tuple[str, str]:
    u = os.environ.get("F1_USERNAME")
    p = os.environ.get("F1_PASSWORD")
    if u and p:
        return u, p
    from fastf1.exceptions import F1AuthError
    raise F1AuthError("Non-interactive backend: F1_USERNAME / F1_PASSWORD not configured.")

try:
    import fastf1.internals.f1account.login as _ff1_login
    _ff1_login._credentials_from_env_or_prompt = _non_interactive_credentials
except Exception:
    pass

app = FastAPI(
    title="APEXGP FastF1 Telemetry Backend",
    version="1.0.0",
    description="Lightweight in-memory FastF1 telemetry service (no database or persistent cache).",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["GET"],
    allow_headers=["*"],
)

# Bounded in-memory-only caches (cleared on process exit; never persisted).
_SESSION_CACHE_MAX = 6
_PAYLOAD_CACHE_MAX = 24
_session_cache: OrderedDict[tuple[int, str, str], Any] = OrderedDict()
_payload_cache: OrderedDict[tuple[Any, ...], dict[str, Any]] = OrderedDict()
_cache_lock = threading.Lock()

OPENF1_BASE = "https://api.openf1.org/v1"
_openf1_lock = threading.Lock()
_openf1_last_ts = 0.0

EVENT_ALIASES = {
    "Emilia-Romagna Grand Prix": "Emilia Romagna Grand Prix",
    "AUS": "Australian Grand Prix",
    "CHN": "Chinese Grand Prix",
    "BHR": "Bahrain Grand Prix",
    "ITA": "Italian Grand Prix",
    "SGP": "Singapore Grand Prix",
    "MIA": "Miami Grand Prix",
    "MON": "Monaco Grand Prix",
    "IMO": "Emilia Romagna Grand Prix",
}

SESSION_LABELS = {
    "FP1": "Practice 1",
    "FP2": "Practice 2",
    "FP3": "Practice 3",
    "SQ": "Sprint Qualifying",
    "SS": "Sprint Shootout",
    "S": "Sprint",
    "Q": "Qualifying",
    "R": "Race",
}

OPENF1_SESSION_NAMES = {
    "FP1": "Practice 1",
    "FP2": "Practice 2",
    "FP3": "Practice 3",
    "SQ": "Sprint Qualifying",
    "SS": "Sprint Shootout",
    "S": "Sprint",
    "Q": "Qualifying",
    "R": "Race",
}


def _has_f1tv_credentials() -> bool:
    if os.environ.get("F1_USERNAME") and os.environ.get("F1_PASSWORD"):
        return True
    try:
        token = fastf1.internals.f1account.token_manager._token
        return token is not None
    except Exception:
        return False


def _normalize_event(event: str) -> str:
    cleaned = event.strip()
    return EVENT_ALIASES.get(cleaned, cleaned.replace("-", " "))


def _td_seconds(val: Any) -> Optional[float]:
    if val is None or pd.isna(val):
        return None
    if hasattr(val, "total_seconds"):
        secs = float(val.total_seconds())
        return secs if math.isfinite(secs) and secs > 0 else None
    try:
        secs = float(val)
        return secs if math.isfinite(secs) and secs > 0 else None
    except (TypeError, ValueError):
        return None


def _safe_int(val: Any) -> Optional[int]:
    if val is None or pd.isna(val):
        return None
    try:
        return int(round(float(val)))
    except (TypeError, ValueError):
        return None


def _safe_float(val: Any) -> Optional[float]:
    if val is None or pd.isna(val):
        return None
    try:
        f = float(val)
        return f if math.isfinite(f) else None
    except (TypeError, ValueError):
        return None


def _load_fastf1_session_sync(year: int, event: str, session_code: str, want_full: bool) -> Any:
    norm_event = _normalize_event(event)
    norm_sess = session_code.strip().upper()
    key = (year, norm_event, norm_sess, want_full)

    with _cache_lock:
        if key in _session_cache:
            _session_cache.move_to_end(key)
            return _session_cache[key]

    try:
        session = fastf1.get_session(year, norm_event, norm_sess)
        session.load(telemetry=want_full, laps=want_full, weather=False, messages=False)
    except Exception as exc:
        raise HTTPException(
            status_code=404,
            detail=f"FastF1 could not load {year} {norm_event} ({norm_sess}): {exc}",
        ) from exc

    with _cache_lock:
        _session_cache[key] = session
        _session_cache.move_to_end(key)
        while len(_session_cache) > _SESSION_CACHE_MAX:
            _session_cache.popitem(last=False)

    return session


def _extract_driver_position(session: Any, driver_code: str) -> Optional[int]:
    try:
        results = session.results
        if results is None or results.empty:
            return None
        match = results[results["Abbreviation"] == driver_code]
        if match.empty:
            return None
        return _safe_int(match.iloc[0].get("Position"))
    except Exception:
        return None


def _pick_driver_lap(session: Any, driver_code: str, lap_number: Optional[int]) -> Any:
    driver_laps = session.laps.pick_drivers(driver_code)
    if driver_laps is None or driver_laps.empty:
        raise HTTPException(
            status_code=404,
            detail=f"No FastF1 laps found for driver {driver_code} in this session.",
        )

    if lap_number is not None:
        matched = driver_laps[driver_laps["LapNumber"] == lap_number]
        if matched.empty:
            raise HTTPException(
                status_code=404,
                detail=f"Lap {lap_number} not found for driver {driver_code}.",
            )
        return matched.iloc[0]

    fastest = driver_laps.pick_fastest()
    if fastest is not None and not pd.isna(fastest.get("LapTime")):
        return fastest

    valid = driver_laps[driver_laps["LapTime"].notna()].sort_values("LapTime")
    if not valid.empty:
        return valid.iloc[0]

    return driver_laps.iloc[-1]


def _extract_stints(driver_laps: Any) -> list[dict[str, Any]]:
    if driver_laps is None or driver_laps.empty or "Stint" not in driver_laps.columns:
        return []
    stints: list[dict[str, Any]] = []
    grouped = driver_laps.dropna(subset=["Stint"]).groupby("Stint", sort=True)
    for stint_id, grp in grouped:
        compounds = grp["Compound"].dropna().astype(str)
        compound = compounds.iloc[0] if not compounds.empty else "UNKNOWN"
        lap_start = _safe_int(grp["LapNumber"].min()) or 1
        lap_end = _safe_int(grp["LapNumber"].max()) or lap_start
        tyre_age = _safe_int(grp["TyreLife"].max()) if "TyreLife" in grp else None
        fresh = bool(grp["FreshTyre"].iloc[0]) if "FreshTyre" in grp and not grp["FreshTyre"].isna().all() else None
        stints.append(
            {
                "stint_number": int(stint_id),
                "compound": compound.upper(),
                "lap_start": lap_start,
                "lap_end": lap_end,
                "laps_count": max(1, lap_end - lap_start + 1),
                "tyre_age": tyre_age,
                "fresh_tyre": fresh,
            }
        )
    return stints


def _extract_lap_summaries(driver_laps: Any) -> list[dict[str, Any]]:
    if driver_laps is None or driver_laps.empty:
        return []
    summaries: list[dict[str, Any]] = []
    for _, row in driver_laps.sort_values("LapNumber").iterrows():
        lap_num = _safe_int(row.get("LapNumber"))
        lap_time = _td_seconds(row.get("LapTime"))
        if lap_num is None or lap_time is None:
            continue
        summaries.append(
            {
                "lap_number": lap_num,
                "lap_time_s": round(lap_time, 3),
                "sector_1_s": _td_seconds(row.get("Sector1Time")),
                "sector_2_s": _td_seconds(row.get("Sector2Time")),
                "sector_3_s": _td_seconds(row.get("Sector3Time")),
                "compound": str(row.get("Compound")).upper() if pd.notna(row.get("Compound")) else None,
                "tyre_life": _safe_int(row.get("TyreLife")),
                "is_personal_best": bool(row.get("IsPersonalBest")) if pd.notna(row.get("IsPersonalBest")) else False,
            }
        )
    return summaries


def _resample_arrays(
    dist: np.ndarray,
    grid: np.ndarray,
    speed: np.ndarray,
    throttle: np.ndarray,
    rpm: np.ndarray,
    brake: np.ndarray,
    gear: np.ndarray,
    drs: np.ndarray,
) -> dict[str, list[float]]:
    def interp_cont(vals: np.ndarray) -> list[float]:
        return [round(float(x), 2) for x in np.interp(grid, dist, vals)]

    def interp_near(vals: np.ndarray) -> list[float]:
        idx = np.clip(np.searchsorted(dist, grid, side="left"), 0, len(dist) - 1)
        return [round(float(vals[i]), 2) for i in idx]

    return {
        "speed": interp_cont(speed),
        "throttle": interp_cont(throttle),
        "rpm": interp_cont(rpm),
        "brake": interp_near(brake),
        "gear": interp_near(gear),
        "drs": interp_near(drs),
    }


def _resample_fastf1_lap(lap: Any, grid: np.ndarray) -> dict[str, list[float]]:
    try:
        car_data = lap.get_car_data().add_distance()
    except Exception as exc:
        raise HTTPException(status_code=422, detail=f"Unable to extract FastF1 car telemetry: {exc}") from exc

    if car_data is None or car_data.empty or "Distance" not in car_data.columns:
        raise HTTPException(status_code=404, detail="Selected lap has empty car telemetry.")

    df = car_data.dropna(subset=["Distance"]).sort_values("Distance").drop_duplicates(subset=["Distance"])
    dist = df["Distance"].to_numpy(dtype=float)
    if len(dist) < 5:
        raise HTTPException(status_code=404, detail="Insufficient telemetry points for selected lap.")

    def col_float(col: str, default: float = 0.0) -> np.ndarray:
        if col not in df.columns:
            return np.full(len(dist), default, dtype=float)
        return pd.to_numeric(df[col], errors="coerce").ffill().bfill().fillna(default).to_numpy(dtype=float)

    brake_vals = col_float("Brake") * 100.0 if "Brake" in df.columns else np.zeros(len(dist))
    if brake_vals.max() > 100.0:
        brake_vals = np.clip(brake_vals / 100.0, 0.0, 100.0)
    raw_drs = col_float("DRS")
    drs_vals = np.where(raw_drs >= 10, 100.0, 0.0)

    return _resample_arrays(
        dist=dist,
        grid=grid,
        speed=col_float("Speed"),
        throttle=col_float("Throttle"),
        rpm=col_float("RPM"),
        brake=brake_vals,
        gear=col_float("nGear"),
        drs=drs_vals,
    )


def _zone_metrics(speed: list[float]) -> dict[str, float]:
    n = len(speed)
    if n == 0:
        return {"top": 0, "t11_brake": 0, "t11_apex": 0, "t11_exit": 0, "t12_exit": 0, "t12_p50": 0, "t12_p100": 0}
    top_speed = max(speed)
    i_brake = min(n - 1, max(0, int(0.581 * (n - 1))))
    i_win_lo = min(n - 1, max(0, int(0.555 * (n - 1))))
    i_win_hi = min(n - 1, max(i_win_lo, int(0.675 * (n - 1))))
    i_exit = min(n - 1, max(0, int(0.647 * (n - 1))))
    i_t12 = min(n - 1, max(0, int(0.705 * (n - 1))))
    i_t12_50 = min(n - 1, max(0, int(0.718 * (n - 1))))
    i_t12_100 = min(n - 1, max(0, int(0.732 * (n - 1))))
    apex_speed = min(speed[i_win_lo : i_win_hi + 1])
    return {
        "top": round(top_speed, 1),
        "t11_brake": round(speed[i_brake], 1),
        "t11_apex": round(apex_speed, 1),
        "t11_exit": round(speed[i_exit], 1),
        "t12_exit": round(speed[i_t12], 1),
        "t12_p50": round(speed[i_t12_50], 1),
        "t12_p100": round(speed[i_t12_100], 1),
    }


def _openf1_paced_get(path: str, params: Any) -> requests.Response:
    import time
    global _openf1_last_ts
    with _openf1_lock:
        now = time.monotonic()
        wait = 0.38 - (now - _openf1_last_ts)
        if wait > 0:
            time.sleep(wait)
        _openf1_last_ts = time.monotonic()
    resp = requests.get(f"{OPENF1_BASE}/{path}", params=params, timeout=25)
    if resp.status_code == 429:
        time.sleep(1.1)
        resp = requests.get(f"{OPENF1_BASE}/{path}", params=params, timeout=25)
    return resp


def _openf1_get(path: str, params: dict[str, Any]) -> list[dict[str, Any]]:
    resp = _openf1_paced_get(path, params)
    if resp.status_code == 404:
        return []
    if resp.status_code >= 400:
        raise HTTPException(status_code=502, detail=f"OpenF1 archive error ({resp.status_code}): {resp.text[:200]}")
    data = resp.json()
    return data if isinstance(data, list) else []


def _find_openf1_session(year: int, session: Any, session_code: str) -> dict[str, Any]:
    target_name = OPENF1_SESSION_NAMES.get(session_code, session_code)
    location = str(session.event.get("Location", "")).strip()
    country = str(session.event.get("Country", "")).strip()

    sessions = _openf1_get("sessions", {"year": year, "session_name": target_name})
    if not sessions:
        sessions = _openf1_get("sessions", {"year": year})

    for s in sessions:
        loc = str(s.get("location", "")).lower()
        ctry = str(s.get("country_name", "")).lower()
        short = str(s.get("circuit_short_name", "")).lower()
        sname = str(s.get("session_name", "")).lower()
        if sname != target_name.lower():
            continue
        if (location and (location.lower() in loc or location.lower() in short)) or (
            country and country.lower() in ctry
        ):
            return s

    raise HTTPException(
        status_code=404,
        detail=f"No historical telemetry session found for {year} {session.event.get('EventName')} ({target_name}).",
    )


def _openf1_historical_driver(
    session_key: int,
    fastf1_session: Any,
    driver_code: str,
    requested_lap: Optional[int],
    samples: int,
) -> tuple[dict[str, Any], float]:
    # Resolve driver number from FastF1 results or OpenF1 /drivers
    driver_num: Optional[int] = None
    full_name = driver_code
    team_name = ""
    team_color = None
    position: Optional[int] = None

    try:
        res = fastf1_session.results
        if res is not None and not res.empty:
            m = res[res["Abbreviation"] == driver_code]
            if not m.empty:
                row = m.iloc[0]
                driver_num = _safe_int(row.get("DriverNumber"))
                full_name = str(row.get("FullName") or driver_code)
                team_name = str(row.get("TeamName") or "")
                team_color = str(row.get("TeamColor") or "") or None
                position = _safe_int(row.get("Position"))
    except Exception:
        pass

    if driver_num is None:
        o_drivers = _openf1_get("drivers", {"session_key": session_key, "name_acronym": driver_code})
        if o_drivers:
            d0 = o_drivers[0]
            driver_num = _safe_int(d0.get("driver_number"))
            full_name = str(d0.get("full_name") or driver_code)
            team_name = str(d0.get("team_name") or "")
            team_color = d0.get("team_colour")

    if driver_num is None:
        raise HTTPException(status_code=404, detail=f"Driver {driver_code} did not participate in this session.")

    laps_raw = _openf1_get("laps", {"session_key": session_key, "driver_number": driver_num})
    if not laps_raw:
        raise HTTPException(status_code=404, detail=f"No lap records found for {driver_code} in this session.")

    stints_raw = _openf1_get("stints", {"session_key": session_key, "driver_number": driver_num})
    stints: list[dict[str, Any]] = []
    for st in sorted(stints_raw, key=lambda x: x.get("stint_number") or 0):
        ls = _safe_int(st.get("lap_start")) or 1
        le = _safe_int(st.get("lap_end")) or ls
        stints.append(
            {
                "stint_number": _safe_int(st.get("stint_number")) or 1,
                "compound": str(st.get("compound") or "UNKNOWN").upper(),
                "lap_start": ls,
                "lap_end": le,
                "laps_count": max(1, le - ls + 1),
                "tyre_age": _safe_int(st.get("tyre_age_at_start")),
                "fresh_tyre": (_safe_int(st.get("tyre_age_at_start")) == 0)
                if st.get("tyre_age_at_start") is not None
                else None,
            }
        )

    def compound_for_lap(lap_num: int) -> tuple[Optional[str], Optional[int]]:
        for st in stints:
            if st["lap_start"] <= lap_num <= st["lap_end"]:
                age_start = st["tyre_age"] or 0
                return st["compound"], age_start + (lap_num - st["lap_start"])
        return None, None

    timed_laps = [
        l for l in laps_raw if _safe_float(l.get("lap_duration")) and _safe_float(l.get("lap_duration")) > 20 and l.get("date_start")
    ]
    if not timed_laps:
        raise HTTPException(status_code=404, detail=f"No timed laps with start timestamps for {driver_code}.")

    best_lap_num = min(timed_laps, key=lambda l: float(l["lap_duration"])).get("lap_number")
    lap_summaries: list[dict[str, Any]] = []
    for l in sorted(timed_laps, key=lambda x: int(x.get("lap_number") or 0)):
        ln = _safe_int(l.get("lap_number")) or 0
        comp, age = compound_for_lap(ln)
        lap_summaries.append(
            {
                "lap_number": ln,
                "lap_time_s": round(float(l["lap_duration"]), 3),
                "sector_1_s": _safe_float(l.get("duration_sector_1")),
                "sector_2_s": _safe_float(l.get("duration_sector_2")),
                "sector_3_s": _safe_float(l.get("duration_sector_3")),
                "compound": comp,
                "tyre_life": age,
                "is_personal_best": (ln == best_lap_num),
            }
        )

    if requested_lap is not None:
        chosen = next((l for l in timed_laps if _safe_int(l.get("lap_number")) == requested_lap), None)
        if chosen is None:
            raise HTTPException(status_code=404, detail=f"Lap {requested_lap} not found for {driver_code}.")
    else:
        chosen = min(timed_laps, key=lambda l: float(l["lap_duration"]))

    lap_num = _safe_int(chosen.get("lap_number")) or 1
    lap_dur = float(chosen["lap_duration"])
    dt_start = datetime.fromisoformat(str(chosen["date_start"]).replace("Z", "+00:00"))
    dt_end = dt_start + timedelta(seconds=lap_dur + 0.5)

    car_resp = _openf1_paced_get(
        "car_data",
        [
            ("session_key", session_key),
            ("driver_number", driver_num),
            ("date>", (dt_start - timedelta(seconds=0.3)).isoformat()),
            ("date<", dt_end.isoformat()),
        ],
    )
    if car_resp.status_code >= 400:
        raise HTTPException(status_code=502, detail=f"OpenF1 car_data error ({car_resp.status_code})")
    car_raw = car_resp.json()
    if not isinstance(car_raw, list) or len(car_raw) < 5:
        raise HTTPException(
            status_code=404,
            detail=f"Insufficient car telemetry points returned for {driver_code} lap {lap_num}.",
        )

    # Sort chronologically and integrate speed over time to compute distance along the lap.
    car_raw.sort(key=lambda r: str(r.get("date", "")))
    times = [datetime.fromisoformat(str(r["date"]).replace("Z", "+00:00")).timestamp() for r in car_raw]
    speeds = np.array([float(r.get("speed") or 0.0) for r in car_raw], dtype=float)
    throttles = np.array([float(r.get("throttle") or 0.0) for r in car_raw], dtype=float)
    rpms = np.array([float(r.get("rpm") or 0.0) for r in car_raw], dtype=float)
    brakes = np.array([min(100.0, max(0.0, float(r.get("brake") or 0.0))) for r in car_raw], dtype=float)
    gears = np.array([float(r.get("n_gear") or 0.0) for r in car_raw], dtype=float)
    drs_raw = np.array([float(r.get("drs") or 0.0) for r in car_raw], dtype=float)
    drs = np.where(drs_raw >= 10, 100.0, 0.0)

    dist = np.zeros(len(car_raw), dtype=float)
    for i in range(1, len(car_raw)):
        dt = max(0.0, min(2.0, times[i] - times[i - 1]))
        v_avg_ms = ((speeds[i] + speeds[i - 1]) / 2.0) / 3.6
        dist[i] = dist[i - 1] + v_avg_ms * dt

    total_dist = float(dist[-1]) if dist[-1] > 500 else 5000.0
    grid = np.linspace(0.0, total_dist, samples)
    resampled = _resample_arrays(dist, grid, speeds, throttles, rpms, brakes, gears, drs)

    comp, age = compound_for_lap(lap_num)
    s1 = _safe_float(chosen.get("duration_sector_1"))
    s2 = _safe_float(chosen.get("duration_sector_2"))
    s3 = _safe_float(chosen.get("duration_sector_3"))

    driver_payload = {
        "code": driver_code,
        "driver_number": str(driver_num),
        "full_name": full_name,
        "team_name": team_name,
        "team_color": team_color,
        "position": position,
        "lap_number": lap_num,
        "lap_time_s": round(lap_dur, 3),
        "sector_1_s": round(s1, 3) if s1 else None,
        "sector_2_s": round(s2, 3) if s2 else None,
        "sector_3_s": round(s3, 3) if s3 else None,
        "compound": comp,
        "tyre_life": age,
        "top_speed_kmh": round(max(resampled["speed"]), 1),
        "zone_metrics": _zone_metrics(resampled["speed"]),
        "telemetry": resampled,
        "stints": stints,
        "laps": lap_summaries,
    }
    return driver_payload, total_dist


@app.get("/health")
def health() -> dict[str, Any]:
    return {
        "status": "ok",
        "fastf1_version": fastf1.__version__,
        "cache_mode": "in_memory_only",
        "f1tv_authenticated": _has_f1tv_credentials(),
        "cached_sessions": len(_session_cache),
        "cached_payloads": len(_payload_cache),
    }


@app.get("/api/fastf1/sessions")
async def get_sessions(
    year: int = Query(..., ge=2018, le=2030),
    event: Optional[str] = Query(None),
) -> dict[str, Any]:
    def _work() -> dict[str, Any]:
        try:
            schedule = fastf1.get_event_schedule(year, include_testing=False)
        except Exception as exc:
            raise HTTPException(status_code=502, detail=f"Failed to fetch FastF1 schedule for {year}: {exc}") from exc

        if event:
            norm = _normalize_event(event).lower()
            token = norm.replace(" grand prix", "").strip()
            matched = schedule[
                schedule["EventName"].str.lower().str.contains(token, na=False)
                | schedule["Location"].str.lower().str.contains(token, na=False)
                | schedule["Country"].str.lower().str.contains(token, na=False)
            ]
            rows = matched if not matched.empty else schedule
        else:
            rows = schedule

        events_out: list[dict[str, Any]] = []
        for _, row in rows.iterrows():
            sessions_out = []
            for idx in range(1, 6):
                sname = row.get(f"Session{idx}")
                if pd.isna(sname) or not str(sname).strip():
                    continue
                sname_str = str(sname).strip()
                code = {
                    "Practice 1": "FP1",
                    "Practice 2": "FP2",
                    "Practice 3": "FP3",
                    "Sprint Qualifying": "SQ",
                    "Sprint Shootout": "SS",
                    "Sprint": "S",
                    "Qualifying": "Q",
                    "Race": "R",
                }.get(sname_str, sname_str)
                sdate = row.get(f"Session{idx}DateUtc")
                sessions_out.append(
                    {
                        "code": code,
                        "name": sname_str,
                        "date_utc": sdate.isoformat() if pd.notna(sdate) and hasattr(sdate, "isoformat") else None,
                    }
                )
            events_out.append(
                {
                    "round_number": _safe_int(row.get("RoundNumber")),
                    "event_name": str(row.get("EventName", "")),
                    "location": str(row.get("Location", "")),
                    "country": str(row.get("Country", "")),
                    "sessions": sessions_out,
                }
            )
        return {"source": "fastf1", "year": year, "events": events_out}

    return await asyncio.to_thread(_work)


@app.get("/api/fastf1/drivers")
async def get_drivers(
    year: int = Query(..., ge=2018, le=2030),
    event: str = Query(...),
    session: str = Query("Q"),
) -> dict[str, Any]:
    def _work() -> dict[str, Any]:
        sess = _load_fastf1_session_sync(year, event, session, want_full=False)
        drivers: list[dict[str, Any]] = []
        seen: set[str] = set()

        if sess.results is not None and not sess.results.empty:
            for _, row in sess.results.iterrows():
                code = str(row.get("Abbreviation", "")).strip()
                if not code or code in seen:
                    continue
                seen.add(code)
                drivers.append(
                    {
                        "code": code,
                        "driver_number": str(row.get("DriverNumber", "")),
                        "first_name": str(row.get("FirstName", "")),
                        "last_name": str(row.get("LastName", "")),
                        "full_name": str(row.get("FullName", code)),
                        "team_name": str(row.get("TeamName", "")),
                        "team_color": str(row.get("TeamColor", "")) or None,
                        "position": _safe_int(row.get("Position")),
                    }
                )

        return {
            "source": "fastf1",
            "year": year,
            "event": str(sess.event["EventName"]),
            "session": session.upper(),
            "drivers": drivers,
        }

    return await asyncio.to_thread(_work)


@app.get("/api/fastf1/compare")
async def compare_drivers(
    year: int = Query(..., ge=2018, le=2030),
    event: str = Query(...),
    session: str = Query("Q"),
    driver_a: str = Query(..., min_length=2, max_length=4),
    driver_b: str = Query(..., min_length=2, max_length=4),
    lap_a: Optional[int] = Query(None, ge=1),
    lap_b: Optional[int] = Query(None, ge=1),
    samples: int = Query(201, ge=50, le=401),
) -> dict[str, Any]:
    code_a = driver_a.strip().upper()
    code_b = driver_b.strip().upper()
    norm_event = _normalize_event(event)
    norm_sess = session.strip().upper()
    cache_key = (year, norm_event, norm_sess, code_a, code_b, lap_a, lap_b, samples)

    with _cache_lock:
        if cache_key in _payload_cache:
            _payload_cache.move_to_end(cache_key)
            return _payload_cache[cache_key]

    def _work() -> dict[str, Any]:
        use_full_fastf1 = _has_f1tv_credentials()
        sess = _load_fastf1_session_sync(year, norm_event, norm_sess, want_full=use_full_fastf1)

        if use_full_fastf1 and getattr(sess, "_laps", None) is not None and not sess.laps.empty:
            picked_a = _pick_driver_lap(sess, code_a, lap_a)
            picked_b = _pick_driver_lap(sess, code_b, lap_b)
            car_a = picked_a.get_car_data().add_distance()
            car_b = picked_b.get_car_data().add_distance()
            if car_a.empty or car_b.empty:
                raise HTTPException(status_code=404, detail="FastF1 returned empty telemetry for one or both drivers.")
            max_dist = float(
                max(
                    pd.to_numeric(car_a["Distance"], errors="coerce").max(),
                    pd.to_numeric(car_b["Distance"], errors="coerce").max(),
                )
            )
            grid = np.linspace(0.0, max_dist, samples)
            res_a = _resample_fastf1_lap(picked_a, grid)
            res_b = _resample_fastf1_lap(picked_b, grid)
            laps_a = sess.laps.pick_drivers(code_a)
            laps_b = sess.laps.pick_drivers(code_b)

            def make_ff1_driver(code: str, lap_obj: Any, res: dict[str, list[float]], dlaps: Any) -> dict[str, Any]:
                s1 = _td_seconds(lap_obj.get("Sector1Time"))
                s2 = _td_seconds(lap_obj.get("Sector2Time"))
                s3 = _td_seconds(lap_obj.get("Sector3Time"))
                lt = _td_seconds(lap_obj.get("LapTime")) or ((s1 + s2 + s3) if (s1 and s2 and s3) else None)
                info = None
                if sess.results is not None and not sess.results.empty:
                    m = sess.results[sess.results["Abbreviation"] == code]
                    if not m.empty:
                        info = m.iloc[0]
                return {
                    "code": code,
                    "driver_number": str(info.get("DriverNumber")) if info is not None else str(lap_obj.get("DriverNumber", "")),
                    "full_name": str(info.get("FullName")) if info is not None else code,
                    "team_name": str(info.get("TeamName")) if info is not None else str(lap_obj.get("Team", "")),
                    "team_color": str(info.get("TeamColor")) if info is not None and pd.notna(info.get("TeamColor")) else None,
                    "position": _extract_driver_position(sess, code),
                    "lap_number": _safe_int(lap_obj.get("LapNumber")),
                    "lap_time_s": round(lt, 3) if lt else None,
                    "sector_1_s": round(s1, 3) if s1 else None,
                    "sector_2_s": round(s2, 3) if s2 else None,
                    "sector_3_s": round(s3, 3) if s3 else None,
                    "compound": str(lap_obj.get("Compound")).upper() if pd.notna(lap_obj.get("Compound")) else None,
                    "tyre_life": _safe_int(lap_obj.get("TyreLife")),
                    "top_speed_kmh": round(max(res["speed"]), 1),
                    "zone_metrics": _zone_metrics(res["speed"]),
                    "telemetry": res,
                    "stints": _extract_stints(dlaps),
                    "laps": _extract_lap_summaries(dlaps),
                }

            payload = {
                "source": "fastf1",
                "telemetry_origin": "fastf1_direct",
                "is_live": False,
                "year": year,
                "event_name": str(sess.event["EventName"]),
                "location": str(sess.event.get("Location", "")),
                "session_code": norm_sess,
                "session_name": SESSION_LABELS.get(norm_sess, str(sess.name)),
                "circuit_length_m": round(max_dist, 1),
                "samples": samples,
                "distance_m": [round(float(d), 1) for d in grid],
                "driver_a": make_ff1_driver(code_a, picked_a, res_a, laps_a),
                "driver_b": make_ff1_driver(code_b, picked_b, res_b, laps_b),
            }
        else:
            # F1 LiveTiming requires F1TV credentials; use FastF1 event/results metadata
            # paired with historical telemetry, laps, sectors, and tyre stints from OpenF1 archive.
            o_sess = _find_openf1_session(year, sess, norm_sess)
            s_key = int(o_sess["session_key"])
            drv_a, dist_a = _openf1_historical_driver(s_key, sess, code_a, lap_a, samples)
            drv_b, dist_b = _openf1_historical_driver(s_key, sess, code_b, lap_b, samples)
            circuit_dist = max(dist_a, dist_b)
            grid = np.linspace(0.0, circuit_dist, samples)
            payload = {
                "source": "fastf1",
                "telemetry_origin": "fastf1_schedule_results_with_openf1_archive",
                "is_live": False,
                "year": year,
                "event_name": str(sess.event["EventName"]),
                "location": str(sess.event.get("Location", "")),
                "session_code": norm_sess,
                "session_name": SESSION_LABELS.get(norm_sess, str(sess.name)),
                "circuit_length_m": round(circuit_dist, 1),
                "samples": samples,
                "distance_m": [round(float(d), 1) for d in grid],
                "driver_a": drv_a,
                "driver_b": drv_b,
            }

        with _cache_lock:
            _payload_cache[cache_key] = payload
            _payload_cache.move_to_end(cache_key)
            while len(_payload_cache) > _PAYLOAD_CACHE_MAX:
                _payload_cache.popitem(last=False)

        return payload

    return await asyncio.to_thread(_work)


if __name__ == "__main__":
    import uvicorn

    uvicorn.run("main:app", host="127.0.0.1", port=8000, reload=False)
=======
"""Lightweight FastF1 HTTP API backend (strictly in-memory, zero database/disk cache)."""

from __future__ import annotations

import asyncio
from collections import OrderedDict
from datetime import datetime, timedelta
import math
import os
import threading
from typing import Any, Optional

import fastf1
from fastapi import FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
import numpy as np
import pandas as pd
import requests

# Strictly disable FastF1 disk caching to honor zero-persistence requirements.
fastf1.Cache.set_disabled()
fastf1.Cache._no_cached_warned = True  # Prevent _ensure_caching() from creating default disk cache.

# Never block an HTTP server thread waiting on stdin for F1 account credentials.
def _non_interactive_credentials() -> tuple[str, str]:
    u = os.environ.get("F1_USERNAME")
    p = os.environ.get("F1_PASSWORD")
    if u and p:
        return u, p
    from fastf1.exceptions import F1AuthError
    raise F1AuthError("Non-interactive backend: F1_USERNAME / F1_PASSWORD not configured.")

try:
    import fastf1.internals.f1account.login as _ff1_login
    _ff1_login._credentials_from_env_or_prompt = _non_interactive_credentials
except Exception:
    pass

app = FastAPI(
    title="APEXGP FastF1 Telemetry Backend",
    version="1.0.0",
    description="Lightweight in-memory FastF1 telemetry service (no database or persistent cache).",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["GET"],
    allow_headers=["*"],
)

# Bounded in-memory-only caches (cleared on process exit; never persisted).
_SESSION_CACHE_MAX = 6
_PAYLOAD_CACHE_MAX = 24
_session_cache: OrderedDict[tuple[int, str, str], Any] = OrderedDict()
_payload_cache: OrderedDict[tuple[Any, ...], dict[str, Any]] = OrderedDict()
_cache_lock = threading.Lock()

OPENF1_BASE = "https://api.openf1.org/v1"
_openf1_lock = threading.Lock()
_openf1_last_ts = 0.0

EVENT_ALIASES = {
    "Emilia-Romagna Grand Prix": "Emilia Romagna Grand Prix",
    "AUS": "Australian Grand Prix",
    "CHN": "Chinese Grand Prix",
    "BHR": "Bahrain Grand Prix",
    "ITA": "Italian Grand Prix",
    "SGP": "Singapore Grand Prix",
    "MIA": "Miami Grand Prix",
    "MON": "Monaco Grand Prix",
    "IMO": "Emilia Romagna Grand Prix",
}

SESSION_LABELS = {
    "FP1": "Practice 1",
    "FP2": "Practice 2",
    "FP3": "Practice 3",
    "SQ": "Sprint Qualifying",
    "SS": "Sprint Shootout",
    "S": "Sprint",
    "Q": "Qualifying",
    "R": "Race",
}

OPENF1_SESSION_NAMES = {
    "FP1": "Practice 1",
    "FP2": "Practice 2",
    "FP3": "Practice 3",
    "SQ": "Sprint Qualifying",
    "SS": "Sprint Shootout",
    "S": "Sprint",
    "Q": "Qualifying",
    "R": "Race",
}


def _has_f1tv_credentials() -> bool:
    if os.environ.get("F1_USERNAME") and os.environ.get("F1_PASSWORD"):
        return True
    try:
        token = fastf1.internals.f1account.token_manager._token
        return token is not None
    except Exception:
        return False


def _normalize_event(event: str) -> str:
    cleaned = event.strip()
    return EVENT_ALIASES.get(cleaned, cleaned.replace("-", " "))


def _td_seconds(val: Any) -> Optional[float]:
    if val is None or pd.isna(val):
        return None
    if hasattr(val, "total_seconds"):
        secs = float(val.total_seconds())
        return secs if math.isfinite(secs) and secs > 0 else None
    try:
        secs = float(val)
        return secs if math.isfinite(secs) and secs > 0 else None
    except (TypeError, ValueError):
        return None


def _safe_int(val: Any) -> Optional[int]:
    if val is None or pd.isna(val):
        return None
    try:
        return int(round(float(val)))
    except (TypeError, ValueError):
        return None


def _safe_float(val: Any) -> Optional[float]:
    if val is None or pd.isna(val):
        return None
    try:
        f = float(val)
        return f if math.isfinite(f) else None
    except (TypeError, ValueError):
        return None


def _load_fastf1_session_sync(year: int, event: str, session_code: str, want_full: bool) -> Any:
    norm_event = _normalize_event(event)
    norm_sess = session_code.strip().upper()
    key = (year, norm_event, norm_sess, want_full)

    with _cache_lock:
        if key in _session_cache:
            _session_cache.move_to_end(key)
            return _session_cache[key]

    try:
        session = fastf1.get_session(year, norm_event, norm_sess)
        session.load(telemetry=want_full, laps=want_full, weather=False, messages=False)
    except Exception as exc:
        raise HTTPException(
            status_code=404,
            detail=f"FastF1 could not load {year} {norm_event} ({norm_sess}): {exc}",
        ) from exc

    with _cache_lock:
        _session_cache[key] = session
        _session_cache.move_to_end(key)
        while len(_session_cache) > _SESSION_CACHE_MAX:
            _session_cache.popitem(last=False)

    return session


def _extract_driver_position(session: Any, driver_code: str) -> Optional[int]:
    try:
        results = session.results
        if results is None or results.empty:
            return None
        match = results[results["Abbreviation"] == driver_code]
        if match.empty:
            return None
        return _safe_int(match.iloc[0].get("Position"))
    except Exception:
        return None


def _pick_driver_lap(session: Any, driver_code: str, lap_number: Optional[int]) -> Any:
    driver_laps = session.laps.pick_drivers(driver_code)
    if driver_laps is None or driver_laps.empty:
        raise HTTPException(
            status_code=404,
            detail=f"No FastF1 laps found for driver {driver_code} in this session.",
        )

    if lap_number is not None:
        matched = driver_laps[driver_laps["LapNumber"] == lap_number]
        if matched.empty:
            raise HTTPException(
                status_code=404,
                detail=f"Lap {lap_number} not found for driver {driver_code}.",
            )
        return matched.iloc[0]

    fastest = driver_laps.pick_fastest()
    if fastest is not None and not pd.isna(fastest.get("LapTime")):
        return fastest

    valid = driver_laps[driver_laps["LapTime"].notna()].sort_values("LapTime")
    if not valid.empty:
        return valid.iloc[0]

    return driver_laps.iloc[-1]


def _extract_stints(driver_laps: Any) -> list[dict[str, Any]]:
    if driver_laps is None or driver_laps.empty or "Stint" not in driver_laps.columns:
        return []
    stints: list[dict[str, Any]] = []
    grouped = driver_laps.dropna(subset=["Stint"]).groupby("Stint", sort=True)
    for stint_id, grp in grouped:
        compounds = grp["Compound"].dropna().astype(str)
        compound = compounds.iloc[0] if not compounds.empty else "UNKNOWN"
        lap_start = _safe_int(grp["LapNumber"].min()) or 1
        lap_end = _safe_int(grp["LapNumber"].max()) or lap_start
        tyre_age = _safe_int(grp["TyreLife"].max()) if "TyreLife" in grp else None
        fresh = bool(grp["FreshTyre"].iloc[0]) if "FreshTyre" in grp and not grp["FreshTyre"].isna().all() else None
        stints.append(
            {
                "stint_number": int(stint_id),
                "compound": compound.upper(),
                "lap_start": lap_start,
                "lap_end": lap_end,
                "laps_count": max(1, lap_end - lap_start + 1),
                "tyre_age": tyre_age,
                "fresh_tyre": fresh,
            }
        )
    return stints


def _extract_lap_summaries(driver_laps: Any) -> list[dict[str, Any]]:
    if driver_laps is None or driver_laps.empty:
        return []
    summaries: list[dict[str, Any]] = []
    for _, row in driver_laps.sort_values("LapNumber").iterrows():
        lap_num = _safe_int(row.get("LapNumber"))
        lap_time = _td_seconds(row.get("LapTime"))
        if lap_num is None or lap_time is None:
            continue
        summaries.append(
            {
                "lap_number": lap_num,
                "lap_time_s": round(lap_time, 3),
                "sector_1_s": _td_seconds(row.get("Sector1Time")),
                "sector_2_s": _td_seconds(row.get("Sector2Time")),
                "sector_3_s": _td_seconds(row.get("Sector3Time")),
                "compound": str(row.get("Compound")).upper() if pd.notna(row.get("Compound")) else None,
                "tyre_life": _safe_int(row.get("TyreLife")),
                "is_personal_best": bool(row.get("IsPersonalBest")) if pd.notna(row.get("IsPersonalBest")) else False,
            }
        )
    return summaries


def _resample_arrays(
    dist: np.ndarray,
    grid: np.ndarray,
    speed: np.ndarray,
    throttle: np.ndarray,
    rpm: np.ndarray,
    brake: np.ndarray,
    gear: np.ndarray,
    drs: np.ndarray,
) -> dict[str, list[float]]:
    def interp_cont(vals: np.ndarray) -> list[float]:
        return [round(float(x), 2) for x in np.interp(grid, dist, vals)]

    def interp_near(vals: np.ndarray) -> list[float]:
        idx = np.clip(np.searchsorted(dist, grid, side="left"), 0, len(dist) - 1)
        return [round(float(vals[i]), 2) for i in idx]

    return {
        "speed": interp_cont(speed),
        "throttle": interp_cont(throttle),
        "rpm": interp_cont(rpm),
        "brake": interp_near(brake),
        "gear": interp_near(gear),
        "drs": interp_near(drs),
    }


def _resample_fastf1_lap(lap: Any, grid: np.ndarray) -> dict[str, list[float]]:
    try:
        car_data = lap.get_car_data().add_distance()
    except Exception as exc:
        raise HTTPException(status_code=422, detail=f"Unable to extract FastF1 car telemetry: {exc}") from exc

    if car_data is None or car_data.empty or "Distance" not in car_data.columns:
        raise HTTPException(status_code=404, detail="Selected lap has empty car telemetry.")

    df = car_data.dropna(subset=["Distance"]).sort_values("Distance").drop_duplicates(subset=["Distance"])
    dist = df["Distance"].to_numpy(dtype=float)
    if len(dist) < 5:
        raise HTTPException(status_code=404, detail="Insufficient telemetry points for selected lap.")

    def col_float(col: str, default: float = 0.0) -> np.ndarray:
        if col not in df.columns:
            return np.full(len(dist), default, dtype=float)
        return pd.to_numeric(df[col], errors="coerce").ffill().bfill().fillna(default).to_numpy(dtype=float)

    brake_vals = col_float("Brake") * 100.0 if "Brake" in df.columns else np.zeros(len(dist))
    if brake_vals.max() > 100.0:
        brake_vals = np.clip(brake_vals / 100.0, 0.0, 100.0)
    raw_drs = col_float("DRS")
    drs_vals = np.where(raw_drs >= 10, 100.0, 0.0)

    return _resample_arrays(
        dist=dist,
        grid=grid,
        speed=col_float("Speed"),
        throttle=col_float("Throttle"),
        rpm=col_float("RPM"),
        brake=brake_vals,
        gear=col_float("nGear"),
        drs=drs_vals,
    )


def _zone_metrics(speed: list[float]) -> dict[str, float]:
    n = len(speed)
    if n == 0:
        return {"top": 0, "t11_brake": 0, "t11_apex": 0, "t11_exit": 0, "t12_exit": 0, "t12_p50": 0, "t12_p100": 0}
    top_speed = max(speed)
    i_brake = min(n - 1, max(0, int(0.581 * (n - 1))))
    i_win_lo = min(n - 1, max(0, int(0.555 * (n - 1))))
    i_win_hi = min(n - 1, max(i_win_lo, int(0.675 * (n - 1))))
    i_exit = min(n - 1, max(0, int(0.647 * (n - 1))))
    i_t12 = min(n - 1, max(0, int(0.705 * (n - 1))))
    i_t12_50 = min(n - 1, max(0, int(0.718 * (n - 1))))
    i_t12_100 = min(n - 1, max(0, int(0.732 * (n - 1))))
    apex_speed = min(speed[i_win_lo : i_win_hi + 1])
    return {
        "top": round(top_speed, 1),
        "t11_brake": round(speed[i_brake], 1),
        "t11_apex": round(apex_speed, 1),
        "t11_exit": round(speed[i_exit], 1),
        "t12_exit": round(speed[i_t12], 1),
        "t12_p50": round(speed[i_t12_50], 1),
        "t12_p100": round(speed[i_t12_100], 1),
    }


def _openf1_paced_get(path: str, params: Any) -> requests.Response:
    import time
    global _openf1_last_ts
    with _openf1_lock:
        now = time.monotonic()
        wait = 0.38 - (now - _openf1_last_ts)
        if wait > 0:
            time.sleep(wait)
        _openf1_last_ts = time.monotonic()
    resp = requests.get(f"{OPENF1_BASE}/{path}", params=params, timeout=25)
    if resp.status_code == 429:
        time.sleep(1.1)
        resp = requests.get(f"{OPENF1_BASE}/{path}", params=params, timeout=25)
    return resp


def _openf1_get(path: str, params: dict[str, Any]) -> list[dict[str, Any]]:
    resp = _openf1_paced_get(path, params)
    if resp.status_code == 404:
        return []
    if resp.status_code >= 400:
        raise HTTPException(status_code=502, detail=f"OpenF1 archive error ({resp.status_code}): {resp.text[:200]}")
    data = resp.json()
    return data if isinstance(data, list) else []


def _find_openf1_session(year: int, session: Any, session_code: str) -> dict[str, Any]:
    target_name = OPENF1_SESSION_NAMES.get(session_code, session_code)
    location = str(session.event.get("Location", "")).strip()
    country = str(session.event.get("Country", "")).strip()

    sessions = _openf1_get("sessions", {"year": year, "session_name": target_name})
    if not sessions:
        sessions = _openf1_get("sessions", {"year": year})

    for s in sessions:
        loc = str(s.get("location", "")).lower()
        ctry = str(s.get("country_name", "")).lower()
        short = str(s.get("circuit_short_name", "")).lower()
        sname = str(s.get("session_name", "")).lower()
        if sname != target_name.lower():
            continue
        if (location and (location.lower() in loc or location.lower() in short)) or (
            country and country.lower() in ctry
        ):
            return s

    raise HTTPException(
        status_code=404,
        detail=f"No historical telemetry session found for {year} {session.event.get('EventName')} ({target_name}).",
    )


def _openf1_historical_driver(
    session_key: int,
    fastf1_session: Any,
    driver_code: str,
    requested_lap: Optional[int],
    samples: int,
) -> tuple[dict[str, Any], float]:
    # Resolve driver number from FastF1 results or OpenF1 /drivers
    driver_num: Optional[int] = None
    full_name = driver_code
    team_name = ""
    team_color = None
    position: Optional[int] = None

    try:
        res = fastf1_session.results
        if res is not None and not res.empty:
            m = res[res["Abbreviation"] == driver_code]
            if not m.empty:
                row = m.iloc[0]
                driver_num = _safe_int(row.get("DriverNumber"))
                full_name = str(row.get("FullName") or driver_code)
                team_name = str(row.get("TeamName") or "")
                team_color = str(row.get("TeamColor") or "") or None
                position = _safe_int(row.get("Position"))
    except Exception:
        pass

    if driver_num is None:
        o_drivers = _openf1_get("drivers", {"session_key": session_key, "name_acronym": driver_code})
        if o_drivers:
            d0 = o_drivers[0]
            driver_num = _safe_int(d0.get("driver_number"))
            full_name = str(d0.get("full_name") or driver_code)
            team_name = str(d0.get("team_name") or "")
            team_color = d0.get("team_colour")

    if driver_num is None:
        raise HTTPException(status_code=404, detail=f"Driver {driver_code} did not participate in this session.")

    laps_raw = _openf1_get("laps", {"session_key": session_key, "driver_number": driver_num})
    if not laps_raw:
        raise HTTPException(status_code=404, detail=f"No lap records found for {driver_code} in this session.")

    stints_raw = _openf1_get("stints", {"session_key": session_key, "driver_number": driver_num})
    stints: list[dict[str, Any]] = []
    for st in sorted(stints_raw, key=lambda x: x.get("stint_number") or 0):
        ls = _safe_int(st.get("lap_start")) or 1
        le = _safe_int(st.get("lap_end")) or ls
        stints.append(
            {
                "stint_number": _safe_int(st.get("stint_number")) or 1,
                "compound": str(st.get("compound") or "UNKNOWN").upper(),
                "lap_start": ls,
                "lap_end": le,
                "laps_count": max(1, le - ls + 1),
                "tyre_age": _safe_int(st.get("tyre_age_at_start")),
                "fresh_tyre": (_safe_int(st.get("tyre_age_at_start")) == 0)
                if st.get("tyre_age_at_start") is not None
                else None,
            }
        )

    def compound_for_lap(lap_num: int) -> tuple[Optional[str], Optional[int]]:
        for st in stints:
            if st["lap_start"] <= lap_num <= st["lap_end"]:
                age_start = st["tyre_age"] or 0
                return st["compound"], age_start + (lap_num - st["lap_start"])
        return None, None

    timed_laps = [
        l for l in laps_raw if _safe_float(l.get("lap_duration")) and _safe_float(l.get("lap_duration")) > 20 and l.get("date_start")
    ]
    if not timed_laps:
        raise HTTPException(status_code=404, detail=f"No timed laps with start timestamps for {driver_code}.")

    best_lap_num = min(timed_laps, key=lambda l: float(l["lap_duration"])).get("lap_number")
    lap_summaries: list[dict[str, Any]] = []
    for l in sorted(timed_laps, key=lambda x: int(x.get("lap_number") or 0)):
        ln = _safe_int(l.get("lap_number")) or 0
        comp, age = compound_for_lap(ln)
        lap_summaries.append(
            {
                "lap_number": ln,
                "lap_time_s": round(float(l["lap_duration"]), 3),
                "sector_1_s": _safe_float(l.get("duration_sector_1")),
                "sector_2_s": _safe_float(l.get("duration_sector_2")),
                "sector_3_s": _safe_float(l.get("duration_sector_3")),
                "compound": comp,
                "tyre_life": age,
                "is_personal_best": (ln == best_lap_num),
            }
        )

    if requested_lap is not None:
        chosen = next((l for l in timed_laps if _safe_int(l.get("lap_number")) == requested_lap), None)
        if chosen is None:
            raise HTTPException(status_code=404, detail=f"Lap {requested_lap} not found for {driver_code}.")
    else:
        chosen = min(timed_laps, key=lambda l: float(l["lap_duration"]))

    lap_num = _safe_int(chosen.get("lap_number")) or 1
    lap_dur = float(chosen["lap_duration"])
    dt_start = datetime.fromisoformat(str(chosen["date_start"]).replace("Z", "+00:00"))
    dt_end = dt_start + timedelta(seconds=lap_dur + 0.5)

    car_resp = _openf1_paced_get(
        "car_data",
        [
            ("session_key", session_key),
            ("driver_number", driver_num),
            ("date>", (dt_start - timedelta(seconds=0.3)).isoformat()),
            ("date<", dt_end.isoformat()),
        ],
    )
    if car_resp.status_code >= 400:
        raise HTTPException(status_code=502, detail=f"OpenF1 car_data error ({car_resp.status_code})")
    car_raw = car_resp.json()
    if not isinstance(car_raw, list) or len(car_raw) < 5:
        raise HTTPException(
            status_code=404,
            detail=f"Insufficient car telemetry points returned for {driver_code} lap {lap_num}.",
        )

    # Sort chronologically and integrate speed over time to compute distance along the lap.
    car_raw.sort(key=lambda r: str(r.get("date", "")))
    times = [datetime.fromisoformat(str(r["date"]).replace("Z", "+00:00")).timestamp() for r in car_raw]
    speeds = np.array([float(r.get("speed") or 0.0) for r in car_raw], dtype=float)
    throttles = np.array([float(r.get("throttle") or 0.0) for r in car_raw], dtype=float)
    rpms = np.array([float(r.get("rpm") or 0.0) for r in car_raw], dtype=float)
    brakes = np.array([min(100.0, max(0.0, float(r.get("brake") or 0.0))) for r in car_raw], dtype=float)
    gears = np.array([float(r.get("n_gear") or 0.0) for r in car_raw], dtype=float)
    drs_raw = np.array([float(r.get("drs") or 0.0) for r in car_raw], dtype=float)
    drs = np.where(drs_raw >= 10, 100.0, 0.0)

    dist = np.zeros(len(car_raw), dtype=float)
    for i in range(1, len(car_raw)):
        dt = max(0.0, min(2.0, times[i] - times[i - 1]))
        v_avg_ms = ((speeds[i] + speeds[i - 1]) / 2.0) / 3.6
        dist[i] = dist[i - 1] + v_avg_ms * dt

    total_dist = float(dist[-1]) if dist[-1] > 500 else 5000.0
    grid = np.linspace(0.0, total_dist, samples)
    resampled = _resample_arrays(dist, grid, speeds, throttles, rpms, brakes, gears, drs)

    comp, age = compound_for_lap(lap_num)
    s1 = _safe_float(chosen.get("duration_sector_1"))
    s2 = _safe_float(chosen.get("duration_sector_2"))
    s3 = _safe_float(chosen.get("duration_sector_3"))

    driver_payload = {
        "code": driver_code,
        "driver_number": str(driver_num),
        "full_name": full_name,
        "team_name": team_name,
        "team_color": team_color,
        "position": position,
        "lap_number": lap_num,
        "lap_time_s": round(lap_dur, 3),
        "sector_1_s": round(s1, 3) if s1 else None,
        "sector_2_s": round(s2, 3) if s2 else None,
        "sector_3_s": round(s3, 3) if s3 else None,
        "compound": comp,
        "tyre_life": age,
        "top_speed_kmh": round(max(resampled["speed"]), 1),
        "zone_metrics": _zone_metrics(resampled["speed"]),
        "telemetry": resampled,
        "stints": stints,
        "laps": lap_summaries,
    }
    return driver_payload, total_dist


@app.get("/health")
def health() -> dict[str, Any]:
    return {
        "status": "ok",
        "fastf1_version": fastf1.__version__,
        "cache_mode": "in_memory_only",
        "f1tv_authenticated": _has_f1tv_credentials(),
        "cached_sessions": len(_session_cache),
        "cached_payloads": len(_payload_cache),
    }


@app.get("/api/fastf1/sessions")
async def get_sessions(
    year: int = Query(..., ge=2018, le=2030),
    event: Optional[str] = Query(None),
) -> dict[str, Any]:
    def _work() -> dict[str, Any]:
        try:
            schedule = fastf1.get_event_schedule(year, include_testing=False)
        except Exception as exc:
            raise HTTPException(status_code=502, detail=f"Failed to fetch FastF1 schedule for {year}: {exc}") from exc

        if event:
            norm = _normalize_event(event).lower()
            token = norm.replace(" grand prix", "").strip()
            matched = schedule[
                schedule["EventName"].str.lower().str.contains(token, na=False)
                | schedule["Location"].str.lower().str.contains(token, na=False)
                | schedule["Country"].str.lower().str.contains(token, na=False)
            ]
            rows = matched if not matched.empty else schedule
        else:
            rows = schedule

        events_out: list[dict[str, Any]] = []
        for _, row in rows.iterrows():
            sessions_out = []
            for idx in range(1, 6):
                sname = row.get(f"Session{idx}")
                if pd.isna(sname) or not str(sname).strip():
                    continue
                sname_str = str(sname).strip()
                code = {
                    "Practice 1": "FP1",
                    "Practice 2": "FP2",
                    "Practice 3": "FP3",
                    "Sprint Qualifying": "SQ",
                    "Sprint Shootout": "SS",
                    "Sprint": "S",
                    "Qualifying": "Q",
                    "Race": "R",
                }.get(sname_str, sname_str)
                sdate = row.get(f"Session{idx}DateUtc")
                sessions_out.append(
                    {
                        "code": code,
                        "name": sname_str,
                        "date_utc": sdate.isoformat() if pd.notna(sdate) and hasattr(sdate, "isoformat") else None,
                    }
                )
            events_out.append(
                {
                    "round_number": _safe_int(row.get("RoundNumber")),
                    "event_name": str(row.get("EventName", "")),
                    "location": str(row.get("Location", "")),
                    "country": str(row.get("Country", "")),
                    "sessions": sessions_out,
                }
            )
        return {"source": "fastf1", "year": year, "events": events_out}

    return await asyncio.to_thread(_work)


@app.get("/api/fastf1/drivers")
async def get_drivers(
    year: int = Query(..., ge=2018, le=2030),
    event: str = Query(...),
    session: str = Query("Q"),
) -> dict[str, Any]:
    def _work() -> dict[str, Any]:
        sess = _load_fastf1_session_sync(year, event, session, want_full=False)
        drivers: list[dict[str, Any]] = []
        seen: set[str] = set()

        if sess.results is not None and not sess.results.empty:
            for _, row in sess.results.iterrows():
                code = str(row.get("Abbreviation", "")).strip()
                if not code or code in seen:
                    continue
                seen.add(code)
                drivers.append(
                    {
                        "code": code,
                        "driver_number": str(row.get("DriverNumber", "")),
                        "first_name": str(row.get("FirstName", "")),
                        "last_name": str(row.get("LastName", "")),
                        "full_name": str(row.get("FullName", code)),
                        "team_name": str(row.get("TeamName", "")),
                        "team_color": str(row.get("TeamColor", "")) or None,
                        "position": _safe_int(row.get("Position")),
                    }
                )

        return {
            "source": "fastf1",
            "year": year,
            "event": str(sess.event["EventName"]),
            "session": session.upper(),
            "drivers": drivers,
        }

    return await asyncio.to_thread(_work)


@app.get("/api/fastf1/compare")
async def compare_drivers(
    year: int = Query(..., ge=2018, le=2030),
    event: str = Query(...),
    session: str = Query("Q"),
    driver_a: str = Query(..., min_length=2, max_length=4),
    driver_b: str = Query(..., min_length=2, max_length=4),
    lap_a: Optional[int] = Query(None, ge=1),
    lap_b: Optional[int] = Query(None, ge=1),
    samples: int = Query(201, ge=50, le=401),
) -> dict[str, Any]:
    code_a = driver_a.strip().upper()
    code_b = driver_b.strip().upper()
    norm_event = _normalize_event(event)
    norm_sess = session.strip().upper()
    cache_key = (year, norm_event, norm_sess, code_a, code_b, lap_a, lap_b, samples)

    with _cache_lock:
        if cache_key in _payload_cache:
            _payload_cache.move_to_end(cache_key)
            return _payload_cache[cache_key]

    def _work() -> dict[str, Any]:
        use_full_fastf1 = _has_f1tv_credentials()
        sess = _load_fastf1_session_sync(year, norm_event, norm_sess, want_full=use_full_fastf1)

        if use_full_fastf1 and getattr(sess, "_laps", None) is not None and not sess.laps.empty:
            picked_a = _pick_driver_lap(sess, code_a, lap_a)
            picked_b = _pick_driver_lap(sess, code_b, lap_b)
            car_a = picked_a.get_car_data().add_distance()
            car_b = picked_b.get_car_data().add_distance()
            if car_a.empty or car_b.empty:
                raise HTTPException(status_code=404, detail="FastF1 returned empty telemetry for one or both drivers.")
            max_dist = float(
                max(
                    pd.to_numeric(car_a["Distance"], errors="coerce").max(),
                    pd.to_numeric(car_b["Distance"], errors="coerce").max(),
                )
            )
            grid = np.linspace(0.0, max_dist, samples)
            res_a = _resample_fastf1_lap(picked_a, grid)
            res_b = _resample_fastf1_lap(picked_b, grid)
            laps_a = sess.laps.pick_drivers(code_a)
            laps_b = sess.laps.pick_drivers(code_b)

            def make_ff1_driver(code: str, lap_obj: Any, res: dict[str, list[float]], dlaps: Any) -> dict[str, Any]:
                s1 = _td_seconds(lap_obj.get("Sector1Time"))
                s2 = _td_seconds(lap_obj.get("Sector2Time"))
                s3 = _td_seconds(lap_obj.get("Sector3Time"))
                lt = _td_seconds(lap_obj.get("LapTime")) or ((s1 + s2 + s3) if (s1 and s2 and s3) else None)
                info = None
                if sess.results is not None and not sess.results.empty:
                    m = sess.results[sess.results["Abbreviation"] == code]
                    if not m.empty:
                        info = m.iloc[0]
                return {
                    "code": code,
                    "driver_number": str(info.get("DriverNumber")) if info is not None else str(lap_obj.get("DriverNumber", "")),
                    "full_name": str(info.get("FullName")) if info is not None else code,
                    "team_name": str(info.get("TeamName")) if info is not None else str(lap_obj.get("Team", "")),
                    "team_color": str(info.get("TeamColor")) if info is not None and pd.notna(info.get("TeamColor")) else None,
                    "position": _extract_driver_position(sess, code),
                    "lap_number": _safe_int(lap_obj.get("LapNumber")),
                    "lap_time_s": round(lt, 3) if lt else None,
                    "sector_1_s": round(s1, 3) if s1 else None,
                    "sector_2_s": round(s2, 3) if s2 else None,
                    "sector_3_s": round(s3, 3) if s3 else None,
                    "compound": str(lap_obj.get("Compound")).upper() if pd.notna(lap_obj.get("Compound")) else None,
                    "tyre_life": _safe_int(lap_obj.get("TyreLife")),
                    "top_speed_kmh": round(max(res["speed"]), 1),
                    "zone_metrics": _zone_metrics(res["speed"]),
                    "telemetry": res,
                    "stints": _extract_stints(dlaps),
                    "laps": _extract_lap_summaries(dlaps),
                }

            payload = {
                "source": "fastf1",
                "telemetry_origin": "fastf1_direct",
                "is_live": False,
                "year": year,
                "event_name": str(sess.event["EventName"]),
                "location": str(sess.event.get("Location", "")),
                "session_code": norm_sess,
                "session_name": SESSION_LABELS.get(norm_sess, str(sess.name)),
                "circuit_length_m": round(max_dist, 1),
                "samples": samples,
                "distance_m": [round(float(d), 1) for d in grid],
                "driver_a": make_ff1_driver(code_a, picked_a, res_a, laps_a),
                "driver_b": make_ff1_driver(code_b, picked_b, res_b, laps_b),
            }
        else:
            # F1 LiveTiming requires F1TV credentials; use FastF1 event/results metadata
            # paired with historical telemetry, laps, sectors, and tyre stints from OpenF1 archive.
            o_sess = _find_openf1_session(year, sess, norm_sess)
            s_key = int(o_sess["session_key"])
            drv_a, dist_a = _openf1_historical_driver(s_key, sess, code_a, lap_a, samples)
            drv_b, dist_b = _openf1_historical_driver(s_key, sess, code_b, lap_b, samples)
            circuit_dist = max(dist_a, dist_b)
            grid = np.linspace(0.0, circuit_dist, samples)
            payload = {
                "source": "fastf1",
                "telemetry_origin": "fastf1_schedule_results_with_openf1_archive",
                "is_live": False,
                "year": year,
                "event_name": str(sess.event["EventName"]),
                "location": str(sess.event.get("Location", "")),
                "session_code": norm_sess,
                "session_name": SESSION_LABELS.get(norm_sess, str(sess.name)),
                "circuit_length_m": round(circuit_dist, 1),
                "samples": samples,
                "distance_m": [round(float(d), 1) for d in grid],
                "driver_a": drv_a,
                "driver_b": drv_b,
            }

        with _cache_lock:
            _payload_cache[cache_key] = payload
            _payload_cache.move_to_end(cache_key)
            while len(_payload_cache) > _PAYLOAD_CACHE_MAX:
                _payload_cache.popitem(last=False)

        return payload

    return await asyncio.to_thread(_work)


if __name__ == "__main__":
    import uvicorn

    uvicorn.run("main:app", host="127.0.0.1", port=8000, reload=False)
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
