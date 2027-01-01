# orlad — phase 1 status stream

Unprivileged Linux helper for one reader. No daemon registration, display connection or device writes. Blood 0.0.28 owns the protocol, poll loop and snapshots. `bus.c` links libsystemd via Blood FFI for native Linux subscriptions and a separate read-only sensor mode. This is an opt-in trial, not a replacement for the existing profile by default.

## Protocol

```text
orlad status [--provider /absolute/path]
orlad watch  [--provider /absolute/path]
orlad sensor rotation|light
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

Optional `ORLAD_MARKERS` adds up to 30 native flags. Supply a JSON array with absolute parent directories and single filenames, for example:

```sh
ORLAD_MARKERS='[{"name":"input","dir":"/example/state","file":"disabled","mode":"absent"}]' orlad status
```

`file` is on for a regular file; `absent` reverses that test. `directory` is on for a directory or a readable link to a directory (such as a bound device driver). A missing parent, unexpected type or observation error reports the flag as unavailable. Use unique flag tokens as described below, excluding `rotation` and `auto-brightness`. Invalid configuration fails startup. Parent watches are visible-only; explicit refresh and the visible timer cover missed events. Host profiles resolve paths before launch; the helper does not expand variables or globs. Provider mode ignores markers.

Blood `Poll` multiplexes stdin and Linux inotify while visible. Parent-directory watches cover close-write, replacement, creation and removal. Irrelevant filenames are ignored. Flag-only events reuse cached brightness. Events in one read are coalesced. Missing watches or unreliable sysfs notifications fall back to the timer and explicit refreshes. A replaced device directory may require restarting for event subscription.

`ORLAD_SUPPLEMENT` optionally points to an absolute executable supplying extra flags on full observations. Use the provider format below with `-1` on the first line: the helper ignores its brightness and keeps native backlight and file observations. Use distinct flag names and keep the combined set within 32 flags. File events reuse the last successful extra flags without spawning a child. Explicit requests and visible eight-second samples rerun the supplement. A failed query reports provider failure so the UI can fall back to the complete legacy command. There are no periodic hidden queries. This is a bounded query adapter, not a D-Bus subscription.

`--provider` takes precedence over both environment options and replaces **all** native observations. Supply a trusted executable path without arguments; no shell or command protocol. It inherits the caller's environment with null stdin/stderr. Output: first line `42%` or `42`, then one flag per line. Use `-1` for unknown brightness. Flags are sorted and deduplicated, up to 32 ASCII tokens of 1–64 letters, digits, `-_.:`. Invalid brightness alone leaves flags usable. Spawn errors, timeout, nonzero exit, invalid UTF-8, malformed flags, empty output or output over 4096 bytes produce `brightness:-1`, empty flags and `unavailable:["brightness","flags","provider"]`. A later successful sample recovers. No file watch or helper subprocess other than this explicit provider runs in provider mode.

### Optional D-Bus sources

Set `ORLAD_BUS=1` and configure only the sources your profile uses. Omit or empty an option to disable it. `--provider` bypasses native sources. No subscription is opened on hidden startup. Hiding closes both buses as well as the file watches. Explicit hidden refresh and `status` use temporary connections.

- `ORLAD_NIGHT_UNIT` and `ORLAD_HEX_UNIT` are user unit names; `ORLAD_RKVM_UNIT` is a system unit name. Active/reloading/refreshing units set `night`, `hex`, `rkvm` respectively. Only selected unit paths are matched.
- `ORLAD_MAKO=1` watches Mako's `Modes` for `dnd`. `ORLAD_POWER_PROFILES=1` watches UPower PowerProfiles `ActiveProfile`. Both handle invalidated properties by re-reading the property, not by assuming it is off.
- `ORLAD_RESUME=1` requests a full refresh on logind's wake notification. Regular property changes update the service flags without running the supplement. The eight-second hardware fallback does not query D-Bus. The UI should use the legacy command on a disconnected bus or failed configured observation.
- For a different power manager, use a **profile-only** `ORLAD_SUPPLEMENT` instead of `ORLAD_POWER_PROFILES`. Setting `ORLAD_PROFILE_CACHE` to an absolute file containing `unix_seconds profile` skips the helper when the stamp is less than 120 seconds old and the profile is `balanced`, `performance` or `power-saver`. Optional `ORLAD_STATE_FILE` and `ORLAD_CONFIG_FILE` are single file names relative to absolute `ORLAD_PROFILE_DIR`. Both must be older than the cache when configured. Replacements trigger refresh. The host helper remains the authority for decoding and writing the cache. Do not combine this fast path with a supplement carrying other flags.

### Sensor reader

`orlad sensor rotation` or `orlad sensor light` explicitly claims **one** iio-sensor-proxy sensor on the system bus. Run as the active desktop user. Output is a separate stream of changed observations, e.g. `{"version":1,"orientation":"left-up"}` or `{"version":1,"lux":250.5}`. Unknown orientation is `null`; non-lux light sensors are not interpreted as lux. Failure or disconnection exits nonzero. Termination closes the bus connection, releasing its claim. The reader never invokes a compositor or changes brightness. `status` and `watch` never claim sensors. To preserve a single policy owner, replace the reader inside an existing gated service rather than adding a second writer.

### Process limits

Provider calls are serialized with a one-second process budget and process-group cleanup. Input arriving during a call waits until it finishes. Snapshots are below 4096 bytes; writes are synchronous with no application output queue. Keep reading stdout: a full pipe can stall the helper. The helper does not restart services or own session policy.

## Build and verify

Build on a compatible machine with Blood 0.0.28, a C toolchain and libsystemd development headers/libraries. The Nix package also sets the runtime library search path. `./check` only typechecks and compiles; it does not execute the result. Equivalent commands from this directory:

```sh
blood check --offline
blood build --offline -o orlad
```

The test step is independent. Place `orlad` and `test.py` together in a writable directory on the target, with Python 3 available. The target does not need the Blood compiler.

```sh
python3 test.py
```

Run `python3 tests/orlad-bus.py /absolute/path/to/orlad` from the repository root in a systemd user session. It creates and stops only a disposable sleep unit and uses temporary profile inputs.

For a full host profile, run `python3 tests/compare-stream.py /absolute/legacy /absolute/watch-wrapper` from the repository root. The second executable must start the stream directly (or append `watch` after a binary). Use independent, warmed caches so the first collector cannot pay the second one's refresh cost. The defaults compare two 123-second visible windows, including waited child CPU, followed by hidden idle checks. PSS is sampled between observations, not at peak child activity. Run separate memory sampling for short-lived subprocesses. Do not change device state during the comparison.

Fixtures use temporary runtime/backlight trees, isolated child environments and a disposable provider. Tests take about 27 seconds for real visible and hidden intervals. No running display or actual hardware is needed.
