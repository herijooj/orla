"""Pair a Just Works device with a temporary per-client BlueZ agent."""

import re
import subprocess
import sys

import pexpect


def main(bt, address):
    if not re.fullmatch(r"(?:[0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}", address):
        return 1

    # BlueZ only registers bluetoothctl's agent in interactive mode, even
    # when --agent is passed. A PTY lets us wait for registration before Pair.
    try:
        with pexpect.spawn(bt, ["--agent", "NoInputNoOutput"], encoding="utf-8") as client:
            client.expect_exact("Agent registered", timeout=5)
            client.sendline(f"pair {address}")
            result = client.expect_exact(
                ["Pairing successful", "Failed to pair", "not available"], timeout=25
            )
            if result != 0:
                return 1
            client.sendline("quit")
            client.expect(pexpect.EOF, timeout=5)
    except (pexpect.TIMEOUT, pexpect.EOF):
        return 1

    try:
        subprocess.run([bt, "trust", address], check=True, timeout=5)
        subprocess.run([bt, "--timeout", "15", "connect", address], check=True, timeout=17)
    except (subprocess.CalledProcessError, subprocess.TimeoutExpired):
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:]))
