from copy import deepcopy
import json
from pathlib import Path
import runpy
from tempfile import TemporaryDirectory
import textwrap
import unittest
from unittest.mock import patch
from uuid import uuid4
from base64 import urlsafe_b64encode


ROOT = Path(__file__).resolve().parents[2]
DATA = runpy.run_path(str(ROOT / "bin/sigmarium-data"))
GLOBALS = DATA["snapshot"].__globals__
STAMP = "2026-01-10T18:00:00.123+00:00"


def row(provider, email, used):
    return {"provider": provider, "usage": {
        "accountEmail": email, "loginMethod": "Plus", "updatedAt": STAMP,
        "primary": {"usedPercent": used, "windowMinutes": 300, "resetsAt": STAMP},
        "secondary": {"usedPercent": 100, "windowMinutes": 10080},
    }}


class QuotaTests(unittest.TestCase):
    def test_single_account_without_local_settings(self):
        def capture(cli, command, *args):
            if command == "config":
                return [{"provider": "codex", "enabled": True}, {"provider": "claude", "enabled": False}]
            self.assertEqual(args[:2], ("--provider", "codex"))
            return [row("codex", "friend@example.test", 13)]

        with patch.dict(GLOBALS, capture=capture):
            data = DATA["snapshot"]("fixture")
        card, = data["cards"]
        self.assertEqual(card["id"], "codex-main")
        self.assertEqual(card["updatedAt"], "2026-01-10T18:00:00+00:00")
        self.assertEqual([window["remainingPercent"] for window in card["windows"]], [87, 0])
        self.assertNotIn("friend@example.test", json.dumps(data))

    def test_private_identity_and_multiple_accounts(self):
        a = row("claude", "first@example.test", 13)
        b = row("claude", "second@example.test", 76)
        cards = DATA["provider_cards"]("claude", [a, b], private=True)
        self.assertEqual([c["id"] for c in cards], ["claude-main", "claude-2"])
        self.assertNotEqual(cards[0]["accountKey"], cards[1]["accountKey"])
        self.assertEqual(cards[1]["accountEmail"], "second@example.test")
        self.assertEqual(cards[1]["windows"][0]["remainingPercent"], 24)

    def test_duplicate_rows_keep_successful_account_data(self):
        healthy = row("codex", "first@example.test", 9)
        failed = {"provider": "codex", "account": "first@example.test", "error": {"message": "fixture"}}
        self.assertEqual(DATA["merge_rows"]([[failed], [healthy]]), [healthy])

    def test_anon_normal_quota_is_visible(self):
        anonymous = row("codex", None, 20)
        self.assertEqual(DATA["merge_rows"]([[anonymous]]), [anonymous])
        self.assertIsNone(DATA["provider_cards"]("codex", [anonymous], private=True)[0]["accountKey"])

    def test_multiple_anonymous_accounts_from_one_response(self):
        first = row("codex", None, 19)
        second = row("codex", None, 71)
        current = row("codex", None, 67)
        self.assertEqual(DATA["merge_rows"]([[first, second], [current]]), [first, second])

    def test_claude_authorization_and_unknown_quota(self):
        failed = {"provider": "claude", "error": {"message": "Click Refresh to re-grant CodexBar access."}}
        card, = DATA["provider_cards"]("claude", [failed])
        self.assertEqual(card["issue"], "authorization")
        self.assertEqual(card["windows"], [])

    def test_antigravity_only_shows_measured_model_families(self):
        account = {"provider": "antigravity", "usage": {
            "updatedAt": STAMP, "extraRateWindows": [
                {"id": "antigravity-quota-summary-gemini-weekly", "window": {"usedPercent": 12}},
                {"id": "antigravity-quota-summary-3p-weekly", "usageKnown": False, "window": {"usedPercent": 5}},
            ],
        }}
        gemini, = DATA["provider_cards"]("antigravity", [account])
        self.assertEqual(gemini["windows"][0]["remainingPercent"], 88)
        paid = deepcopy(account)
        paid["usage"]["extraRateWindows"][1]["usageKnown"] = True
        paid["usage"]["extraRateWindows"].append(
            {"id": "antigravity-quota-summary-gemini-5h", "window": {"usedPercent": 13}}
        )
        gemini, partner = DATA["provider_cards"]("antigravity", [paid])
        self.assertEqual([w["kind"] for w in gemini["windows"]], ["session", "weekly"])
        self.assertEqual(partner["windows"][0]["remainingPercent"], 95)

    def test_antigravity_reads_each_registered_profile_in_isolation(self):
        with TemporaryDirectory() as tmp:
            home = Path(tmp)
            emails = ("first@example.test", "second@example.test", "third@example.test")
            for index, email in enumerate(emails, 1):
                profile = home / ".agy-profiles" / f"agy-{index}"
                profile.mkdir(parents=True)
                (profile / ".email").write_text(email)
            visited = set()

            def capture(cli, *flags, environment):
                self.assertEqual(flags[-2:], ("--source", "cli"))
                self.assertEqual(environment["AGY_CLI_FORCE_FILE_TOKEN_STORAGE"], "true")
                self.assertNotIn("GEMINI_API_KEY", environment)
                profile = Path(environment["HOME"])
                self.assertEqual(profile.parent, home / ".agy-profiles")
                visited.add(profile.name)
                index = int(profile.name[-1])
                sample = row("antigravity", emails[0] if index == 3 else None, 20)
                sample["source"] = "cli" if index != 2 else "offline"
                sample["usage"]["extraRateWindows"] = [
                    {"id": "antigravity-quota-summary-gemini-weekly", "window": {"usedPercent": 20}},
                ]
                return [sample]

            with patch.dict(GLOBALS, capture=capture), patch("shutil.which", return_value="/bin/agy"), \
                    patch.dict("os.environ", GEMINI_API_KEY="fixture"):
                rows = DATA["read_antigravity"]("fixture", home)
            self.assertEqual(visited, {"agy-1", "agy-2", "agy-3"})
            self.assertEqual([DATA["identity"](row)[0] for row in rows], list(emails))
            cards = DATA["provider_cards"]("antigravity", rows)
            self.assertEqual(cards[0]["windows"][0]["remainingPercent"], 80)
            self.assertTrue(all(c["issue"] == "antigravity-quota-unavailable" for c in cards[1:]))
            self.assertNotIn("@", json.dumps(cards))

    def test_antigravity_star_requires_a_verified_desktop_session(self):
        email = "desktop@example.test"
        native = row("antigravity", email, 20)
        native["source"] = "app"
        native["usage"]["extraRateWindows"] = [
            {"id": "antigravity-quota-summary-gemini-weekly", "window": {"usedPercent": 20}}
        ]
        unverified = deepcopy(native)
        unverified.update(account=email, source="oauth")
        unverified["usage"].pop("accountEmail")
        unverified["usage"]["extraRateWindows"][0]["window"]["usedPercent"] = 90
        configured = deepcopy(native)
        configured["source"] = "oauth"
        configured["usage"]["extraRateWindows"][0]["window"]["usedPercent"] = 37

        with patch.dict(GLOBALS, capture=lambda _, *args: [unverified] if "--all-accounts" in args else [native]):
            rows = DATA["fetch"]("fixture", "antigravity")
            desktop_key = DATA["desktop_antigravity_key"]("fixture")
        cards = DATA["provider_cards"]("antigravity", rows, private=True)
        selected, = [card for card in cards if card["accountKey"] == desktop_key]
        self.assertNotEqual(cards[0]["accountKey"], desktop_key)
        self.assertEqual(selected["windows"][0]["remainingPercent"], 80)

        with patch.dict(GLOBALS, capture=lambda _, *args: [configured] if "--all-accounts" in args else []):
            rows = DATA["fetch"]("fixture", "antigravity")
            self.assertIsNone(DATA["desktop_antigravity_key"]("fixture"))
        card, = DATA["provider_cards"]("antigravity", rows, private=True)
        self.assertEqual(card["windows"][0]["remainingPercent"], 63)

    def test_remote_quota_unavailable_uses_verified_native_model_quota_when_present(self):
        remote = row("antigravity", "desktop@example.test", 20)
        remote["source"] = "oauth"
        remote["usage"]["extraRateWindows"] = []
        unavailable, = DATA["provider_cards"]("antigravity", [remote])
        self.assertEqual(unavailable["issue"], "antigravity-quota-unavailable")
        local = deepcopy(remote)
        local["source"] = "app"
        local["usage"]["extraRateWindows"] = [
            {"id": "antigravity-compact-fallback-gemini", "title": "Gemini example", "window": {"usedPercent": 25}}
        ]
        selected, = DATA["merge_rows"]([[remote], [local]])
        measured, = DATA["provider_cards"]("antigravity", [selected])
        self.assertEqual(measured["windows"], [{"kind": "model", "modelTitle": "Gemini example",
                                                "remainingPercent": 75, "resetsAt": None}])

    def test_registered_workspaces_use_independent_cli_homes_and_redact_diagnostics(self):
        workspaces = GLOBALS["codex_workspaces"]
        email = "owner@example.test"
        with TemporaryDirectory() as directory:
            root = Path(directory)
            profiles = {}
            for kind, plan in (("personal", "plus"), ("business", "team")):
                workspace_id = str(uuid4())
                home = root / kind
                home.mkdir()
                claims = {"https://api.openai.com/auth": {"chatgpt_account_id": workspace_id,
                          "chatgpt_user_id": "test-owner", "chatgpt_plan_type": plan},
                          "https://api.openai.com/profile": {"email": email}}
                token = "test." + urlsafe_b64encode(json.dumps(claims).encode()).decode() + ".test"
                (home / "auth.json").write_text(json.dumps({"auth_mode": "chatgpt",
                    "tokens": {"account_id": workspace_id, "access_token": token}}))
                profiles[f"codex-{kind}-main"] = dict(home=str(home), workspaceID=workspace_id, userID="test-owner",
                    emailSha256=workspaces.email_hash(email), kind=kind, label=f"Local {kind}")

            cli = root / "stub-codex"
            cli.write_text(textwrap.dedent(f"""\
                #!/usr/bin/python3 -I
                import json, os, sys
                from pathlib import Path
                home = Path(os.environ["CODEX_HOME"])
                auth = json.loads((home / "auth.json").read_text())
                assert 'forced_chatgpt_workspace_id=' + json.dumps(auth["tokens"]["account_id"]) in sys.argv
                assert sys.argv[-1] == "app-server"
                for line in sys.stdin:
                    message = json.loads(line)
                    if "id" not in message:
                        assert message["method"] == "initialized"
                        continue
                    method = message["method"]
                    if method == "initialize":
                        result = {{}}
                    elif method == "account/read":
                        result = {{"account": {{"type": "chatgpt", "email": {email!r}}}}}
                    else:
                        assert method == "account/rateLimits/read"
                        used = 75 if home.name == "personal" else 20
                        result = {{"rateLimits": {{"secondary": {{"usedPercent": used, "windowDurationMins": 10080}}}}}}
                    print(json.dumps({{"id": message["id"], "result": result}}), flush=True)
                """))
            cli.chmod(0o700)
            with patch.object(workspaces, "profiles", return_value=profiles), \
                    patch.object(workspaces, "cli_path", return_value=str(cli)), \
                    patch.dict(GLOBALS, capture=lambda *_: []):
                private = DATA["snapshot"]("fixture", private=True)["cards"]
                diagnostics = DATA["snapshot"]("fixture")

        self.assertEqual([card["windows"][0]["remainingPercent"] for card in private], [25, 80])
        self.assertNotEqual(private[0]["accountKey"], private[1]["accountKey"])
        serialized = json.dumps(diagnostics)
        for private_text in (email, "Local business", profiles["codex-business-main"]["workspaceID"]):
            self.assertNotIn(private_text, serialized)

    def test_missing_dependency_and_no_enabled_provider(self):
        self.assertEqual(DATA["snapshot"](None)["issue"], "no-codexbar")
        with patch.dict(GLOBALS, capture=lambda *args: []):
            self.assertEqual(DATA["snapshot"]("fixture")["issue"], "no-providers")

    def test_cli_and_oauth_fallbacks_are_read_only(self):
        for provider, source in (("codex", "cli"), ("claude", "oauth")):
            with self.subTest(provider=provider):
                def capture(cli, operation, *args):
                    self.assertEqual(operation, "usage")
                    self.assertIn("--no-credits", args)
                    return [row(provider, None, 40)] if args[-2:] == ("--source", source) else []

                with patch.dict(GLOBALS, capture=capture):
                    self.assertEqual(len(DATA["fetch"]("fixture", provider)), 1)


if __name__ == "__main__":
    unittest.main()
