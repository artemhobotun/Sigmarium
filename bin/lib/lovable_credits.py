"""Lovable credit snapshot for Sigmarium.

Lovable's MCP reports credit *usage* by day, not the balance. Sigmarium therefore shows:
- daily build credits: DAILY minus today's build usage, resets at 00:00 UTC;
- balance: an estimate from a baseline the owner set (`bin/lovable set-balance N`), minus
  usage beyond the daily credits since then (run usage counted in full, to stay on the safe side).
"""

from datetime import date, datetime, time, timedelta, timezone
import json
import os
from pathlib import Path
import tempfile

DAILY = 5
CACHE_SECONDS = 240


def config_path(home=None):
    home = Path.home() if home is None else home
    return home / ".config/ai-pulse/lovable.json"


def cache_path(home=None):
    home = Path.home() if home is None else home
    return home / "Library/Caches/com.github.artemhobotun.ai-pulse/lovable.json"


def _read(path):
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    return data if isinstance(data, dict) else None


def _write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=str(path.parent), prefix=".lovable.")
    with os.fdopen(fd, "w") as handle:
        json.dump(data, handle, ensure_ascii=False, indent=1)
    os.chmod(tmp, 0o600)
    os.replace(tmp, path)


def workspace_ids(listing):
    items = listing
    if isinstance(listing, dict):
        for key in ("workspaces", "items", "data", "results"):
            if isinstance(listing.get(key), list):
                items = listing[key]
                break
    if not isinstance(items, list):
        return []
    return [w.get("id") for w in items if isinstance(w, dict) and isinstance(w.get("id"), str)]


def _num(value):
    return float(value) if isinstance(value, (int, float)) and not isinstance(value, bool) else 0.0


def daily_usage(rows):
    """{'YYYY-MM-DD': (build, run)} from get_workspace_credit_usage(interval=day)."""
    rows = rows.get("data") if isinstance(rows, dict) else rows
    found = {}
    for row in rows if isinstance(rows, list) else []:
        if isinstance(row, dict) and isinstance(row.get("period_start"), str):
            found[row["period_start"][:10]] = (_num(row.get("build")), _num(row.get("run")))
    return found


def beyond_daily(days):
    """Credits taken from the balance: build above the daily grant, plus all run usage."""
    return sum(max(0.0, build - DAILY) + run for build, run in days.values())


def estimate(config, days, today):
    """Estimated balance, or None without a baseline."""
    if not isinstance(config, dict) or not isinstance(config.get("balance"), (int, float)):
        return None
    try:
        start = date.fromisoformat(str(config.get("asOf")))
    except ValueError:
        return None
    spent = beyond_daily({d: v for d, v in days.items() if start.isoformat() <= d <= today.isoformat()})
    return max(0.0, float(config["balance"]) - (spent - _num(config.get("spentAtSet"))))


def card(identity, days, config, now):
    today = now.astimezone(timezone.utc).date()
    build_today = days.get(today.isoformat(), (0.0, 0.0))[0]
    reset = datetime.combine(today + timedelta(days=1), time(0), tzinfo=timezone.utc)
    windows = [{"kind": "daily", "remainingPercent": round(max(0.0, DAILY - build_today) / DAILY * 100, 4),
                "resetsAt": reset.isoformat(timespec="seconds"), "windowMinutes": None,
                "modelTitle": "День · %s из %d" % (_fmt(max(0.0, DAILY - build_today)), DAILY)}]
    balance = estimate(config, days, today)
    if balance is not None:
        base = float(config["balance"]) or 1.0
        windows.append({"kind": "balance", "remainingPercent": round(min(100.0, balance / base * 100), 4),
                        "resetsAt": None, "windowMinutes": None,
                        "modelTitle": "Баланс ≈ %s" % _fmt(balance)})
    return {"id": "lovable", "provider": "lovable", "label": identity.get("workspace") or "Lovable",
            "accountEmail": identity.get("email"), "plan": identity.get("plan"),
            "hasEmail": bool(identity.get("email")), "hasPlan": bool(identity.get("plan")),
            "status": "ok" if balance is not None else "partial",
            "updatedAt": now.astimezone(timezone.utc).isoformat(timespec="seconds"),
            "windows": windows, "desktopTarget": "lovable"}


def _fmt(value):
    return ("%.1f" % value).rstrip("0").rstrip(".")


def fetch(session_factory, since):
    """Identity and per-day usage from the Lovable MCP (read-only tools only)."""
    session = session_factory()
    me = session.call("get_me")
    listing = session.call("list_workspaces")
    workspaces = listing.get("workspaces", []) if isinstance(listing, dict) else []
    owned = [w for w in workspaces if isinstance(w, dict) and w.get("id")]
    if not owned:
        raise RuntimeError("нет рабочего пространства Lovable")
    workspace = owned[0]
    rows = session.call("get_workspace_credit_usage", {
        "workspace_id": workspace["id"], "start_date": since.isoformat(), "interval": "day", "limit": 100})
    identity = {"email": me.get("email") if isinstance(me, dict) else None,
                "workspace": workspace.get("name"), "plan": workspace.get("plan"), "workspaceId": workspace["id"]}
    return identity, daily_usage(rows)


def snapshot(session_factory=None, home=None, now=None, use_cache=True):
    """Sigmarium card for Lovable, or None when Sigmarium is not connected."""
    import lovable_mcp
    home = Path.home() if home is None else home
    now = now or datetime.now(timezone.utc)
    if lovable_mcp.load(lovable_mcp.token_path(home)) is None:
        return None
    cached = _read(cache_path(home)) if use_cache else None
    if cached and now.timestamp() - _num(cached.get("fetchedAt")) < CACHE_SECONDS:
        return cached.get("card")
    config = _read(config_path(home))
    today = now.astimezone(timezone.utc).date()
    since = today - timedelta(days=1)
    if config and config.get("asOf"):
        try:
            since = min(since, date.fromisoformat(str(config["asOf"])))
        except ValueError:
            pass
    since = max(since, today - timedelta(days=399))
    if session_factory is None:
        def session_factory():
            return lovable_mcp.Session(lovable_mcp.access_token(lovable_mcp.token_path(home)))
    try:
        identity, days = fetch(session_factory, since)
    except Exception as error:  # noqa: BLE001 - network/auth problems become a card state
        if cached and cached.get("card"):
            stale = dict(cached["card"], status="error")
            return stale
        return {"id": "lovable", "provider": "lovable", "label": "Lovable", "status": "error",
                "updatedAt": None, "windows": [], "issue": "lovable-unavailable",
                "hasEmail": False, "hasPlan": False, "error": str(error)[:200]}
    result = card(identity, days, config, now)
    _write(cache_path(home), {"fetchedAt": now.timestamp(), "card": result})
    return result


def set_balance(balance, session_factory=None, home=None, now=None):
    """Remember the balance shown in Lovable now; later usage is subtracted from it."""
    import lovable_mcp
    home = Path.home() if home is None else home
    now = now or datetime.now(timezone.utc)
    today = now.astimezone(timezone.utc).date()
    if session_factory is None:
        def session_factory():
            return lovable_mcp.Session(lovable_mcp.access_token(lovable_mcp.token_path(home)))
    _, days = fetch(session_factory, today)
    config = {"balance": float(balance), "asOf": today.isoformat(),
              "spentAtSet": beyond_daily({k: v for k, v in days.items() if k == today.isoformat()})}
    _write(config_path(home), config)
    cache_path(home).unlink(missing_ok=True)
    return config
