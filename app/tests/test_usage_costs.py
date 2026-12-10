import json
import sys
import tempfile
import unittest
from datetime import date, datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "bin/lib"))
import usage_costs


class UsageCostTests(unittest.TestCase):
    def test_reads_codex_session_project_and_usage(self):
        with tempfile.TemporaryDirectory() as directory:
            log = Path(directory) / "rollout.jsonl"
            records = [
                {"type": "session_meta", "payload": {"id": "session", "cwd": "/example/sample"}},
                {"type": "turn_context", "payload": {"model": "fixture-model"}},
                {"type": "event_msg", "timestamp": datetime.now(timezone.utc).isoformat(),
                 "payload": {"type": "token_count", "info": {"total_token_usage": {"input_tokens": 123}}}},
            ]
            log.write_text("\n".join(map(json.dumps, records)) + "\n")
            (entry,) = usage_costs.scan_codex_file(log)
            self.assertEqual((entry[2], entry[4], entry[7]), ("fixture-model", "sample", 123))

    def test_project_totals_and_unpriced_usage(self):
        prices = usage_costs.load_prices()
        model = next(name for name, price in prices.items()
                     if isinstance(price.get("input"), (float, int)) and price["input"] > 0)
        row = dict(date=date.today().isoformat(), account="codex-main", project="Example",
                   input_tokens=1_000_000, model=model, source="exact", calls=1)
        costs, projects = usage_costs.pulse_costs(
            {"codex-main": {"kind": "codex"}},
            [row, dict(row, model="unknown-fixture-model")],
        )
        self.assertEqual(costs[0]["todayUSD"], round(prices[model]["input"], 6))
        self.assertTrue(costs[0]["todayPartial"])
        self.assertEqual(projects[0]["project"], "Example")
        self.assertEqual(projects[0]["tokens"], 2_000_000)
        self.assertTrue(projects[0]["priceMissing"])
