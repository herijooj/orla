# Orla roadmap

Keep automatic tiling, five workspaces, one top-left reveal corner and direct access to frequent commands. Test changes in a headless Sway session before trying them on real hardware. These milestones describe the reference setup, not requirements for downstream configurations.

## 1. Shell checkpoint

- [x] Auto-hiding top bar, dock and adaptive drawer; keep keyboard controls accessible.
- [x] Test dock long press, reorder and pin/unpin with a running window.
- [x] Check dock geometry at 1536 × 1024 and 1024 × 1536, and open the portrait drawer.
- [x] Check matching against installed Flatpak desktop IDs using test Wayland clients.
- [ ] Verify actual Moonfin, SpeedyNote and Scribble window IDs and icons during normal use. Exported IDs may differ from runtime IDs.

## 2. Expand and restore

- [x] Verify that expanding and restoring one half of a 50/50 split preserves geometry.
- [x] Restore before launching from the dock/drawer or cycling to another dock window. Verified a third Alacritty window opens focused in a three-way split. Explicit workspace switches bypass this logic.
- [x] Check nested splits and restoring a fullscreen group in headless Sway.
- [ ] Check closing an expanded window and application-driven fullscreen. Do not assume the compositor exposes who requested fullscreen.

## 3. Visual overview

- [x] Share a Sway tree model between shell and overview. Represent each workspace, including empty ones, with proportional window rectangles, icons, titles and focus.
- [x] Tap to switch or focus. Drag between workspaces with drop feedback. Target closes by container ID.
- [x] Exercise switching, focusing, dragging and confirmed close with a virtual pointer in landscape and portrait. Check nested splits, floating windows and group fullscreen/restore in headless Sway.
- [ ] Check finger drag thresholds, small targets and covered windows on a touchscreen.

## 3.1. Adaptive sizing

- [x] Preserve 48 px toolbar targets with compact readouts, shorten touchpad labels and center icons in narrow window previews.
- [ ] Verify compact toolbar readability with a real battery and test narrow displays with the keyboard open.

## 4. Arrange mode

- [x] Overlay the current layout; select a window without sending touches through it.
- [x] Resize dividers, swap tiled windows and move in a direction or to another workspace. Test nested splits and both orientations in headless Sway.
- [ ] Check floating and tabbed layouts on hardware before retiring the existing panel. Keep direct manipulation limited to supported tiled layouts.

## 5. Drawer and polish

- [x] Toggle the drawer from the dock, keep metrics on System and expose timed bar/dock reveal over IPC.
- [x] Test drawer search, folder renaming and reopening in both orientations.
- [ ] Evaluate horizontal pages, folder popovers, drag-to-pin and clearer drop targets.
- [ ] Explore dropping an app onto a workspace to launch it there. Decide how to handle apps that reuse existing windows before implementing this.
- [ ] Recheck touch targets, keyboard space, both orientations, idle CPU and memory. Update Guide.qml with every gesture change.
