"""Read local AI conversation usage and calculate per-account and per-project API estimates."""
import contextlib
import json
import os
import re
import sqlite3
import subprocess
from datetime import datetime, timedelta, timezone
from pathlib import Path

import codex_workspaces


def cache_path():
    return Path.home() / "Library/Caches/com.github.artemhobotun.ai-pulse/usage-scan.json"


def prices_path():
    return Path(__file__).with_name("prices.json")


def antigravity_account():
    return "antigravity"


def load_accounts():
    configured = {
        "claude-main": {"kind": "claude", "home": os.environ.get("CLAUDE_CONFIG_DIR", "~/.claude"), "label": "Claude"},
        "codex-main": {"kind": "codex", "home": os.environ.get("CODEX_HOME", "~/.codex"), "label": "Codex"},
        "antigravity": {"kind": "antigravity", "label": "Antigravity"},
    }
    try:
        registered = codex_workspaces.profiles()
    except (ValueError, OSError):
        registered = {}
    homes = {Path(profile["home"]) for profile in registered.values()}
    if Path(configured["codex-main"]["home"]).expanduser().resolve() in homes:
        del configured["codex-main"]
    for name, profile in registered.items():
        configured[name] = {"kind": "codex", "home": profile["home"], "label": profile["label"]}
    return configured


def all_rows(accounts):
    return scan_local(accounts)


HOME = Path.home()


TOKEN_FIELDS = ["input_tokens", "cached_input_tokens", "cache_write_input_tokens", "output_tokens"]


PRICE_KEYS = {"input_tokens": "input", "cached_input_tokens": "cached_input",
              "cache_write_input_tokens": "cache_write", "output_tokens": "output"}


def load_prices():
    try:
        return json.loads(prices_path().read_text(encoding="utf-8")).get("models") or {}
    except (OSError, ValueError):
        return {}


def now_iso():
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def local_date(ts):
    """Локальная дата (YYYY-MM-DD) из ISO-времени."""
    try:
        return datetime.fromisoformat(ts.replace("Z", "+00:00")).astimezone().strftime("%Y-%m-%d")
    except (ValueError, AttributeError):
        return None


def number(text):
    return int(text) if text not in (None, "") else None


WORKTREE_MARKERS = ("/.claude/worktrees/", "/.codex/worktrees/", "/.ai/cezar/worktrees/", "/worktrees/")


_projects = {}


def project_name(cwd):
    """Имя проекта по рабочей папке: рабочие копии (worktree) сводятся к основному репозиторию,
    внутри git-репозитория берётся корень, иначе имя папки. Результат кэшируется по cwd."""
    if not isinstance(cwd, str) or not cwd:
        return None
    if cwd not in _projects:
        _projects[cwd] = _project_name(cwd.rstrip("/") or "/")
    return _projects[cwd]


def _project_name(path):
    for marker in WORKTREE_MARKERS:
        head, found, tail = (path + "/").partition(marker)
        if not found or not head:
            continue
        if marker == "/.codex/worktrees/":  # ~/.codex/worktrees/<хеш>/<репозиторий>
            parts = tail.split("/")
            return parts[1] if len(parts) > 2 and parts[1] else os.path.basename(path)
        return os.path.basename(head)
    cur = path
    while cur not in ("/", "", str(HOME)):
        git = os.path.join(cur, ".git")
        if os.path.isdir(git):
            return os.path.basename(cur)
        if os.path.isfile(git):  # рабочая копия: «gitdir: <основной репозиторий>/.git/worktrees/X»
            try:
                with open(git, encoding="utf-8", errors="replace") as handle:
                    found = re.search(r"gitdir:\s*(.+?)/\.git/worktrees/", handle.read(1000))
            except OSError:
                found = None
            return os.path.basename(found.group(1)) if found else os.path.basename(cur)
        cur = os.path.dirname(cur)
    return os.path.basename(path)


def scan_claude_file(path):
    """Записи [ts, date, model, project, session, in, cache_write, cache_read, out, sidechain] по message.id."""
    messages = {}
    with open(path, "rb") as handle:
        for raw in handle:
            if b'"assistant"' not in raw or b'"usage"' not in raw:
                continue
            try:
                line = json.loads(raw)
            except ValueError:
                continue
            message = line.get("message")
            if line.get("type") != "assistant" or not isinstance(message, dict):
                continue
            usage = message.get("usage")
            model = message.get("model")
            key = message.get("id") or line.get("requestId")
            if not isinstance(usage, dict) or not key or not model or model.startswith("<"):
                continue
            entry = [line.get("timestamp"), local_date(line.get("timestamp")), model,
                     project_name(line.get("cwd")), line.get("sessionId"),
                     usage.get("input_tokens") or 0, usage.get("cache_creation_input_tokens") or 0,
                     usage.get("cache_read_input_tokens") or 0, usage.get("output_tokens") or 0,
                     bool(line.get("isSidechain"))]
            old = messages.get(key)
            if old is None or entry[8] >= old[8]:  # сообщение пишется несколько раз: берём финальную
                messages[key] = entry
    return {key: entry for key, entry in messages.items() if entry[1]}


@contextlib.contextmanager
def open_lines(path):
    """Строки jsonl; .zst распаковывается внешним `zstd` (в stdlib 3.9 его нет)."""
    if str(path).endswith(".zst"):
        try:
            out = subprocess.run(["zstd", "-dc", str(path)], capture_output=True, timeout=60, check=True).stdout
        except (OSError, subprocess.SubprocessError) as error:
            raise OSError("zstd: %s" % error)
        yield out.splitlines()
    else:
        with open(path, "rb") as handle:
            yield handle


def scan_codex_file(path):
    """Записи по (дата, модель, effort): расход = прирост total_token_usage между token_count."""
    session = project = surface = None
    model = effort = None
    prev = dict.fromkeys(("input_tokens", "cached_input_tokens", "output_tokens", "reasoning_output_tokens"), 0)
    groups = {}
    with open_lines(path) as handle:
        for raw in handle:
            if (b'"session_meta"' not in raw and b'"turn_context"' not in raw
                    and b'"token_count"' not in raw):
                continue
            try:
                line = json.loads(raw)
            except ValueError:
                continue
            payload = line.get("payload")
            if not isinstance(payload, dict):
                continue
            kind = line.get("type")
            if kind == "session_meta":
                session = payload.get("id") or session
                project = project_name(payload.get("cwd")) or project
                source = payload.get("source")
                if isinstance(source, dict):
                    surface = "subagent"
                else:
                    surface = {"exec": "script", "cli": "cli"}.get(source, "chat")
            elif kind == "turn_context":
                model = payload.get("model") or model
                effort = payload.get("effort") or effort
                project = project or project_name(payload.get("cwd"))
            elif kind == "event_msg" and payload.get("type") == "token_count":
                info = payload.get("info")
                total = info.get("total_token_usage") if isinstance(info, dict) else None
                if not isinstance(total, dict):
                    continue
                cur = {k: total.get(k) or 0 for k in prev}
                if cur["input_tokens"] < prev["input_tokens"]:  # счётчик сброшен
                    prev = dict.fromkeys(prev, 0)
                delta = {k: cur[k] - prev[k] for k in prev}
                prev = cur
                if not any(delta.values()):
                    continue
                date = local_date(line.get("timestamp"))
                if not date:
                    continue
                g = groups.setdefault((date, model, effort), [line.get("timestamp"), 0, 0, 0, 0, 0, 0])
                g[0] = line.get("timestamp")
                g[1] += delta["input_tokens"] - delta["cached_input_tokens"]
                g[2] += delta["cached_input_tokens"]
                g[3] += delta["output_tokens"]
                g[4] += delta["reasoning_output_tokens"]
                g[5] += 1
    return [[g[0], date, model, effort, project, session, surface, g[1], g[2], 0, g[3], g[4], g[5]]
            for (date, model, effort), g in groups.items()]


AGY_EFFORTS = ("low", "medium", "high", "xhigh", "max")


def agy_model_key(model, display=None, effort=None):
    """Ключ цены: gemini-4-hydrogen + (XHigh) -> gemini-4-hydrogen-xhigh; claude-*-thinking -> claude-*."""
    base = re.sub(r"-thinking$", "", model or "")
    if base.startswith("gemini-3.8-flash"):
        base = "gemini-3.8-flash"
    base = re.sub(r"-(low|medium|high)$", "", base) if base.startswith("gpt-oss") else base
    found = re.search(r"\((\w+)\)\s*$", display or "")
    level = (found.group(1) if found else effort or "").lower()
    if base.startswith("gemini-4-hydrogen") or base == "gemini-3.8-flash":
        if level in AGY_EFFORTS:
            return base + "-" + level
    return base or None


def pb_parse(data):
    """Минимальный разбор protobuf: список (поле, тип, значение); None, если это не protobuf."""
    out = []
    i = 0
    n = len(data)

    def varint(i):
        result = shift = 0
        while True:
            byte = data[i]
            i += 1
            result |= (byte & 0x7F) << shift
            shift += 7
            if byte < 0x80:
                return result, i

    try:
        while i < n:
            key, i = varint(i)
            kind = key & 7
            if kind == 0:
                value, i = varint(i)
                out.append((key >> 3, "v", value))
            elif kind == 2:
                size, i = varint(i)
                chunk = data[i:i + size]
                if len(chunk) != size:
                    return None
                i += size
                out.append((key >> 3, "b", chunk))
            elif kind == 1:
                i += 8
            elif kind == 5:
                i += 4
            else:
                return None
    except IndexError:
        return None
    return out


def pb_get(fields, number, kind="b"):
    return [v for f, t, v in fields or [] if f == number and t == kind]


def pb_find_uri(data, depth=0):
    """Первая строка file://... внутри вложенного protobuf."""
    for _, kind, value in pb_parse(data) or []:
        if kind != "b":
            continue
        if value.startswith(b"file://"):
            return value.decode("utf-8", "replace")
        if depth < 4:
            found = pb_find_uri(value, depth + 1)
            if found:
                return found
    return None


def scan_agy_db(path):
    """Расход одной беседы Antigravity: {cascade, project, first_ts, groups[(ts, date, model, in, cached, out, calls)]}.

    gen_metadata.data (protobuf): поле 1 -> {4: usage{2: input без кэша, 3: output (с thinking),
    5: cache read}, 19: id модели, 21: «Gemini 4 Hydrogen (XHigh)», 20: пары ключ/значение}.
    Время берётся из steps.metadata шага last_step_index.
    """
    wal = str(path) + "-wal"
    live = os.path.exists(wal) and os.path.getsize(wal) > 0
    conn = sqlite3.connect("file:%s?mode=%s" % (path, "ro" if live else "ro&immutable=1"), uri=True, timeout=5)
    try:
        cascade = None
        try:
            cascade = conn.execute("select cascade_id from trajectory_meta limit 1").fetchone()[0]
        except (sqlite3.Error, TypeError):
            pass
        step_ts = {}
        for idx, meta in conn.execute("select idx, metadata from steps"):
            head = pb_get(pb_parse(meta or b""), 1)
            secs = pb_get(pb_parse(head[0]), 1, "v") if head else []
            if secs:
                step_ts[idx] = secs[0]
        project = None
        blob = conn.execute("select data from trajectory_metadata_blob limit 1").fetchone()
        if blob and blob[0]:
            uri = pb_find_uri(blob[0])
            project = project_name(uri[len("file://"):]) if uri else None
        fallback = max(step_ts.values()) if step_ts else int(os.stat(path).st_mtime)
        groups = {}
        for (data,) in conn.execute("select data from gen_metadata order by idx"):
            top = pb_get(pb_parse(data), 1)
            inner = pb_parse(top[0]) if top else None
            usage = pb_parse(pb_get(inner, 4)[0]) if pb_get(inner, 4) else None
            if not usage:
                continue
            num = {f: v for f, t, v in usage if t == "v"}
            model = (pb_get(inner, 19) or [b""])[0].decode("utf-8", "replace")
            display = (pb_get(inner, 21) or [b""])[0].decode("utf-8", "replace")
            last = None
            for item in pb_get(inner, 20):
                pair = pb_parse(item) or []
                if pb_get(pair, 1) == [b"last_step_index"] and pb_get(pair, 2):
                    try:
                        last = int(pb_get(pair, 2)[0])
                    except ValueError:
                        pass
            secs = step_ts.get(last, fallback)
            ts = datetime.fromtimestamp(secs, timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
            key = (local_date(ts), agy_model_key(model, display))
            g = groups.setdefault(key, [ts, 0, 0, 0, 0])
            g[0] = max(g[0], ts)
            g[1] += num.get(2, 0)
            g[2] += num.get(5, 0)
            g[3] += num.get(3, 0)
            g[4] += 1
        first = min(step_ts.values()) if step_ts else None
        return dict(cascade=cascade or Path(path).stem, project=project, first_ts=first,
                    groups=[[g[0], d, m, g[1], g[2], g[3], g[4]] for (d, m), g in groups.items()])
    finally:
        conn.close()


def agy_dirs():
    env = os.environ.get("AI_USAGE_AGY_DIRS")
    if env:
        return [(Path(p), "cli") for p in env.split(":") if p]
    dirs = [(HOME / ".gemini/antigravity-cli/conversations", "cli"),
            (HOME / ".gemini/antigravity/conversations", "chat")]
    # Профили CLI (bin/agy-login): у каждого свой HOME и свой вход
    for profile in sorted((HOME / ".agy-profiles").glob("*/.gemini/antigravity-cli/conversations")):
        dirs.append((profile, "cli"))
    return dirs


def agy_files():
    found = []
    for folder, surface in agy_dirs():
        try:
            found += [(str(folder / n), surface) for n in sorted(os.listdir(folder)) if n.endswith(".db")]
        except OSError:
            pass
    return found


def agy_signature(path):
    st = os.stat(path)
    sig = [st.st_size, int(st.st_mtime)]
    try:
        wal = os.stat(path + "-wal")
        sig += [wal.st_size, int(wal.st_mtime)]
    except OSError:
        pass
    return sig


def scan_files(kind, home):
    folders = [home / "projects"] if kind == "claude" else [home / "sessions", home / "archived_sessions"]
    found = []
    for folder in folders:
        for base, _, names in os.walk(folder):
            found += [os.path.join(base, n) for n in names
                      if n.endswith(".jsonl") or (kind == "codex" and n.endswith(".jsonl.zst"))]
    return found


def scan_local(accounts):
    """Строки-расходы из логов Claude/Codex (с кэшем по path,size,mtime). Возвращает список dict."""
    try:
        cache = json.loads(cache_path().read_text(encoding="utf-8"))
        files_cache = cache["files"] if cache.get("version") == 2 else {}
    except (OSError, ValueError, KeyError, TypeError):
        files_cache = {}
    new_cache = {}
    changed = False
    out = []
    claude_seen = {}
    codex_seen = {}
    for account, spec in accounts.items():
        kind = spec.get("kind")
        if kind not in ("claude", "codex") or not spec.get("home"):
            continue
        home = Path(os.path.expanduser(spec["home"]))
        for path in scan_files(kind, home):
            try:
                st = os.stat(path)
            except OSError:
                continue
            sig = [st.st_size, int(st.st_mtime)]
            hit = files_cache.get(path)
            if hit and hit.get("sig") == sig and hit.get("kind") == kind:
                data = hit["data"]
            else:
                try:
                    data = scan_claude_file(path) if kind == "claude" else scan_codex_file(path)
                except OSError:
                    continue
                changed = True
            new_cache[path] = {"sig": sig, "kind": kind, "data": data}
            if kind == "claude":
                for key, e in data.items():
                    old = claude_seen.get((account, key))
                    if old is None or e[8] > old[8]:
                        claude_seen[(account, key)] = e
            elif data:
                # одна сессия может лежать и в sessions, и в archived_sessions: берём копию с большим расходом
                session = data[0][5] or path
                size = sum(e[7] + e[8] + e[10] for e in data)
                old = codex_seen.get((account, session))
                if old is None or size > old[0]:
                    codex_seen[(account, session)] = (size, account, data)
    for size, account, data in codex_seen.values():
        for e in data:
            out.append(dict(ts=e[0], date=e[1], account=account, model=e[2], effort=e[3],
                            project=e[4], run_id=e[5], surface=e[6], input_tokens=e[7],
                            cached_input_tokens=e[8], cache_write_input_tokens=e[9],
                            output_tokens=e[10], reasoning_output_tokens=e[11], calls=e[12],
                            source="exact"))
    agy_seen = {}
    active = antigravity_account()
    for path, surface in agy_files():
        try:
            sig = agy_signature(path)
        except OSError:
            continue
        hit = files_cache.get(path)
        if hit and hit.get("sig") == sig and hit.get("kind") == "agy":
            data, owner = hit["data"], hit.get("account") or active
        else:
            owner = (hit or {}).get("account") or active  # аккаунт беседы запоминаем при первом виде
            try:
                data = scan_agy_db(path)
            except (OSError, sqlite3.Error):
                continue
            changed = True
        new_cache[path] = {"sig": sig, "kind": "agy", "data": data, "account": owner}
        size = sum(g[3] + g[4] + g[5] for g in data["groups"])
        old = agy_seen.get(data["cascade"])
        if old is None or size > old[0]:
            agy_seen[data["cascade"]] = (size, owner, surface, data)
    for size, owner, surface, data in agy_seen.values():
        for g in data["groups"]:
            out.append(dict(ts=g[0], date=g[1], account=owner, model=g[2], effort=None,
                            project=data["project"], run_id=data["cascade"], surface=surface,
                            input_tokens=g[3], cached_input_tokens=g[4], cache_write_input_tokens=0,
                            output_tokens=g[5], reasoning_output_tokens=0, calls=g[6], source="exact"))
    for (account, _), e in claude_seen.items():
        out.append(dict(ts=e[0], date=e[1], account=account, model=e[2], effort=None, project=e[3],
                        run_id=e[4], surface="subagent" if e[9] else "cli", input_tokens=e[5],
                        cached_input_tokens=e[7], cache_write_input_tokens=e[6], output_tokens=e[8],
                        reasoning_output_tokens=0, calls=1, source="exact"))
    if changed or set(new_cache) != set(files_cache):
        try:
            path = cache_path()
            path.parent.mkdir(parents=True, exist_ok=True)
            tmp = path.with_name(path.name + ".%d.tmp" % os.getpid())
            tmp.write_text(json.dumps({"version": 2, "files": new_cache}, separators=(",", ":")),
                           encoding="utf-8")
            os.replace(tmp, path)
        except OSError:
            pass
    return out


def row_tokens(row):
    return sum(row.get(k) or 0 for k in TOKEN_FIELDS)


def row_cost(row, prices):
    """USD за строку или None, если токены есть, а цены (хотя бы одного нужного вида) нет."""
    price = prices.get(row.get("model") or "") or {}
    total = 0.0
    for field, key in PRICE_KEYS.items():
        count = row.get(field) or 0
        if not count:
            continue
        if not isinstance(price.get(key), (int, float)):
            return None
        total += count * price[key] / 1e6
    return total


def summarize(rows, prices):
    """Сумма по строкам: токены, calls, usd (None, если ни одной цены), unpriced, estimate, модели без цены."""
    s = dict(calls=0, input_tokens=0, cached_input_tokens=0, cache_write_input_tokens=0,
             output_tokens=0, tokens=0, usd=None, unpriced=False, estimate=False, no_price=set())
    for r in rows:
        s["calls"] += r.get("calls") or 0
        for k in TOKEN_FIELDS:
            s[k] += r.get(k) or 0
        tokens = row_tokens(r)
        s["tokens"] += tokens
        if r.get("source") != "exact":
            s["estimate"] = True
        if not tokens:
            continue
        cost = row_cost(r, prices)
        if cost is None:
            s["unpriced"] = True
            s["no_price"].add(r.get("model") or "?")
        else:
            s["usd"] = (s["usd"] or 0.0) + cost
    return s


def window_rows(rows, days, today=None):
    today = today or datetime.now().date()
    first = (today - timedelta(days=days - 1)).strftime("%Y-%m-%d")
    last = today.strftime("%Y-%m-%d")
    return [r for r in rows if first <= r["date"] <= last]


def pulse_accounts(accounts, rows):
    """Аккаунты для Sigmarium: из конфига (Antigravity — одна общая строка)."""
    return dict(accounts)


def pulse_costs(accounts=None, rows=None):
    """Данные для Sigmarium: строки по аккаунтам (сегодня/7/30) и таблица проект×аккаунт за 30 дней.

    *Partial = сумма USD известна только для части токенов (в панели «≥ $»); usd=None — цены нет вообще.
    """
    accounts = load_accounts() if accounts is None else accounts
    prices = load_prices()
    rows = all_rows(accounts) if rows is None else rows
    out = []
    for name, spec in pulse_accounts(accounts, rows).items():
        mine = [r for r in rows if r.get("account") == name]
        sums = {d: summarize(window_rows(mine, d), prices) for d in (1, 7, 30)}
        s30 = sums[30]
        out.append(dict(provider=spec.get("kind"), account=name, label=spec.get("label", name), status="ok",
                        currency="USD", todayUSD=rounded(sums[1]["usd"]),
                        last7DaysUSD=rounded(sums[7]["usd"]), last30DaysUSD=rounded(s30["usd"]),
                        todayPartial=sums[1]["unpriced"], last7DaysPartial=sums[7]["unpriced"],
                        last30DaysPartial=s30["unpriced"],
                        tokensToday=sums[1]["tokens"], tokens7Days=sums[7]["tokens"],
                        tokens30Days=s30["tokens"], calls30Days=s30["calls"],
                        estimate=any(s["estimate"] for s in sums.values()),
                        priceMissing=any(s["unpriced"] for s in sums.values()),
                        updatedAt=now_iso()))
    window = window_rows(rows, 30)
    projects = []
    keys = sorted({(r.get("project") or "—", r.get("account")) for r in window})
    for project, account in keys:
        part = [r for r in window if (r.get("project") or "—") == project and r.get("account") == account]
        s = summarize(part, prices)
        projects.append(dict(project=project, account=account, tokens=s["tokens"],
                             calls=s["calls"], usd=rounded(s["usd"]), estimate=s["estimate"],
                             priceMissing=s["unpriced"]))
    return out, projects


def rounded(value):
    return None if value is None else round(value, 6)
