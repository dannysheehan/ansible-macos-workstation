"""Install SHA-pinned Ansible collections and roles from upstream Git only."""

import re
import shutil
import subprocess
import sys
from pathlib import Path

REQUIREMENTS = Path("requirements.yaml")
SHA = re.compile(r"^[a-f0-9]{40}$")
GIT_SOURCE = re.compile(r"^https://github\.com/[\w.-]+/[\w.-]+\.git$")


def load_requirements():
    try:
        import yaml
    except ImportError:
        sys.exit("PyYAML is required to read requirements.yaml")
    data = yaml.safe_load(REQUIREMENTS.read_text()) or {}
    if not isinstance(data, dict):
        sys.exit("requirements.yaml must be a mapping of collections and roles")
    return data


def pinned_git_entry(kind, entry):
    if not isinstance(entry, dict):
        sys.exit(f"{kind} entries must be mappings with an upstream Git source")
    source = entry.get("name") if kind == "collection" else entry.get("src")
    version = str(entry.get("version", ""))
    if kind == "collection" and entry.get("type") != "git":
        sys.exit(f"collection {source!r} must set type: git")
    if kind == "role" and entry.get("scm", "git") != "git":
        sys.exit(f"role {source!r} must set scm: git")
    if not isinstance(source, str) or not GIT_SOURCE.fullmatch(source):
        sys.exit(f"{kind} {source!r} must come from an upstream GitHub repository")
    if not SHA.fullmatch(version):
        sys.exit(f"{kind} {source} must be pinned to a full 40-character commit SHA")


def main():
    if shutil.which("git") is None:
        sys.exit("git is required to install Ansible collections and roles from upstream Git")
    if not REQUIREMENTS.is_file():
        sys.exit("requirements.yaml is missing")
    if len(sys.argv) < 2:
        sys.exit("usage: install-collections.py ANSIBLE_GALAXY [collection-install-args...]")

    galaxy = sys.argv[1]
    extra = sys.argv[2:]
    data = load_requirements()
    collections = data.get("collections") or []
    roles = data.get("roles") or []
    if not collections and not roles:
        sys.exit("requirements.yaml does not list any collections or roles")
    for entry in collections:
        pinned_git_entry("collection", entry)
    for entry in roles:
        pinned_git_entry("role", entry)

    if collections:
        subprocess.run(
            [galaxy, "collection", "install", "--no-deps", "-r", str(REQUIREMENTS), *extra],
            check=True,
        )
    if roles:
        role_args = [galaxy, "role", "install", "--no-deps", "-r", str(REQUIREMENTS)]
        # Collection install uses -p for collections_path; roles need a roles path.
        skip_next = False
        filtered = []
        for arg in extra:
            if skip_next:
                skip_next = False
                continue
            if arg in ("-p", "--collections-path"):
                skip_next = True
                continue
            if arg.startswith("--collections-path="):
                continue
            filtered.append(arg)
        subprocess.run([*role_args, *filtered], check=True)


if __name__ == "__main__":
    main()
