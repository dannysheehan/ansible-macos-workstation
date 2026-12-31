"""Disposable workstation tests. Never pass workstation inventory or Make overrides to a guest."""
from contextlib import contextmanager
import json
import os
import re
import time
import platform
import shutil
import signal
import subprocess
import sys
import tempfile
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def run(*args, **kwargs):
    return subprocess.run(args, check=True, **kwargs)


def snapshot(dest):
    # Include tracked edits but never a local inventory, Makefile.local or .git.
    paths = run("git", "ls-files", "-z", "--", "Makefile", "ansible.cfg",
                "doctor.yml", "playbook.yaml", "verify.yaml", "workstation-plan.yml", "requirements.yaml",
                "requirements.txt", "requirements.lock", "roles", "tasks", "scripts", "group_vars", "action_plugins",
                "Brewfile*", stdout=subprocess.PIPE, cwd=ROOT).stdout
    for entry in paths.decode().split("\0"):
        if not entry:
            continue
        path = Path(entry)
        source = ROOT / path
        if source.is_file():
            if source.resolve() != source:
                raise ValueError(f"Unexpected symlink in checkout: {path}")
            (dest / path).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source, dest / path)
            shutil.copymode(source, dest / path)
    (dest / "inventory").mkdir()
    (dest / "tests").mkdir()


DESKTOP = {
    "workstation_install_gui_apps": True,
    "onepassword_enabled": False,
    "macos_defaults": [{"domain": "NSGlobalDomain", "key": "AppleShowAllExtensions", "type": "bool", "value": True}],
}
PROFILES = {
    "minimal": {},
    "developer": {"workstation_tools_groups": ["dev_checks", "go", "git"]},
    "devops": {"workstation_tools_groups": ["iac"]},
    "security": {"workstation_tools_groups": ["security"]},
    "kubernetes": {"kubernetes_tools_enabled": True, "kubernetes_tools_selected": ["kubectl", "helm", "helm-diff"]},
    "vagrant": {"vagrant_workstation_enabled": True},
    "desktop": DESKTOP,
    "full": {
        **DESKTOP,
        "workstation_tools_groups": ["dev_checks", "go", "git", "iac", "security"],
        "vagrant_workstation_enabled": True,
        "kubernetes_tools_enabled": True,
        "kubernetes_tools_selected": ["kubectl", "helm", "helm-diff"],
    },
}

STEPS = {"integration": "arm64 clone check apply repeat smoke",
         "e2e": "arm64 clone check apply repeat smoke shutdown boot smoke"}


def select(testing, system, arch, provider, box, profile):
    if (system, arch) != ("Darwin", "arm64") or provider not in (None, "", "tart"):
        raise ValueError("Local macOS guest tests require Tart on Apple Silicon")
    profile = profile or "minimal"
    if profile not in PROFILES:
        raise ValueError("Choose PROFILE from " + ", ".join(PROFILES))
    box = box or "workstation-base"
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]*", box):
        raise ValueError("BOX must name a prepared local Tart image")
    return "tart", (box,), profile


@contextmanager
def boot(name):
    vm = subprocess.Popen(["tart", "run", "--no-graphics", "--no-clipboard", "--no-audio", name],
                          stdin=subprocess.DEVNULL)
    try:
        deadline = time.monotonic() + 180
        while time.monotonic() < deadline:
            if vm.poll() is not None:
                raise RuntimeError("Tart exited during startup")
            try:
                run("tart", "exec", name, "/usr/bin/true", timeout=6, stderr=subprocess.DEVNULL)
                break
            except (subprocess.CalledProcessError, subprocess.TimeoutExpired):
                time.sleep(2)
        else:
            raise RuntimeError("Guest agent unavailable after 180 seconds")
        yield vm
    finally:
        if vm.poll() is None:
            run("tart", "stop", name, timeout=60)
        vm.wait(timeout=30)


def execute(provider, box, profile, checkout, testing, stage):
    name = "workstation-" + uuid.uuid4().hex[:12]
    print(f"Temporary Tart clone: {name}", flush=True)
    (checkout / "inventory/local").write_text("localhost ansible_connection=local\n")
    shutil.copyfile(ROOT / "tests/guest.sh", checkout / "tests/guest.sh")
    (checkout / "tests/profile.json").write_text(json.dumps(PROFILES[profile]))
    archive = checkout.parent / "guest.tar"
    run("tar", "-cf", str(archive), "-C", str(checkout), ".", env={**os.environ, "COPYFILE_DISABLE": "1"})
    stage[0] = "clone"
    run("tart", "get", box, stdout=subprocess.DEVNULL)
    run("tart", "clone", box, name)
    try:
        stage[0] = "boot"
        with boot(name) as vm:
            stage[0] = "upload"
            guest = f"/Users/Shared/{name}"
            run("tart", "exec", name, "/bin/mkdir", "-m", "700", guest)
            with archive.open("rb") as stream:
                run("tart", "exec", "-i", name, "/usr/bin/tar", "-xf", "-", "-C", guest, stdin=stream)
            stage[0] = "deployment"
            cmd = ["tart", "exec", name, "/bin/bash", guest + "/tests/guest.sh"]
            run(*cmd, testing)
            if testing == "e2e":
                # Let macOS flush the installation and unmount volumes before the next boot.
                stage[0] = "shutdown"
                run("tart", "exec", name, "/usr/bin/sudo", "-n", "/sbin/shutdown", "-h", "now",
                    timeout=30)
                vm.wait(timeout=120)
        if testing == "e2e":
            stage[0] = "restart"
            with boot(name):
                stage[0] = "smoke"
                run(*cmd, "smoke")
    finally:
        cleanup(stage, run, "tart", "delete", name)


def cleanup(stage, command, *args):
    # Keep the original stage on successful cleanup, even when a test failed.
    previous = stage[0]
    stage[0] = "cleanup"
    command(*args)
    stage[0] = previous


def main(action):
    testing = action.removesuffix("-plan")
    if testing not in ("integration", "e2e"):
        raise ValueError("Expected integration or e2e")
    provider, boxes, profile = select(testing, platform.system(), platform.machine(),
                                      os.getenv("PROVIDER"), os.getenv("BOX"), os.getenv("PROFILE"))
    print("Test overrides:", json.dumps(PROFILES[profile], sort_keys=True))
    for box in boxes:
        print(f"{testing} {provider} {box} profile={profile} | {STEPS[testing]} | delete", flush=True)
    if action.endswith("-plan"):
        return 0
    tool = {"libvirt": "vagrant", "virtualbox": "vagrant", "orbstack": "orbctl"}.get(provider, provider)
    if not shutil.which(tool):
        raise ValueError(f"Missing {tool}. See docs/testing.md for prerequisites.")
    failures = []
    for box in boxes:
        stage = ["setup"]
        try:
            with tempfile.TemporaryDirectory(prefix="workstation-") as folder:
                checkout = Path(folder) / "checkout"
                snapshot(checkout)
                execute(provider, box, profile, checkout, testing, stage)
        except (OSError, ValueError, subprocess.SubprocessError, RuntimeError) as error:
            print(f"{box} ({stage[0]}): {error}", file=sys.stderr)
            failures.append(f"{box} ({stage[0]})")
        else:
            print(f"PASSED: {box}", flush=True)
    print(f"{len(boxes)-len(failures)} passed, {len(failures)} failed")
    for failure in failures:
        print(f"FAILED: {failure}", file=sys.stderr)
    return int(bool(failures))


if __name__ == "__main__":
    def interrupt(signum, frame):
        raise KeyboardInterrupt

    signal.signal(signal.SIGTERM, interrupt)
    try:
        sys.exit(main(sys.argv[1]))
    except (ValueError, OSError) as exc:
        sys.exit(str(exc))
