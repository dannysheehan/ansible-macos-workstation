"""Exercise Ansible's real -K prompt against an isolated Homebrew stand-in."""

import os
from pathlib import Path
import secrets
import subprocess
import sys
import tempfile

with tempfile.TemporaryDirectory() as directory:
    home = Path(directory)
    brew = home / "bin" / "brew"
    brew.parent.mkdir()
    brew.write_text("""#!/bin/sh
set -eu
case "$1" in
    --version) echo "Homebrew 5.0.0" ;;
    list) test -f "$HOME/$3.installed" ;;
    install)
        test "$2" = --cask
        test -x "$SUDO_ASKPASS"
        test "$(/bin/sh "$SUDO_ASKPASS")" = "$(cat "$HOME/expected")"
        touch "$HOME/$3.installed" ;;
    *) exit 1 ;;
esac
""")
    brew.chmod(0o700)
    play = home / "test.yml"
    play.write_text("""---
- hosts: localhost
  gather_facts: false
  become: false
  vars:
    homebrew_prefix: "{{ lookup('env', 'HOME') }}"
    homebrew_package_state: present
    vagrant_workstation_plugins: []
    vagrant_workstation_gems: []
  roles:
    - vagrant
  tasks:
    - name: Install another cask in the same run
      workstation_cask:
        name: example
        path: "{{ homebrew_prefix }}/bin"
      no_log: true
      diff: false
""")
    token = secrets.token_hex(24)
    (home / "expected").write_text(token)
    env = dict(os.environ, HOME=directory, ANSIBLE_LOCAL_TEMP=str(home / "tmp"))
    command = [str(Path(sys.executable).with_name("ansible-playbook")), "-i", "localhost,", "-c", "local", str(play)]

    def run(*options):
        # No controlling terminal. Only one synthetic response is available.
        result = subprocess.run(
            [*command, *options], input=token + "\n" if "-K" in options else "",
            env=env, start_new_session=True, capture_output=True, text=True, timeout=45,
        )
        output = result.stdout + result.stderr
        assert token not in output
        assert result.returncode == 0, output
        assert output.count("BECOME password:") == int("-K" in options)
        return output

    run("--check")
    assert not list(home.glob("*.installed"))
    run("-K")
    assert len(list(home.glob("*.installed"))) == 2
    assert "changed=0" in run()
    for marker in home.glob("*.installed"):
        marker.unlink()
    run("-e", "ansible_become_password={{lookup('file',lookup('env','HOME')+'/expected')}}")
    assert len(list(home.glob("*.installed"))) == 2
