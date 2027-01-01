# Orla roadmap

Keep automatic tiling, predictable workspace positions and direct access to frequent commands. Test changes in a headless Sway session before trying them on real hardware. These milestones describe the reference setup, not requirements for downstream configurations.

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
- [x] Keep the edge-expansion return handle available after focus changes; verify tap and inward-drag restore in headless Sway.
- [ ] Check closing an expanded window and application-driven fullscreen. Do not assume the compositor exposes who requested fullscreen.

## 3. Visual overview

- [x] Share a Sway tree model between shell and overview. Represent each workspace, including empty ones, with proportional window rectangles, icons, titles and focus.
- [x] Tap to switch or focus. Drag between workspaces with drop feedback. Target closes by container ID.
- [x] Exercise switching, focusing, dragging and confirmed close with a virtual pointer in landscape and portrait. Check nested splits, floating windows and group fullscreen/restore in headless Sway.
- [ ] Check finger drag thresholds, small targets and covered windows on a touchscreen.

## 3.1. Adaptive sizing

- [x] Preserve 48 px toolbar targets with compact readouts, shorten touchpad labels and center icons in narrow window previews.
- [ ] Verify compact toolbar readability with a real battery and test narrow displays with the keyboard open.

## 4. Split handles

- [x] Replace Arrange with live split handles and per-tile actions.
- [x] Combine perpendicular dividers in three-tile T layouts into one junction grip.
- [x] Add drag-along-divider Rotate/Equalize previews and reversible edge-expand return handles.
- [x] Test nested splits, resizing, rotation, swaps, workspace moves, expand and hold-to-close in headless Sway.
- [ ] Evaluate handle visibility and pointer targets on a compact keyboard workstation.

## 5. Compact desktop, reveal modes and performance

- [x] Replace the full System panel with the compact Machine Corner and content-sized detail pages.
- [x] Add `revealMode` (`"corner"`, `"pill"`, `"none"`), `toggleKeyboardChrome` and dedicated Search panel.
- [x] Load desktop controls on demand, support `unmapIdleOverlay` and handle Sway events without spawning Qt clients.
- [x] Exercise pill reveal, idle overlay unmapping, split gestures and compact layouts in headless Sway.

## 6. Drawer and polish

- [x] Load drawer icons asynchronously. Keep touch targets fixed and show the app's first letter while loading or if decoding fails.
- [x] Toggle the drawer from the dock, keep metrics on System and expose timed bar/dock reveal over IPC.
- [x] Test drawer search, folder renaming and reopening in both orientations.
- [ ] Evaluate horizontal pages, folder popovers, drag-to-pin and clearer drop targets.
- [ ] Explore dropping an app onto a workspace to launch it there. Decide how to handle apps that reuse existing windows before implementing this.
- [ ] Recheck touch targets, keyboard space, both orientations, idle CPU and memory. Update Guide.qml with every gesture change.

## 7. Session state

- [ ] Prototype the optional [session state stream](SESSION-STATE.md) against the existing status hook. Measure the complete shell and helper before choosing a deployment model.
