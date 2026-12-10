"""Bind a Codex CLI home to one ChatGPT user and workspace."""

import base64
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
from datetime import datetime, timezone
from threading import Timer
from uuid import UUID


PERSONAL = {"free", "go", "plus", "pro", "prolite", "pro_lite", "prolite2"}
BUSINESS = {"team", "business", "business_standard", "business_premium"}
IDENTITY_FIELDS = ("workspaceID", "userID", "emailSha256")


def settings_path():
    return Path.home() / ".config/ai-pulse/codex-workspaces.json"


def cli_path():
    for candidate in (shutil.which("codex"),
                      Path.home() / ".local/bin/codex",
                      "/Applications/Codex.app/Contents/Resources/codex",
                      "/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex"):
        if candidate and os.path.isfile(candidate) and os.access(candidate, os.X_OK):
            return str(candidate)
    return None


def email_hash(email):
    return hashlib.sha256(email.strip().casefold().encode()).hexdigest()


def eligible_id(name, kind):
    if kind not in ("personal", "business"):
        return False
    numbered = r"codex-(?:[3-9]|[1-9][0-9]+)"
    return (name == "codex-main" and kind == "personal"
            or bool(re.fullmatch(fr"codex-{kind}-[a-z0-9-]+", name))
            or bool(re.fullmatch(numbered if kind == "personal" else numbered + "-business", name)))


def profiles():
    try:
        raw = json.loads(settings_path().read_text())
    except FileNotFoundError:
        return {}
    if not isinstance(raw, dict):
        raise ValueError("ожидается объект с профилями Codex")
    homes = set()
    identities = set()
    for name, profile in raw.items():
        if not isinstance(profile, dict) or not eligible_id(name, profile.get("kind")):
            raise ValueError("некорректный идентификатор профиля Codex")
        try:
            configured_home = Path(profile["home"]).expanduser()
            home = configured_home.resolve()
            workspace = str(UUID(profile["workspaceID"]))
            user = profile["userID"]
            valid = (configured_home.is_absolute()
                     and isinstance(user, str) and bool(user)
                     and re.fullmatch(r"[0-9a-f]{64}", profile["emailSha256"])
                     and isinstance(profile["label"], str) and bool(profile["label"].strip()))
        except (KeyError, TypeError, AttributeError, ValueError):
            valid = False
        if not valid or home in homes or (workspace, user) in identities:
            raise ValueError("некорректная или повторная привязка профиля Codex")
        homes.add(home)
        identities.add((workspace, user))
        profile.update(home=str(home), workspaceID=workspace)
    return raw


def auth_identity(home):
    """Read the effective workspace from the access token, not the sign-in ID token."""
    try:
        data = json.loads((Path(home) / "auth.json").read_text())
        if data.get("auth_mode") != "chatgpt":
            return None
        tokens = data["tokens"]
        payload = tokens["access_token"].split(".")[1]
        claims = json.loads(base64.urlsafe_b64decode(payload + "=" * (-len(payload) % 4)))
        auth = claims["https://api.openai.com/auth"]
        workspace = str(UUID(auth["chatgpt_account_id"]))
        if workspace != str(UUID(tokens["account_id"])):
            return None
        user = auth["chatgpt_user_id"]
        email = claims["https://api.openai.com/profile"]["email"]
        plan = auth["chatgpt_plan_type"].lower()
        if not isinstance(user, str) or not user or not isinstance(email, str) or "@" not in email:
            return None
    except (OSError, ValueError, TypeError, AttributeError, KeyError, IndexError):
        return None
    return dict(workspaceID=workspace, userID=user, emailSha256=email_hash(email), plan=plan)


def matches(profile, identity):
    if not identity or any(identity[key] != profile[key] for key in IDENTITY_FIELDS):
        return False
    plans = PERSONAL if profile["kind"] == "personal" else BUSINESS
    return identity["plan"] in plans


def binding_id(profile):
    values = [profile[key] for key in IDENTITY_FIELDS]
    return hashlib.sha256(json.dumps(values).encode()).hexdigest()


def environment(profile):
    env = {key: value for key, value in os.environ.items()
           if not key.startswith(("OPENAI_", "CODEX_", "ANTHROPIC_", "CLAUDE_CODE_"))}
    env["CODEX_HOME"] = profile["home"]
    return env


def options(profile):
    return [
        "-c", 'forced_login_method="chatgpt"',
        "-c", 'model_provider="openai"',
        "-c", 'cli_auth_credentials_store="file"',
        "-c", "forced_chatgpt_workspace_id=" + json.dumps(profile["workspaceID"]),
    ]


def read_usage(cli, profile):
    """Read a pinned workspace without submitting a model prompt."""
    if not matches(profile, auth_identity(profile["home"])):
        return {"issue": "workspace-login"}
    if not cli:
        return {"issue": "workspace-cli"}

    command = [cli, *options(profile), "app-server"]
    try:
        with subprocess.Popen(command, env=environment(profile), cwd=profile["home"], text=True,
                              stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL) as server:
            def send(message):
                server.stdin.write(json.dumps(message) + "\n")
                server.stdin.flush()

            def request(number, method, params=None):
                message = {"id": number, "method": method}
                if params is not None:
                    message["params"] = params
                send(message)
                for line in server.stdout:
                    reply = json.loads(line)
                    if isinstance(reply, dict) and reply.get("id") == number:
                        return reply.get("result") or {}
                return {}

            timeout = Timer(10, server.kill)
            timeout.start()
            try:
                request(1, "initialize", {"clientInfo": {"name": "ai_pulse", "version": "1"}})
                send({"method": "initialized"})
                account = request(2, "account/read", {"refreshToken": False}).get("account") or {}
                email = account.get("email")
                if (account.get("type") != "chatgpt" or not isinstance(email, str)
                        or email_hash(email) != profile["emailSha256"]):
                    return {"issue": "workspace-login"}
                limits = request(3, "account/rateLimits/read").get("rateLimits") or {}
            finally:
                timeout.cancel()
                server.kill()
    except (OSError, ValueError, AttributeError):
        return {"issue": "workspace-quota"}

    if not matches(profile, auth_identity(profile["home"])):
        return {"issue": "workspace-login"}
    usage = {"accountEmail": email, "loginMethod": account.get("planType"),
             "updatedAt": datetime.now(timezone.utc).isoformat(timespec="seconds")}
    for slot in ("primary", "secondary"):
        window = limits.get(slot)
        if isinstance(window, dict):
            reset = window.get("resetsAt")
            try:
                resets_at = datetime.fromtimestamp(reset, timezone.utc).isoformat() if type(reset) is int else None
            except (ValueError, OSError, OverflowError):
                resets_at = None
            usage[slot] = {"usedPercent": window.get("usedPercent"),
                           "windowMinutes": window.get("windowDurationMins"), "resetsAt": resets_at}
    if not any(slot in usage for slot in ("primary", "secondary")):
        return {"usage": usage, "issue": "workspace-quota"}
    return {"usage": usage}
