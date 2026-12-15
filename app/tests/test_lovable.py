import importlib.machinery
import importlib.util
import json
import sys
import tempfile
import unittest
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "bin/lib"))

import lovable_credits as lc  # noqa: E402
import lovable_mcp  # noqa: E402


def load_collector():
    loader = importlib.machinery.SourceFileLoader("sigmarium_data_lovable", str(ROOT / "bin/sigmarium-data"))
    spec = importlib.util.spec_from_loader(loader.name, loader)
    module = importlib.util.module_from_spec(spec)
    loader.exec_module(module)
    return module


class FakeSession:
    def __init__(self, usage):
        self.usage = usage
        self.calls = []

    def call(self, tool, arguments=None):
        self.calls.append((tool, arguments))
        if tool == "get_me":
            return {"email": "me@example.com"}
        if tool == "list_workspaces":
            return {"workspaces": [{"id": "w1", "name": "Mine", "plan": "pro"}]}
        if tool == "get_workspace_credit_usage":
            return {"data": [{"period_start": d, "build": b, "run": r} for d, (b, r) in self.usage.items()]}
        raise AssertionError("неожиданный инструмент " + tool)


NOW = datetime(2026, 12, 20, 12, 0, tzinfo=timezone.utc)


class LovableCreditsTests(unittest.TestCase):
    """Sigmarium показывает дневные кредиты Lovable и примерный баланс от точки отсчёта."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.home = Path(self.tmp.name)
        token = lovable_mcp.token_path(self.home)
        token.parent.mkdir(parents=True)
        token.write_text(json.dumps({"refresh_token": "r", "access_token": "a", "expires_at": 9e12}))

    def tearDown(self):
        self.tmp.cleanup()

    def test_only_usage_beyond_daily_credits_reduces_balance(self):
        days = {"2026-12-18": (3.0, 0.0), "2026-12-19": (8.0, 0.5), "2026-12-20": (2.0, 0.0)}
        config = {"balance": 120, "asOf": "2026-12-18", "spentAtSet": 0}
        self.assertAlmostEqual(lc.estimate(config, days, NOW.date()), 120 - 3.5)

    def test_usage_before_baseline_is_ignored(self):
        days = {"2026-12-17": (50.0, 0.0), "2026-12-20": (7.0, 0.0)}
        config = {"balance": 100, "asOf": "2026-12-20", "spentAtSet": 1.0}
        self.assertAlmostEqual(lc.estimate(config, days, NOW.date()), 99.0)

    def test_card_daily_ring_and_balance(self):
        card = lc.card({"email": "me@example.com", "workspace": "Mine", "plan": "pro"},
                       {"2026-12-20": (2.0, 0.0)}, {"balance": 120, "asOf": "2026-12-20"}, NOW)
        daily, balance = card["windows"]
        self.assertEqual((daily["kind"], daily["remainingPercent"]), ("daily", 60.0))
        self.assertEqual(daily["resetsAt"], "2026-12-21T00:00:00+00:00")
        self.assertEqual(daily["modelTitle"], "День · 3 из 5")
        self.assertEqual(balance["modelTitle"], "Баланс ≈ 120")
        self.assertEqual(card["status"], "ok")

    def test_without_baseline_only_daily_ring(self):
        card = lc.card({}, {}, None, NOW)
        self.assertEqual([w["kind"] for w in card["windows"]], ["daily"])
        self.assertEqual(card["status"], "partial")

    def test_snapshot_uses_read_tools_and_caches(self):
        session = FakeSession({"2026-12-20": (1.0, 0.0)})
        first = lc.snapshot(lambda: session, home=self.home, now=NOW)
        self.assertEqual(first["windows"][0]["remainingPercent"], 80.0)
        self.assertEqual({t for t, _ in session.calls}, {"get_me", "list_workspaces", "get_workspace_credit_usage"})
        again = lc.snapshot(lambda: self.fail("кэш не использован"), home=self.home, now=NOW)
        self.assertEqual(again, first)

    def test_snapshot_without_login_is_none(self):
        lovable_mcp.token_path(self.home).unlink()
        self.assertIsNone(lc.snapshot(lambda: self.fail("не подключён"), home=self.home, now=NOW))

    def test_snapshot_error_keeps_last_values(self):
        lc.snapshot(lambda: FakeSession({}), home=self.home, now=NOW)

        def broken():
            raise OSError("сеть")
        later = NOW.replace(hour=13)
        card = lc.snapshot(broken, home=self.home, now=later)
        self.assertEqual(card["status"], "error")
        self.assertEqual(card["windows"][0]["kind"], "daily")

    def test_sse_reply_is_parsed(self):
        raw = b'event: message\ndata: {"jsonrpc":"2.0","id":1,"result":{"ok":true}}\n\n'
        self.assertEqual(lovable_mcp._parse_rpc(raw)["result"], {"ok": True})


class CollectorTests(unittest.TestCase):
    def test_antigravity_profile_label(self):
        collector = load_collector()
        with tempfile.TemporaryDirectory() as tmp:
            profile = Path(tmp)
            self.assertIsNone(collector.profile_label(profile))
            (profile / ".label").write_text("Slava\n", encoding="utf-8")
            self.assertEqual(collector.profile_label(profile), "Slava")

    def test_private_fields_only_over_socket(self):
        collector = load_collector()
        card = {"id": "lovable", "provider": "lovable", "accountEmail": "me@example.com", "plan": "pro",
                "error": "x", "windows": []}
        public = collector.lovable_card(False, reader=lambda: card)
        self.assertNotIn("accountEmail", public)
        self.assertNotIn("error", public)
        self.assertEqual(public["label"], "Lovable")
        self.assertEqual(collector.lovable_card(True, reader=lambda: card)["accountEmail"], "me@example.com")

    def test_lovable_failure_never_breaks_collector(self):
        collector = load_collector()

        def boom():
            raise RuntimeError("x")
        self.assertIsNone(collector.lovable_card(True, reader=boom))
        self.assertIsNone(collector.lovable_card(True, reader=lambda: None))


if __name__ == "__main__":
    unittest.main()
