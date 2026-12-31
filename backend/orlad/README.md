# orlad — phase 1 status stream

Standalone, unprivileged Linux helper for one reader. No installation, daemon registration, display connection, or device writes. Application code uses only Blood 0.0.28's standard library. This is an opt-in trial, not a replacement for the existing profile by default.

## Protocol

```text
orlad status [--provider /absolute/path]
orlad watch  [--provider /absolute/path]
```

`status` writes one full JSON line and exits. **`watch` starts hidden and silent**: no initial sample, provider invocation, directory watch or periodic wakeup. Use a pipe for stdin and send newline-terminated commands:

- `visible` — reveal and immediately force a full observation, even if already visible.
- `hidden` — stop timers and directory watches; no reply.
- `refresh` — force a full observation without changing visibility, including while hidden.

Send `visible` when first shown. Send `refresh` after an action or resume. While visible the next fallback sample is due eight seconds after the last explicit or scheduled refresh. Unchanged background samples are suppressed; every explicit observation gets a new sequence number. EOF exits, discarding any unfinished command. Unknown commands, invalid UTF-8 and lines longer than 64 bytes are ignored. Multiple commands per write and partial lines are supported.

```json
{"version":1,"sequence":1,"brightness":42,"flags":["rotation"],"unavailable":[]}
```

Sequences start at 1 per process and advance only on emission. Each line is a complete replacement. Brightness is an integer from 0 through 100 or -1 when unknown. A missing flag means off unless marked unavailable. Do not overwrite pending UI writes with older observations. A disconnected stream should be replaced or fall back to the existing one-shot command, not run two periodic collectors.

## Sources

By default use the first name in sorted `/sys/class/backlight` or set `ORLAD_BACKLIGHT` to an absolute device directory containing `brightness` and `max_brightness`. The percentage is rounded to nearest. `tablet-rotation-locked` and `tablet-auto-brightness` regular files in absolute `XDG_RUNTIME_DIR` map to `rotation` and `auto-brightness`. Missing hardware and unreadable runtime directories are represented by the corresponding entries in `unavailable`.

Blood `Poll` multiplexes stdin and Linux inotify while visible. Parent-directory watches cover close-write, replacement, creation and removal. Irrelevant filenames are ignored. Flag-only events reuse cached brightness. Events in one read are coalesced. Missing watches or unreliable sysfs notifications fall back to the timer and explicit refreshes. A replaced device directory may require restarting for event subscription.

`--provider` replaces **all** native observations. Supply a trusted executable path without arguments; no shell or command protocol. It inherits the caller's environment with null stdin/stderr. Output: first line `42%` or `42`, then one flag per line. Use `-1` for unknown brightness. Flags are sorted and deduplicated, up to 32 ASCII tokens of 1–64 letters, digits, `-_.:`. Invalid brightness alone leaves flags usable. Spawn errors, timeout, nonzero exit, invalid UTF-8, malformed flags, empty output or output over 4096 bytes produce `brightness:-1`, empty flags and `unavailable:["brightness","flags","provider"]`. A later successful sample recovers. No file watch or helper subprocess other than this explicit provider runs in provider mode.

Provider calls are serialized with a one-second process budget and process-group cleanup. Input arriving during a call waits until it finishes. Snapshots are below 4096 bytes; writes are synchronous with no application output queue. Keep reading stdout: a full pipe can stall the helper. This version does not implement D-Bus, retries, service management, sensors, or session policy.

## Build and verify

Build on a compatible machine with Blood 0.0.28 and its linker toolchain on PATH. `./check` only typechecks and compiles; it does not execute the result. Equivalent commands from this directory:

```sh
blood check --offline
blood build --offline -o orlad
```

The test step is independent. Place `orlad` and `test.py` together in a writable directory on the target, with Python 3 available. The target does not need the Blood compiler.

```sh
python3 test.py
```

Fixtures use temporary runtime/backlight trees, isolated child environments and a disposable provider. Tests take about 27 seconds for real visible and hidden intervals. No running display or actual hardware is needed.
