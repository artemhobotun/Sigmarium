"""Read-only Lovable MCP client for Sigmarium: own OAuth client, token file, credit snapshot.

Sigmarium registers its own OAuth client (dynamic client registration) with read scopes only,
so it never touches the Claude Code or Codex Lovable logins and cannot spend credits.
"""

import base64
import hashlib
import http.server
import json
import os
from pathlib import Path
import secrets
import tempfile
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
import webbrowser

MCP_URL = "https://mcp.lovable.dev"
ISSUER = "https://lovable.dev/oauth"
SCOPES = "offline workspaces:read projects:read lovable:mcp"
CLIENT_NAME = "Sigmarium (read-only)"
TIMEOUT = 25
USER_AGENT = "Sigmarium/1"  # urllib's default agent gets 403 from Lovable


def token_path(home=None):
    home = Path.home() if home is None else home
    return home / ".config/ai-pulse/lovable-oauth.json"


def _opener():
    return urllib.request.build_opener(urllib.request.ProxyHandler({}))


def _post(url, data=None, json_body=None, headers=None):
    headers = dict(headers or {})
    headers.setdefault("User-Agent", USER_AGENT)
    if json_body is not None:
        body = json.dumps(json_body).encode()
        headers["Content-Type"] = "application/json"
    else:
        body = urllib.parse.urlencode(data or {}).encode()
        headers["Content-Type"] = "application/x-www-form-urlencoded"
    request = urllib.request.Request(url, data=body, headers=headers, method="POST")
    with _opener().open(request, timeout=TIMEOUT) as response:
        return response.read(), dict(response.headers)


def _metadata():
    request = urllib.request.Request(ISSUER + "/.well-known/oauth-authorization-server",
                                     headers={"User-Agent": USER_AGENT})
    with _opener().open(request, timeout=TIMEOUT) as r:
        return json.loads(r.read())


def _save(state, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=str(path.parent), prefix=".lovable-oauth.")
    with os.fdopen(fd, "w") as handle:
        json.dump(state, handle, indent=1)
    os.chmod(tmp, 0o600)
    os.replace(tmp, path)


def load(path=None):
    path = token_path() if path is None else path
    try:
        state = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    return state if isinstance(state, dict) and state.get("refresh_token") else None


def login(path=None, open_browser=True, timeout=300):
    """One-time browser login. Returns the saved state."""
    path = token_path() if path is None else path
    meta = _metadata()
    holder = {}

    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            query = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
            holder.update({k: v[0] for k, v in query.items()})
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.end_headers()
            self.wfile.write("<p>Sigmarium подключён к Lovable. Окно можно закрыть.</p>".encode())

        def log_message(self, *args):
            pass

    server = http.server.HTTPServer(("127.0.0.1", 0), Handler)
    redirect = "http://127.0.0.1:%d/callback" % server.server_port
    body, _ = _post(meta["registration_endpoint"], json_body={
        "client_name": CLIENT_NAME,
        "redirect_uris": [redirect],
        "grant_types": ["authorization_code", "refresh_token"],
        "response_types": ["code"],
        "token_endpoint_auth_method": "none",
        "scope": SCOPES,
    })
    client = json.loads(body)
    verifier = secrets.token_urlsafe(48)
    challenge = base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest()).rstrip(b"=").decode()
    state_token = secrets.token_urlsafe(16)
    url = meta["authorization_endpoint"] + "?" + urllib.parse.urlencode({
        "response_type": "code", "client_id": client["client_id"], "redirect_uri": redirect,
        "code_challenge": challenge, "code_challenge_method": "S256", "state": state_token,
        "scope": SCOPES, "resource": MCP_URL + "/",
    })
    print("Если браузер не открылся, откройте:\n" + url, flush=True)
    if open_browser:
        webbrowser.open(url)
    server.timeout = 1
    deadline = time.time() + timeout
    while "code" not in holder and "error" not in holder and time.time() < deadline:
        server.handle_request()
    server.server_close()
    if holder.get("state") != state_token or "code" not in holder:
        raise RuntimeError("вход не завершён: %s" % (holder.get("error") or "нет ответа"))
    body, _ = _post(meta["token_endpoint"], data={
        "grant_type": "authorization_code", "code": holder["code"], "redirect_uri": redirect,
        "client_id": client["client_id"], "code_verifier": verifier, "resource": MCP_URL + "/",
    })
    state = _with_tokens({"client_id": client["client_id"], "token_endpoint": meta["token_endpoint"]},
                         json.loads(body))
    _save(state, path)
    return state


def _with_tokens(state, tokens):
    state = dict(state)
    state["access_token"] = tokens["access_token"]
    if tokens.get("refresh_token"):
        state["refresh_token"] = tokens["refresh_token"]
    state["expires_at"] = int(time.time()) + int(tokens.get("expires_in") or 3600)
    return state


def access_token(path=None):
    path = token_path() if path is None else path
    state = load(path)
    if state is None:
        return None
    if state.get("expires_at", 0) - 120 > time.time():
        return state["access_token"]
    body, _ = _post(state["token_endpoint"], data={
        "grant_type": "refresh_token", "refresh_token": state["refresh_token"],
        "client_id": state["client_id"], "resource": MCP_URL + "/",
    })
    state = _with_tokens(state, json.loads(body))
    _save(state, path)
    return state["access_token"]


def _parse_rpc(raw):
    text = raw.decode("utf-8", "replace").strip()
    if text.startswith("{"):
        return json.loads(text)
    found = None
    for line in text.splitlines():  # text/event-stream
        if line.startswith("data:"):
            try:
                message = json.loads(line[5:].strip())
            except ValueError:
                continue
            if isinstance(message, dict) and "id" in message:
                found = message
    if found is None:
        raise ValueError("пустой ответ MCP")
    return found


class Session:
    def __init__(self, token):
        self.headers = {"Authorization": "Bearer " + token,
                        "Accept": "application/json, text/event-stream"}
        self.next_id = 1
        result = self.rpc("initialize", {"protocolVersion": "2025-06-18", "capabilities": {},
                                         "clientInfo": {"name": "sigmarium", "version": "1"}})
        self.server = result.get("serverInfo", {})
        self.notify("notifications/initialized")

    def notify(self, method):
        try:
            _post(MCP_URL, json_body={"jsonrpc": "2.0", "method": method}, headers=self.headers)
        except urllib.error.HTTPError:
            pass

    def rpc(self, method, params=None):
        message = {"jsonrpc": "2.0", "id": self.next_id, "method": method, "params": params or {}}
        self.next_id += 1
        raw, headers = _post(MCP_URL, json_body=message, headers=self.headers)
        session_id = {k.lower(): v for k, v in headers.items()}.get("mcp-session-id")
        if session_id:
            self.headers["Mcp-Session-Id"] = session_id
        reply = _parse_rpc(raw)
        if "error" in reply:
            raise RuntimeError(reply["error"].get("message", "ошибка MCP"))
        return reply.get("result", {})

    def call(self, tool, arguments=None):
        result = self.rpc("tools/call", {"name": tool, "arguments": arguments or {}})
        if result.get("isError"):
            raise RuntimeError(_text(result) or "ошибка инструмента %s" % tool)
        if isinstance(result.get("structuredContent"), (dict, list)):
            return result["structuredContent"]
        text = _text(result)
        try:
            return json.loads(text)
        except ValueError:
            return {"text": text}


def _text(result):
    return "\n".join(part.get("text", "") for part in result.get("content", [])
                     if isinstance(part, dict) and part.get("type") == "text")
