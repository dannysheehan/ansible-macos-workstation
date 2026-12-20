"""Exercise drift and secret preservation without a live server."""
import copy
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location(
    "configure", Path(__file__).resolve().parents[1] / "files/configure.py")
server = importlib.util.module_from_spec(spec)
spec.loader.exec_module(server)


class Settings(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        server.ROOT = Path(folder.name)
        server.SETTINGS = server.ROOT / "settings.json"
        self.cfg = copy.deepcopy(server.POLICY)
        self.cfg["server"].update(port=8000, host="0.0.0.0")
        self.cfg.update(tls={"enabled": False}, unrelated=["preserved"])
        self.cfg["auth"].update(api_key="fixture", sub_keys=[{"name": "fixture"}])
        server.write(self.cfg)

    def test_drift(self):
        self.assertEqual(server.changes(server.read()), ["server.host"])
        with patch.object(server, "request", return_value=(200, {"models": []})), \
                patch.object(server, "control") as control:
            server.apply(server.read())
            self.assertEqual([call.args[0] for call in control.call_args_list], ["stop", "start"])
        backup, = (server.ROOT / "backups").glob("*/settings.json")
        self.assertEqual(json.loads(backup.read_text()), self.cfg)
        self.assertEqual(backup.stat().st_mode & 0o777, 0o600)
        self.cfg["server"]["host"] = "127.0.0.1"
        self.assertEqual(server.read(), self.cfg)
        self.assertFalse(server.changes(server.read()))
        with patch.object(server, "verify"), patch.object(server, "apply") as apply, \
                patch("sys.argv", ["configure", "apply", "balanced"]):
            server.main()
            apply.assert_not_called()

    def test_busy(self):
        with patch.object(server, "request", return_value=(200, {"models": [{"loaded": True}]})), \
                patch.object(server, "control") as control, self.assertRaises(SystemExit):
            server.apply(server.read())
        control.assert_not_called()

    def test_tls(self):
        self.cfg["tls"]["enabled"] = True
        server.write(self.cfg)
        with self.assertRaises(SystemExit):
            server.read()


if __name__ == "__main__":
    unittest.main()
