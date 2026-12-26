# Orla on a Surface

I took these screenshots on my Surface, running Orla at 125% scale. The overview uses a few temporary terminal windows with sample titles to show how Sway splits the screen. The wallpaper, installed apps and optional device controls reflect my setup.

## From the corner

![The desktop with Orla's top bar and dock](screenshots/desktop.webp)

On an empty workspace, the bar and dock stay visible. Open an app and they get out of the way. Touch the upper-left corner to bring them back without resizing your work. The orange corner in [Orla's mark](brand/orla.svg) is a reminder of that gesture. On my Surface, tapping Super toggles both bars; typing while they are visible opens the dedicated Search panel. [Set up your own shortcuts](../README.md#optional-keyboard-shortcuts).

## Workspace overview

![Five numbered workspaces and a window list in landscape](screenshots/overview.webp)

Use the optional Super+Tab binding to toggle Overview. The magnifying glass now opens Search. The previews show window positions, not contents. An empty outline is a workspace you can use right away.

- Tap the number or unused space **inside a preview** to switch workspaces. Tap a window to focus it.
- Drag a window to another preview. Release when the destination is outlined. Sway handles the tiling and the overview stays open. Release outside the other previews to cancel.
- Tap **List** on an occupied workspace to reach small or covered windows. Tap a title to focus it, or **Close → Confirm** to close just that window. **Cancel** leaves it open.

In portrait, the same five workspaces and list fit into two columns instead of three.

[<img src="screenshots/overview-portrait.webp" alt="Workspace overview in portrait with two columns" width="420">](screenshots/overview-portrait.webp)

## Applications

![Application drawer with search and a grid of launchers](screenshots/drawer.webp)

Tap the applications button in the dock to open or close the drawer. Apps already in the dock don't take another slot. Hold an app to edit its position, pin it or drop it onto another app to create a folder. Drop at an edge to reorder. Search includes apps inside folders.

## With the keyboard open

![The overview and dock fit above the on-screen keyboard in landscape](screenshots/keyboard.webp)

Tap the keyboard button to show or hide it. Hold it to change whether the keyboard opens automatically. The dock and workspace previews fit above the keyboard, so you can switch windows without putting it away.

## One button, two tools

| Tap: virtual touchpad | Hold: editing keys |
| --- | --- |
| [![Touchpad and precision controls](screenshots/touchpad.webp)](screenshots/touchpad.webp) | [![Editing shortcuts](screenshots/keys.webp)](screenshots/keys.webp) |

**Tap** the touchpad button, then slide to move and tap to click. Choose **Drag**, move the pointer and tap **Release** to drop. **Hold** the touchpad button to get editing keys instead.

## System

![System tools and performance metrics](screenshots/settings.webp)

Tap the clock or battery for system tools, the gesture guide and session actions. The bar shows the time and battery percentage; System adds the date and a battery estimate when available. Only this page samples the metrics in the footer.

Brightness, volume and connections are in the bar. The power profile switch lives there too, unless you leave it out of `bar.center`, in which case it appears in System. Optional controls depend on your host's commands and hardware.

[Back to installation and customization](../README.md#try-it)
