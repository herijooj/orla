# Orla

**My take on a touch-first Linux desktop.** Built with Sway and Quickshell, originally for a Surface tablet.

I want the whole screen when I'm reading a paper. When I open a notebook beside it, I want the two apps to share the screen without making me arrange them first. And when I need a keyboard, a pointer or a different workspace, I want those controls one touch away.

Orla is the setup I use. Take it as it is, change a button, or use the source as the starting point for something very different.

## How it works

- Touch the **upper-left corner**. The bar and dock appear over your work. Tap outside to dismiss. On an empty workspace they stay visible.
- Tap a number to change workspaces. Hold it to send the focused window there and follow it.
- Tap a dock icon to launch, focus or cycle windows. Hold and release for another window where supported. Hold and drag sideways to reorder pinned apps, or upward to pin or unpin.
- Open the drawer to search, arrange apps and create folders. Apps already in the dock don't take another slot in the drawer.
- Tap the keyboard to show or hide it manually. Hold to switch automatic opening on or off. Hold the touchpad button for editing keys.
- Expand one window temporarily, then restore the split. Sway still owns tiling, keyboard shortcuts and window placement.

## Try it

Early development. The reference system is NixOS on x86-64 with Sway, systemd user services, PipeWire, NetworkManager and BlueZ. This is a **shell for an existing Sway session**, not a distribution or a replacement compositor. Other compositors and architectures haven't been tested.

From a checkout, in Sway with `SWAYSOCK` and `WAYLAND_DISPLAY` set:

```sh
nix run .
```

Stop any other copy of Orla first. The foreground launcher doesn't start services, change your Sway configuration or install fonts. Use JetBrainsMono Nerd Font and MoreWaita for the intended appearance. The keyboard controls expect a running Stevia instance on the session bus. The Nix modules below provide a fuller setup.

## Install with Home Manager

Add Orla to your flake inputs (replace the path with your checkout). For a reproducible setup pin a Git revision rather than relying on a machine-local path.

```nix
inputs.orla.url = "path:/absolute/path/to/orla";
```

In your Home Manager module, with `inputs` in scope:

```nix
{
  imports = [ inputs.orla.homeManagerModules.default ];
  programs.orla = {
    enable = true;
    # keyboard.enable = false;  # if you already run Stevia
    # sensors = { enable = true; output = "eDP-1"; };
    # settings.revealMs = 7000;
  };
}
```

The user service follows `sway-session.target`. If you manage Sway with Home Manager, enable `wayland.windowManager.sway.systemd.enable`. Otherwise set `programs.orla.target` to your graphical session target and ensure your user manager imports the Wayland and Sway environment. Disable Sway's stock bar if you want the entire screen back. Orla doesn't replace your bindings or input layouts.

On NixOS you can also import `inputs.orla.nixosModules.default` and set `programs.orla.enable = true;` **at the system level** to enable Sway, dconf, UPower, IIO and swaylock PAM support. This doesn't install the user shell by itself. Configure audio, networking, Bluetooth and hardware permissions on your host. Suspend, power profiles and sensor features depend on system support. The Home Manager module uses your `pkgs`; compare its versions with `flake.lock` if the Stevia patches fail.

## Make it yours

Start with `~/.config/orla/settings.json`. Only override what you care about:

```json
{
  "revealMs": 8000,
  "colors": { "dark": { "bg": "#161921", "focused": "#92d6ff" } },
  "commands": { "drives": ["thunar"], "terminalRun": ["foot", "-e"] }
}
```

Restart Orla after editing settings. `orla profile` prints the base profile **before** these overrides. Commands are argument arrays, not shell strings, and programs must be available to the session. Treat settings and QML as executable code. Never put secrets in Nix settings or share an unreviewed profile.

**Want to change the interface itself?** Run `orla init` (or `nix run . -- init`) once. It copies editable QML into `~/.config/orla/shell/` and refuses to overwrite an existing directory. Start Orla again. Edit `Bar.qml`, `Dock.qml` or `Apps.qml` directly. No Nix rebuild is needed. Your copy takes precedence over future packaged QML; rename it to return to the packaged version. The profile stays separate, so your copy doesn't pin old store paths.

For a checkout, `ORLA_SHELL_DIR="$PWD/shell" nix run .` runs the working tree. `ORLA_CONFIG` selects an override file; `ORLA_PROFILE` selects a complete base profile. Favorites and folder order are kept in `$XDG_STATE_HOME/tablet-favorites.json` (default `~/.local/state`) for compatibility with the original setup.

## Development

```sh
nix develop
make test     # isolated headless Sway: portrait, landscape, drawer, overview, settings
make check    # flake checks
make dev      # current QML on your active display
```

`make deploy` calls your own executable `$ORLA_DEPLOY` or `~/.config/orla/deploy`, passing the absolute checkout path. There is no built-in server, personal network, SSH key or deployment target.

See [design notes](docs/DESIGN.md), [the roadmap](docs/ROADMAP.md) and [the code map](CONTRIBUTING.md). No screenshots of a private desktop are required to contribute.

## License

Orla's original code and documentation are licensed under the **GNU General Public License, version 3 or (at your option) any later version** (`GPL-3.0-or-later`), without warranty. See [COPYING](COPYING). External software, fonts and icons retain their own licenses.
