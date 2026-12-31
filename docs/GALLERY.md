# Orla on a Surface

I took these screenshots on my Surface running Orla `v0.2.0` with dynamic workspaces, `autoSplit`, and pill reveal enabled. The wallpaper, installed apps and optional device controls reflect my setup.

## Empty desktop and bars

![The desktop with Orla's miniature workspace bar and floating dock](screenshots/desktop.webp)

On an empty workspace, the bar and dock stay visible. Open an app and they get out of the way. By default, touch the upper-left corner to bring them back without resizing your work—the orange corner in [Orla's mark](brand/orla.svg) is a reminder of that gesture. On my Surface, `"revealMode": "pill"` replaces the corner with a small bottom-center pill you swipe up, and tapping Super toggles both bars. Desktop setups can use `"revealMode": "none"` with a keyboard binding. [Configure reveal modes and shortcuts](../README.md#make-it-yours).

## Reveal pill and split handles

![Two tiled terminals with the centered split handle and bottom reveal pill](screenshots/pill.webp)

When tiled windows share the screen and the bars are hidden, Orla projects an outlined black-and-white circle onto the divider. The white half faces the focused side. Drag across the divider to resize live, or drag along it to preview **Rotate** or **Equalize**. In a two-tile layout, drag to an edge to expand the larger tile; a half-circle handle lets you pull inward to restore the split.

Tap or right-click the circle to reveal split controls (**↻** rotate, **⇄** swap, **=** equalize) and per-tile actions (**↗** move, expand, **×** close):

![Split handle action menu and per-tile controls](screenshots/split-menu.webp)

For three tiles in a T layout, the two perpendicular dividers share one circle at their junction, with the focused sector filled white. Drag diagonally to adjust both splits:

![Combined three-tile split handle at a T junction](screenshots/split-junction.webp)

## Applications and Search

![Application drawer with search and a grid of launchers](screenshots/drawer.webp)

Tap the applications button in the dock to open or close the drawer. Apps already in the dock don't take another slot. Hold an app to edit its position, pin it or drop it onto another app to create a folder. Drop at an edge to reorder. Search includes apps inside folders.

The magnifying glass in the dock opens the dedicated Search panel directly. On keyboard setups, starting to type while the bars are revealed opens Search with the first character preserved:

![Dedicated Search panel above the dock and on-screen keyboard](screenshots/search.webp)

## One button, two tools

**Tap** the touchpad button, then slide to move and tap to click. Choose **Drag**, move the pointer and tap **Release** to drop. **Hold** the touchpad button to get editing keys instead.

## Machine Corner

![Compact Machine Corner with date, battery status, microSD toggle, metrics and session buttons](screenshots/settings.webp)

Tap the clock or battery for the compact Machine Corner. The bar shows the time and battery percentage; this panel adds the date, battery estimate and net watts when discharging or charging, optional hardware switches (such as microSD, or power profile if omitted from `bar.center`), and the metrics footer. Only this surface samples CPU, memory and storage metrics. Tap **•••** for Utilities, Tools and the gesture guide, or the power icon for Session actions.

Brightness, volume and connections live in the top bar. Optional controls depend on your host's commands and hardware.

[Back to installation and customization](../README.md#try-it)
