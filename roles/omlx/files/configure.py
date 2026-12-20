#!/usr/bin/env python3
"""Manage only the reviewed fields of the native app, entirely on the Mac."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import urllib.request
import urllib.error

ROOT = Path.home() / ".omlx"
SETTINGS = ROOT / "settings.json"
CLI = ROOT / "bin/omlx"
URL = "http://127.0.0.1:8000"
POLICY = {
    "server": {"host": "127.0.0.1", "cors_origins": [URL, "http://localhost:8000"]},
    "model": {"single_model_mode": True},
    "memory": {"prefill_memory_guard": True, "memory_guard_tier": "balanced"},
    "scheduler": {"max_concurrent_requests": 1},
    "cache": {"enabled": True, "ssd_cache_max_size": "32GB"},
    "sampling": {"max_context_window": 32768, "max_tokens": 8192},
    "idle_timeout": {"idle_timeout_seconds": 1800},
    "auth": {"skip_api_key_verification": False, "allow_unauthenticated_inference": False},
}


def read():
    cfg = json.loads(SETTINGS.read_text())
    if (cfg["server"]["port"] != 8000 or cfg["tls"]["enabled"]
            or not cfg["auth"]["api_key"] or SETTINGS.is_symlink()):
        raise SystemExit("Requires native HTTP on port 8000 and a configured admin key.")
    return cfg


def changes(cfg):
    return sorted(f"{section}.{key}" for section, fields in POLICY.items()
                  for key, value in fields.items() if cfg[section][key] != value)


def request(path, key=None):
    req = urllib.request.Request(URL + path)
    if key:
        req.add_header("Authorization", "Bearer " + key)
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    try:
        with opener.open(req, timeout=10) as response:
            return response.status, json.load(response)
    except urllib.error.HTTPError as error:
        return error.code, None


def verify(cfg):
    for path in ("/v1/models", "/admin/api/stats"):
        if request(path)[0] not in (401, 403):
            raise SystemExit("Anonymous access check failed.")
    if request("/v1/models", cfg["auth"]["api_key"])[0] != 200:
        raise SystemExit("Authenticated access failed.")
    listeners = subprocess.check_output(
        ["/usr/sbin/lsof", "-nP", "-iTCP:8000", "-sTCP:LISTEN", "-Fn"], text=True)
    if {line for line in listeners.splitlines() if line.startswith("n")} != {"n127.0.0.1:8000"}:
        raise SystemExit("Expected a loopback-only listener.")


def control(action):
    subprocess.run([str(CLI), action, "--timeout", "60"], check=True,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def write(cfg):
    with tempfile.NamedTemporaryFile(mode="w", dir=ROOT, delete=False) as temp:
        json.dump(cfg, temp, indent=2)
        temp.write("\n")
    os.replace(temp.name, SETTINGS)


def apply(cfg):
    status, data = request("/admin/api/models", cfg["auth"]["api_key"])
    if status != 200 or any(model["loaded"] for model in data["models"]):
        raise SystemExit("Start the app and unload active models before reconfiguration.")
    backups = ROOT / "backups"
    backups.mkdir(mode=0o700, exist_ok=True)
    backup = Path(tempfile.mkdtemp(prefix="workstation-", dir=backups))
    for name in ("settings.json", "model_settings.json"):
        if (ROOT / name).is_file():
            shutil.copyfile(ROOT / name, backup / name)
            (backup / name).chmod(0o600)
    # The partial-update API cannot change CORS. Stop the GUI-managed service
    # before merging into fresh settings so it cannot overwrite the new values.
    control("stop")
    try:
        cfg = read()
        for section, fields in POLICY.items():
            cfg[section].update(fields)
        write(cfg)
    finally:
        control("start")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=["check", "apply", "verify"])
    parser.add_argument("tier", choices=["safe", "balanced", "aggressive"])
    args = parser.parse_args()
    action = args.action
    POLICY["memory"]["memory_guard_tier"] = args.tier
    cfg = read()
    pending = changes(cfg)
    if pending:
        print("Pending", ", ".join(pending))
        if action == "check":
            return
        if action == "apply":
            apply(cfg)
            cfg = read()
        if changes(cfg):
            raise SystemExit("Settings differ from the workstation policy.")
    verify(cfg)
    print("Verified local listener and authentication")


if __name__ == "__main__":
    main()
