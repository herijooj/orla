# Proposal: a session state service for Orla

**Prototype:** `nix build .#orlad` builds the producer; `nix build .#orla-with-orlad` opts into native status on the default profile. See [protocol and fixtures](../backend/orlad/README.md). The prebuilt Blood compiler can fail with SIGILL on older x86-64 CPUs. Build on a compatible machine and transfer the generic package; no compiler is needed at runtime. The external provider adapter is for comparison, not a speedup.

**Decision to test:** Build toward one optional, unprivileged `orlad` process for state that is expensive to rediscover or must survive QML reloads. Start with the actual stream and a single consumer. Do not build a set of competing status tools first. The service is not required to run Orla, and this proposal does not change the current profile format.

The product goal is immediate usable controls with accurate state, not a particular process count or language. Opening a panel should not launch a pipeline of queries. A shell reload should not reset sensor policy. A broken provider must not prevent launching apps, changing workspace, or unlocking the screen.

## Why draw the boundary here?

The public `nix/defaults.nix` status helper reads brightness and two flags. That alone is not a reason to require a daemon. A more involved tablet profile queried systemd, the current power mode and notifications as well. In a short visible-bar sample, waited children accounted for roughly 440 of 480 ms of service CPU over 66 seconds. That is an upper bound, not a promise of savings. The same machine showed very little CPU use with the bars hidden. A watcher that polls continuously would be a regression.

The largest first-open delay was synchronous drawer image loading. Removing device status reads did not materially improve it. An IPC service that hands QML a list of icon paths would still leave Qt decoding the same images. Keep icons and presentation in Qt unless measurements show a distinct need for a shared thumbnail cache.

| Owner | Responsibility |
| --- | --- |
| Quickshell | Layout, menus, gestures, icons, app catalog, search, favorites, existing PipeWire/UPower/network/Bluetooth bindings and Sway UI projection. |
| `orlad` candidate | Last known **observed** status, freshness, change subscriptions, and coalescing for providers not already tracked by Quickshell. Later, sensor policy only if it replaces an existing owner. |
| Sway and workspace manager | Authoritative workspace state and the existing ordering/serialization policy. No second reorder daemon. |
| Host profile and OS | Provider selection, hardware paths, permissions, power and lock policy, action commands. No command execution API in the state protocol. |

## First vertical slice

1. Add a `commands.statusStream` opt-in alongside the existing `commands.status`. Start `orlad` as a Quickshell `Process` with buffered line I/O, not a permanently enabled system service. One reader, one stream; no socket discovery, client management, or extra daemon to supervise. The initial implementation can be Blood, but provider feasibility matters more than the language.
2. Emit a complete, versioned, newline-delimited JSON snapshot on initial connection and meaningful changes. Include a sequence number, brightness percentage or unknown, known flags, and explicit unavailable/stale fields. A missing service is not the same as a disabled feature. Coalesce bursts; bound message length and pending output. Ignore unknown optional fields. Restarting the producer resets its sequence space.
3. Let QML signal `visible`, `hidden`, and explicit refresh after an action. Show the last valid snapshot immediately. Never overwrite an in-progress slider drag with an older brightness observation. The service is a reader first: existing action hooks still perform writes. Refresh after resume. On malformed data, startup timeout or disconnect, mark affected fields stale and use the existing status command with bounded retry. Never run both periodic collectors in parallel.
4. Implement runtime flag files and backlight first. Watch parent directories for atomic file replacements. Verify actual hardware notifications before relying on them; if unreliable, resample on reveal and after actions, with a slow visible-only fallback for external changes. A change to a flag must not rerun every provider. Test the richer host profile too: a fast static flag reader alone is not a win.
5. Measure service-state and power-provider options independently. Use existing D-Bus notifications where practical; do not reimplement D-Bus or infer a power mode from undocumented files. Keep a bounded cached query when that is the only stable interface. If Qt already exposes the needed property, prefer reading it there rather than mirroring it over IPC.

## When to make it a real session daemon

Move the same state engine behind a user service and private runtime socket only when a second client needs the same subscriptions, or when work really must survive a shell restart (e.g. sensor smoothing). No root service. Restrict the endpoint to the user's private runtime directory. Always send a fresh snapshot on reconnection. A client that stops reading must not block other clients. Screen rotation and ambient brightness can be separate providers, but never enable two writers for one device. Keep a per-provider disable switch.

## Acceptance test before enabling by default

Alternate current and candidate runs on the same device. Use identical power mode, display brightness, workspace content and service availability. Measure the whole process tree, including the helper. Use repeated runs longer than the power-profile cache lifetime. Report startup separately from sustained CPU, private/PSS memory, child executions, update latency and idle wakeups. Compare AC and battery separately.

- Correctness: replay snapshots and test unknown values, rapid toggles, slider writes, lock/resume, missing hardware, provider failure, exit/restart and fallback. Old profiles must continue working unmodified.
- Suggested gates: no repeating subprocesses while hidden, no measurable hidden CPU regression, at least 50% less steady visible status CPU on the richer profile, and less than 5 MiB additional PSS. Target p95 under 100 ms to show cached state and under 250 ms to reflect local changes from a working subscription. These are targets, not measured results.
- If an event-aware QML adapter plus a small helper meets the same goals more cheaply, stop there. If only the rich profile benefits, ship the service as an optional integration rather than making it part of every Orla installation.
