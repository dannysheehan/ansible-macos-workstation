"""Offline routing, source isolation and lifecycle checks. No hypervisor is invoked."""
import contextlib
import io
import json
import os
import tarfile
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import runner


class RunnerTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.checkout = Path(self.temp.name) / "checkout"
        runner.snapshot(self.checkout)
        self.stage = ["create"]

    def test_cleanup_error(self):
        def fail():
            raise RuntimeError("delete failed")

        with self.assertRaises(RuntimeError):
            runner.cleanup(self.stage, fail)
        self.assertEqual(self.stage, ["cleanup"])

    def test_inventory_isolation(self):
        self.assertTrue((self.checkout / "playbook.yaml").is_file())
        self.assertTrue((self.checkout / "roles/base/tasks/main.yml").is_file())
        for path in (".git", "Makefile.local", "inventory/private", "inventory/host_vars", ".venv"):
            self.assertFalse((self.checkout / path).exists())
        self.assertEqual(list((self.checkout / "inventory").iterdir()), [])

    @patch.dict(os.environ, {"TARGET": "private", "ARGS": "--limit localhost",
                             "INVENTORY": "private", "PROVIDER": "", "BOX": "", "PROFILE": ""})
    @patch("runner.platform.system", return_value="Darwin")
    @patch("runner.platform.machine", return_value="arm64")
    @patch("runner.run")
    def test_plan_never_launches(self, command, *_):
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(runner.main("e2e-plan"), 0)
            self.assertEqual(runner.main("integration-plan"), 0)
        command.assert_not_called()
        for key in ("PROVIDER", "BOX", "PROFILE"):
            with patch.dict(os.environ, {key: "../unknown"}), self.assertRaises(ValueError):
                runner.main("e2e")

    def test_profile_in_archive(self):
        actual_run = runner.run

        def archive_only(*args, **kwargs):
            if args[0] != "tar":
                raise RuntimeError("stop before Tart")
            return actual_run(*args, **kwargs)

        with patch("runner.run", side_effect=archive_only), self.assertRaisesRegex(RuntimeError, "stop before Tart"):
            runner.execute("tart", "template", "developer", self.checkout, "e2e", self.stage)
        with tarfile.open(self.checkout.parent / "guest.tar") as archive:
            profile = json.load(archive.extractfile("./tests/profile.json"))
            self.assertIn("go", profile["workstation_tools_groups"])

    def test_only_local_templates(self):
        for box in ("-flag", "ghcr.io/example/image", "../vm"):
            with self.assertRaises(ValueError):
                runner.select("e2e", "Darwin", "arm64", "", box, "")
        with self.assertRaises(ValueError):
            runner.select("e2e", "Linux", "x86_64", "", "", "")

    @patch("runner.run")
    def test_clone_failure(self, command):
        command.side_effect = [None, None, RuntimeError()]
        with self.assertRaises(RuntimeError):
            runner.execute("tart", "template", "minimal", self.checkout, "e2e", self.stage)
        self.assertEqual(command.call_args.args[:3], ("tart", "clone", "template"))

    @patch("runner.subprocess.Popen")
    def test_restart_and_cleanup(self, popen):
        popen.return_value.poll.return_value = None
        (self.checkout.parent / "guest.tar").touch()
        with patch("runner.run") as command:
            runner.execute("tart", "template", "developer", self.checkout, "e2e", self.stage)
        name = command.call_args_list[2].args[-1]
        self.assertNotEqual(name, "template")
        # macOS clears /private/tmp on boot. Both phases must use the same persistent checkout.
        scripts = [c.args[-2] for c in command.call_args_list if c.args[-1] in ("e2e", "smoke")]
        self.assertEqual(scripts, [f"/Users/Shared/{name}/tests/guest.sh"] * 2)
        self.assertEqual(popen.call_count, 2)
        shutdown = [c.args for c in command.call_args_list if "/sbin/shutdown" in c.args]
        self.assertEqual(shutdown, [("tart", "exec", name, "/usr/bin/sudo", "-n", "/sbin/shutdown", "-h", "now")])
        self.assertEqual(command.call_args.args, ("tart", "delete", name))
        self.assertEqual([c.args[-1] for c in command.call_args_list if c.args[-1] in ("e2e", "smoke")],
                         ["e2e", "smoke"])

    @patch("runner.subprocess.Popen")
    @patch("runner.run")
    def test_failed_upload_stops_clone(self, command, popen):
        popen.return_value.poll.return_value = None
        (self.checkout.parent / "guest.tar").touch()
        command.side_effect = [None] * 5 + [RuntimeError(), None, None]
        with self.assertRaises(RuntimeError):
            runner.execute("tart", "template", "minimal", self.checkout, "integration", self.stage)
        name = command.call_args_list[2].args[-1]
        self.assertEqual(command.call_args_list[-2].args, ("tart", "stop", name))
        self.assertEqual(command.call_args.args, ("tart", "delete", name))


if __name__ == "__main__":
    unittest.main()
