# Hacking on Orla

Small, personal experiments are welcome. You don't have to turn every preference into an upstream option. If you're sharing a change, describe the workflow it improves and what happens with touch, a keyboard and a pointer.

## Where to start

| Change | Files |
| --- | --- |
| Move or replace a button | `shell/Bar.qml`, `shell/Key.qml` |
| Change what appears on hold | `shell/Dock.qml`, `shell/Guide.qml` |
| Change folders or launcher search | `shell/Apps.qml`, `shell/Search.qml` |
| Adjust reveal or input regions | `shell/shell.qml` |
| Track Sway containers or change workspace previews | `shell/SwayTree.qml`, `shell/Overview.qml` |
| Change split gestures, tile actions or boundaries | `shell/SplitHandles.qml`, `shell/TileActions.qml`, `shell/SplitGeometry.js` |
| Add a control-center action | `shell/Settings.qml`, `shell/SystemPanel.qml`, `shell/Tools.qml`, `nix/defaults.nix` |
| Change packaging or services | `nix/package.nix`, `nix/home-manager.nix`, `nix/nixos.nix` |

The reference shell runs unchanged QML against a JSON profile. Nix supplies the profile and helper executables; no Nix evaluator runs in the UI. Keep device-specific integration on the host. Optional removable storage, network and power controls appear only when their command hooks are supplied. For a new optional action use `visible: panel.has("myAction")` and `onActivated: panel.run("myAction")`. Add its argument array under `commands.myAction` in the host profile. Keep long-running applications outside the shell's service cgroup.

Use `make test` before trying changes on your desktop. The smoke test creates its own Sway socket, runtime directory, private bus and disposable home. It uses synthetic desktop entries, Alacritty clients and a virtual pointer. Both orientations exercise the overview, drawer search and folder renaming, control panels and timed reveal. The probes run only in a disposable copy of the checkout. Both five- and ten-workspace profiles also exercise keyboard search, Escape, mouse drag, pinning, saved order after restart, split-handle gestures, three-tile junctions, pill reveal and idle overlay unmapping. It does not test physical touch, device permissions, power actions or real sensor input. For visual changes, check both orientations and long labels. Use synthetic data for screenshots. Keep personal paths, app histories, network names, tokens and generated profiles out of Git.

Contributions are under GPL-3.0-or-later. Identify any borrowed code and its license. External packages referenced by Nix are not part of the source distribution.
