# <img src="docs/brand/wordmark.svg" width="210" alt="Orla">

**My take on a touch-first Linux desktop.** Built with Sway and Quickshell, originally for a Surface tablet.

[![Orla on a Surface: miniature workspace layouts and a floating dock over an amber-lit computer room](docs/screenshots/desktop.webp)](docs/GALLERY.md)

[Try it](#try-it) · [Install](#install-with-home-manager) · [Make it yours](#make-it-yours) · [Screenshots & gestures](docs/GALLERY.md)

I want the whole screen when I'm reading a paper. When I open a notebook beside it, I want the two apps to share the screen without making me arrange them first. And when I need a keyboard, a pointer or a different workspace, I want those controls one touch away.

Orla is the setup I use. Take it as it is, change a button, or use the source as the starting point for something very different.

## Workspaces at a glance

The top bar shows miniature layouts instead of workspace numbers. The active workspace is inverted and its focused tile is filled. The bottom magnifier toggles Search. An optional Overview IPC call (`orla ipc call tablet overview`) is also available if you bind a shortcut to it.

## Split handles

Drag the outlined black-and-white circle between tiles to resize them live. The white half faces the focused side of a pair. Tap or right-click the circle for **↻** rotate, **⇄** swap and **=** equalize. Each tile also gets its own controls. Choose **↗** to move that window, then a workspace number or **+** on dynamic profiles. Tap the middle button to expand the tile. Tap **×** on a tile to close it. On the bottom bar, hold **×** for 650 ms in touch mode or click once in compact desktop mode. Right-clicking **×** never closes a window. Escape on desktop or tap outside to cancel.

Drag along a divider to preview **Rotate** (up or left) or **Equalize** (down or right). Release on the highlighted action to apply it, or return to the circle to cancel. With two tiles, drag across the divider to the screen edge and release to expand the larger tile. Tap the half-circle or pull it inward to restore the pre-drag split. This return handle is specific to edge expansion; normal fullscreen stays clear.

For three tiles in a row, rotate the circle between the two you want above and below each other. The other tile stays beside them. The two dividers now share one circle where they meet. Drag diagonally to adjust both splits. Tap or right-click the circle to switch between controls for the pair and the larger split.

Set `"autoSplit": true` to split the previously focused tile along its longer dimension when a new tiled window opens next to it. Wide tiles become columns and tall tiles become rows. Leave it off if a separate autotiling daemon manages placement.

The handles don't reserve any screen space. Regular split handles disappear in fullscreen, while shell menus are open, or when floating windows are present.

## How it works

- Reveal the bar and dock from the **upper-left corner** (`"corner"`, default), by swiping up the **bottom-center pill** (`"pill"`), or with your keyboard binding (`"none"`). Tap outside or press Escape to dismiss. On an empty workspace they stay visible.
- Drag brightness or volume sideways, use a mouse wheel, or tap for sliders. Hold volume to mute. Hold brightness for automatic adjustment on supported hardware.
- Tap Wi-Fi or Bluetooth to open the corresponding device list. Hold Wi-Fi for advanced settings or Bluetooth to toggle the adapter. The battery and clock open system tools and power controls.
- Tap a miniature layout to change workspaces. Hold it to send the focused window there and follow it.
- Tap a dock icon to launch, focus or cycle windows. Hold and release for another window where supported. Hold and drag sideways to reorder pinned apps, or upward to pin or unpin.
- Tap the applications button in the dock to open or close the drawer. Search, arrange apps and create folders there. Apps already in the dock don't take another slot in the drawer.
- Tap the keyboard to show or hide it manually. Hold to switch automatic opening on or off. Hold the touchpad button for editing keys.
- Tap the power profile to cycle through power saver (leaf), balanced (gauge) and performance (rocket, if supported).
- Tap Expand beside × on the bottom bar to zoom into one window or restore the split. Sway still owns tiling, keyboard shortcuts and window placement.

| Applications | Machine Corner |
| --- | --- |
| [![Application drawer and search](docs/screenshots/drawer.webp)](docs/screenshots/drawer.webp) | [![Compact Machine Corner with date, battery and metrics](docs/screenshots/settings.webp)](docs/screenshots/settings.webp) |

| Split handles | Search |
| --- | --- |
| [![Split handle menu and per-tile controls](docs/screenshots/split-menu.webp)](docs/GALLERY.md#split-handles) | [![Dedicated Search panel above the dock](docs/screenshots/search.webp)](docs/GALLERY.md#search) |

These screenshots are from my Surface. The [gallery](docs/GALLERY.md) also shows the reveal pill and the combined three-tile handle. See the [roadmap](docs/ROADMAP.md) for what's next.

## Try it

Early development. The reference system is NixOS on x86-64 with Sway, systemd user services, PipeWire, NetworkManager and BlueZ. This is a **shell for an existing Sway session**, not a distribution or a replacement compositor. Other compositors and architectures haven't been tested.

In a running Sway session with `SWAYSOCK` and `WAYLAND_DISPLAY` set, use Nix with flakes enabled:

```sh
nix run github:herijooj/orla
```

Or clone the source and run `nix run .` from the checkout. Press Ctrl+C in the launching terminal to stop the foreground shell.

Stop any other copy of Orla first. The foreground launcher doesn't start services or change your Sway configuration. It loads JetBrainsMono Nerd Font for the shell without installing it globally. The keyboard controls expect a running Stevia instance on the session bus. The Nix modules below provide a fuller setup.

## Install with Home Manager

Add Orla to your flake inputs and commit the resulting `flake.lock` to pin a revision:

```nix
inputs.orla.url = "github:herijooj/orla";
```

In your Home Manager module, with `inputs` in scope:

```nix
{
  imports = [ inputs.orla.homeManagerModules.default ];
  programs.orla = {
    enable = true;
    # keyboard.enable = false;  # if you already run Stevia
    # sensors = { enable = true; output = "eDP-1"; };
  };
}
```

See [the complete Home Manager example](examples/home-manager/flake.nix) for how to pass the input into a module. After switching your configuration, sign out and back into Sway, then check `systemctl --user status orla.service`.

The user service follows `sway-session.target`. If you manage Sway with Home Manager, enable `wayland.windowManager.sway.systemd.enable`. Otherwise set `programs.orla.target` to your graphical session target and ensure your user manager imports the Wayland and Sway environment. Disable Sway's stock bar if you want the entire screen back. Orla doesn't replace your bindings or input layouts.

On NixOS you can also import `inputs.orla.nixosModules.default` and set `programs.orla.enable = true;` **at the system level** to enable Sway, dconf, UPower, IIO and swaylock PAM support. This doesn't install the user shell by itself. Configure audio, networking, Bluetooth and hardware permissions on your host. Suspend, power profiles and sensor features depend on system support. The Home Manager module uses your `pkgs`; compare its versions with `flake.lock` if the Stevia patches fail.

### Layout and input

Settings are independent: `"density": "compact"` selects leaner bar, dock, panel and drawer dimensions for a keyboard workstation (default `"touch"` keeps larger touch targets; `"rowHeight"` can still override just the bar row), `"virtualInput": false` hides the virtual keyboard and touchpad buttons, and `"workspaceCount": 10, "extraWorkspaces": true` shows ten layout slots plus additional active workspaces, and `"hideEmptyWorkspaces": true` hides empty workspace cards in the overview while keeping the top-bar layouts. None of these settings disables mouse, keyboard or touch input. The bar and dock appear together during search, on empty workspaces, or when revealed from the top-left corner, and stay until dismissed with Escape or an outside tap. Escape closes menus without forwarding the key to the focused app. The default remains five workspaces and touch controls. `"dynamicWorkspaces": true` (with a workspace command implementing positional semantics, e.g. sway-workspace-manager) shows only the occupied workspaces renumbered 1..N, plus a "+" key on occupied workspaces that appends one new workspace; holding "+" moves the window there, and Overview offers a "+" drop card while dragging. Use a workspace command that supports your chosen range; the bundled tablet helper targets five.

On any device, drag a dock icon sideways with the mouse without waiting. Right-click an app to pin or unpin it. The relative order of pinned apps survives a restart; moving running apps does not pin them. On the same device, touch uses hold-and-drag so you can still swipe to scroll.

Bind a Super tap to `orla ipc call tablet toggleChrome` to toggle both bars without opening a menu. Start typing while they are revealed to open the dedicated Search panel with the typed text already entered. The separate `search` call opens that panel directly, with ↑/↓ selection and Enter to launch. Search includes pinned and running applications. The `overview` and `apps` calls open the window overview and app drawer.

Use `orla ipc call tablet power` for session actions, `audio` for audio outputs, `settings` for the system dashboard, `utilities` for system tools, and `guide` for the controls guide. Repeat a call to close its panel, or press Escape.

The guide accepts a `shortcuts` array of `{ "label": "…", "hint": "…" }` objects. The optional `emoji` picker reads `emojiFile` (one emoji and space-separated keywords per line) and passes the chosen emoji as one argument to `commands.copyEmoji`. The `caffeine` picker passes `disable`, `5 min`, `10 min`, `30 min` or `infinite` as a single argument to `commands.caffeineDuration`. Both pickers require the corresponding host configuration. The bar's `commands.caffeine` remains a direct toggle.

### Notifications

Set `"notifications": true` to let Orla serve `org.freedesktop.Notifications` instead of a separate notification daemon. Stop the other daemon before enabling this. Up to three previews sit below the top-right corner of the bar. In compact mode, right-click to dismiss or click to invoke the app’s default action, if available. Touch mode keeps explicit dismissal and action buttons. Open history for the full plain text of longer messages. Repeated titles are omitted from the body. Volume and brightness messages with the `x-canonical-private-synchronous` hint show a level bar. Tap the DND control to silence normal messages, or hold it for history. The IPC calls are `toggleDnd`, `dnd` (query), and `history`. Critical notifications and level feedback bypass DND. The last 30 non-transient, untagged messages stay in memory until cleared or the shell exits. `commands.notificationLed` optionally signals a hardware indicator.

### Optional keyboard shortcuts

The shell doesn't change your bindings. With `orla` on your path, you can add these to your Sway configuration. Replace conflicting bindings first.

```sway
# Left Super on the reference keyboard. Adjust the keycode for your layout.
bindcode --release 133 exec orla ipc call tablet toggleChrome
bindsym Mod4+Tab exec orla ipc call tablet overview
bindgesture swipe:3:up exec orla ipc call tablet apps
```

`reveal` shows the bar and dock without opening a menu, while `toggleChrome` shows or hides them (and `toggleKeyboardChrome` toggles them without capturing typing for Search). `search`, `overview`, `apps` and `settings` toggle their respective panels; `dismiss` closes them.

## Make it yours

`"revealMode"` selects `"corner"` (default), `"none"` (use your keyboard binding), or `"pill"` (swipe up 24 logical pixels from bottom center). The pill reserves no layout space, but its 112 × 10 input region intercepts taps. It disappears in fullscreen, while the bars are shown, and when the monitored virtual keyboard is visible. A keyboard integration can call `tablet toggleKeyboardChrome` to toggle the bars without redirecting typing into Search. Keep an independent shortcut for fullscreen.

`"unmapIdleOverlay": true` releases the transparent workspace overlay while the controls are hidden. The corner and split handles remain available. This defaults to on for desktop and off for touch, where remapping may add latency to the first tap.

Start with `~/.config/orla/settings.json`. Only override what you care about:

```json
{
  "bar": { "center": ["volume", "brightness", "wifi", "bluetooth", "theme"] },
  "colors": { "dark": { "bg": "#161921", "focused": "#92d6ff" } },
  "commands": { "drives": ["thunar"], "terminalRun": ["foot", "-e"] }
}
```

`bar.center` sets the order and visibility of the device controls. Leave it unset for the defaults: `brightness`, `volume`, `wifi`, `bluetooth`, `profile`, `rotation`, `caffeine`, `theme`, `dnd`. If you omit `profile` from the bar, the power switch moves to System. Tap the half-filled circle to switch themes. If your host provides both `theme` and `night`, hold that button to toggle night light; a crescent indicates it is on. Without a theme switch, night light gets its own button by default. Add `night` explicitly to the list if you prefer a separate button. Controls that need an optional command are skipped when it is absent. On narrower displays, level readouts and the clock stack inside their buttons to preserve touch targets. The center group moves to a second row only if the compact controls still don't fit.

Restart Orla after editing settings. `orla profile` prints the base profile **before** these overrides. Commands are argument arrays, not shell strings, and programs must be available to the session. Treat settings and QML as executable code. Never put secrets in Nix settings or share an unreviewed profile.

### Experimental session status stream (x86-64 Linux)

The normal package still uses `commands.status`. To try the read-only Blood provider from a checkout, build `nix build .#orlad` and run `./result/bin/orlad status`. For an integrated shell, `nix run .#orla-with-orlad` enables the stream on the default profile. Stop any existing Orla instance first. The stream is a child of Quickshell; it does not install a system service.

`commands.statusStream` accepts an argument array such as `["/absolute/path/to/orlad", "watch"]`. By default the native provider reads brightness, rotation lock and automatic brightness. You can opt into [file markers, D-Bus subscriptions and power-profile caching](backend/orlad/README.md). The separate `orlad sensor rotation|light` reader only reports observations. Verify all flags against your current profile before switching. For compatibility use `["/absolute/path/to/orlad", "watch", "--provider", "/absolute/path/to/status-script"]` and retain `commands.status` for fallback. This adapter still runs the script; it is not a performance optimization. See [session state](docs/SESSION-STATE.md) for the design and intended scope.

**Want to change the interface itself?** Run `orla init` (or `nix run . -- init`) once. It copies editable QML into `~/.config/orla/shell/` and refuses to overwrite an existing directory. Start Orla again. Edit `Bar.qml`, `Dock.qml` or `Apps.qml` directly. No Nix rebuild is needed. Your copy takes precedence over future packaged QML; rename it to return to the packaged version. The profile stays separate, so your copy doesn't pin old store paths.

For a checkout, `ORLA_SHELL_DIR="$PWD/shell" nix run .` runs the working tree. `ORLA_CONFIG` selects an override file; `ORLA_PROFILE` selects a complete base profile. Favorites and folder order are kept in `$XDG_STATE_HOME/tablet-favorites.json` (default `~/.local/state`) for compatibility with the original setup.

## Development

```sh
nix develop
make test     # isolated headless Sway: both orientations, gestures and control pages
make check    # flake checks
make dev      # current QML on your active display
```

`make deploy` calls your own executable `$ORLA_DEPLOY` or `~/.config/orla/deploy`, passing the absolute checkout path. There is no built-in server, personal network, SSH key or deployment target. Optional `make deploy-<target>`, `make status` and `make release` pass `--deploy-<target>`, `--status` or `--release` before the checkout path. Use these only with a hook that supports them. The hook decides what to activate or publish.

See [design notes](docs/DESIGN.md), [the roadmap](docs/ROADMAP.md) and [the code map](CONTRIBUTING.md). No screenshots of a private desktop are required to contribute.

## License

Orla's original code, artwork and documentation are licensed under the **GNU General Public License, version 3 or (at your option) any later version** (`GPL-3.0-or-later`), without warranty. See [COPYING](COPYING). External software, fonts, icons, trademarks and the wallpaper depicted in screenshots retain their respective rights. The photographs and third-party artwork shown in the gallery are not distributed as theme assets.
