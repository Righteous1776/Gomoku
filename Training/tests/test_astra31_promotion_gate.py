import hashlib
import json
from pathlib import Path
import tempfile
import unittest

from Scripts.check_astra31_promotion import evaluate


class Astra31PromotionGateTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        model_dir = self.root / "ECLIPSE-3.1-Astra"
        model_dir.mkdir(parents=True)
        (model_dir / "astra-3.1-600trees-25f.txt").write_bytes(b"test weights")
        (model_dir / "astra-3.1-600trees-25f.inc").write_bytes(b"test compiled trees")

        self.manifest = {
            "weights": {
                "sha256": hashlib.sha256(b"test weights").hexdigest()
            },
            "compiled": {
                "sha256": hashlib.sha256(b"test compiled trees").hexdigest()
            },
            "metrics": {
                "holdout_auc": 0.80,
                "arena_vs_handcrafted": {
                    "games": 200,
                    "score": 0.65
                }
            },
            "production_binding": {"verified": True},
            "production_promotion": {"authorized": True}
        }
        (model_dir / "MANIFEST.json").write_text(
            json.dumps(self.manifest), encoding="utf-8"
        )
        (self.root / "project.yml").write_text(
            'sources:\n  - path: ECLIPSE-3.1-Astra\n', encoding="utf-8"
        )
        engine_dir = self.root / "Engine" / "src"
        engine_dir.mkdir(parents=True)
        (engine_dir / "search.cpp").write_text(
            '#include "value_eval.hpp"\nint score = value_eval(board, side);',
            encoding="utf-8"
        )
        (engine_dir / "eclipse_c_api.cpp").write_text(
            "int eg_select_eclipse31_model() { return 1; }",
            encoding="utf-8"
        )

    def tearDown(self):
        self.temp.cleanup()

    def test_claims_and_source_tokens_cannot_authorize_promotion(self):
        result = evaluate(self.root, owner_approved=True)
        self.assertFalse(result["promotion_ready"])
        self.assertEqual(result["blockers"], ["independent_promotion_evidence"])

    def test_current_quality_metrics_block_candidate(self):
        self.manifest["metrics"]["holdout_auc"] = 0.6687
        self.manifest["metrics"]["arena_vs_handcrafted"] = {
            "games": 40, "score": 0.4
        }
        self._save_manifest()
        result = evaluate(self.root, owner_approved=True)
        self.assertFalse(result["promotion_ready"])
        self.assertIn("holdout_auc", result["blockers"])
        self.assertIn("arena_score", result["blockers"])
        self.assertIn("arena_games", result["blockers"])

    def test_missing_runtime_wiring_blocks_candidate(self):
        (self.root / "Engine" / "src" / "search.cpp").write_text(
            "int score = handwritten_static_eval();", encoding="utf-8"
        )
        result = evaluate(self.root, owner_approved=True)
        self.assertFalse(result["promotion_ready"])
        self.assertIn("runtime_binding", result["blockers"])

    def test_owner_approval_is_required(self):
        result = evaluate(self.root, owner_approved=False)
        self.assertFalse(result["promotion_ready"])
        self.assertIn("owner_authorization", result["blockers"])

    def test_weight_digest_mismatch_blocks_candidate(self):
        (self.root / "ECLIPSE-3.1-Astra" /
         "astra-3.1-600trees-25f.txt").write_bytes(b"tampered")
        result = evaluate(self.root, owner_approved=True)
        self.assertFalse(result["promotion_ready"])
        self.assertIn("weights_sha256", result["blockers"])

    def _save_manifest(self):
        (self.root / "ECLIPSE-3.1-Astra" / "MANIFEST.json").write_text(
            json.dumps(self.manifest), encoding="utf-8"
        )


if __name__ == "__main__":
    unittest.main()
