# Orla: a touch-first Sway shell

Make actions easy to hit and state easy to read. Use alignment, spacing and inversion rather than decoration. Keep QML components beside `shell/shell.qml`; `nix/bundle.nix` packages this directory unchanged.

## Restraint

Keep an element only if it helps someone find their way, read state or act. Prefer spacing to nested frames. Name actions in everyday language; avoid implementation details, normal-state badges and instructions that repeat a button. Keep accessible names even when visible labels are redundant. Don't remove a safety check just to save space.

Use buttons only for actions, not headings, instructions or status messages. Show a state once. Prefer the existing selected style over extra checkmarks. Keep instructions in the gesture guide unless the user needs them to recover or finish an action.

## Visual rules

- Inherit `panel.paletteData` from the runtime profile (`nix/defaults.nix`). Dark is black on white for selections, white on black otherwise. Keep the shared warm light palette. Use `inactive` for outlines and `fg` for text. No local palettes or accent colors.
- Use `panel.settings.mono` from the runtime profile throughout. Regular weight; `panel.ui.type` follows the calibrated scale: 16–18 px titles, 14–16 actions, 14–15 text, 12–13 secondary labels, 19–22 functional symbols.
- Use whitespace instead of separators and keep surfaces opaque. Keep control panels and both full-width bars square. The bottom bar sits flush against the screen or keyboard. Launcher tiles and the search field use rounded corners. On occupied workspaces, reveal both overlays according to `revealMode`: the top-left corner (64 × 16, `"corner"` default), a bottom-center swipe pill (112 × 10, `"pill"`), or a keyboard binding only (`"none"`). They stay until dismissed with Escape or an outside tap. Keep them visible on empty workspaces and in menus. Fit the dock above the keyboard when revealed; let Sway account for the keyboard's exclusive zone. Only input panels reserve space. No blur, gradients, shadows, decorative images or transition animations.
- Use `panel.ui` for dimensions. The touch preset keeps 4 px increments, typically 12–16 px padding, 56 px controls and at least 48 px touch targets; the compact preset scales chrome down for dense keyboard workspaces without changing input behavior. A narrow slider track still needs a full-height touch area.
- Reuse `Key` for actions and selections, `ControlTile` for switches and quick actions, `Level` for sliders. Invert the ON indicator, not the entire switch. Invert the whole target on press. Use `›` for navigation and `↻` for cycling.

## Navigation

- Register control pages in `shell.qml`'s `routes` with a title and parent. Anchor detail pages at the top right with `PanelHeader`. Utilities, Tools and Session fit two columns of standard-height actions, never stretched to fill a square. Keep confirmation geometry stable. Audio fits its outputs up to the frame limit. Connections and Controls keep a larger, stable reading area so scanning and switching tabs do not move targets. The battery and clock open a narrower, content-sized Machine Corner without a title. Add the date, battery estimate and net battery watts, not another clock or percentage. Only this surface loads `MetricsFooter`: actionable resource readings, mounted media and session controls. Scroll overflowing lists rather than resizing the panel.
- On control pages, back is upper left and close is upper right. The Machine Corner toggles from the bar; its ellipsis opens Utilities and its power button opens Session. Outside taps dismiss without interacting with the underlying app. The virtual touchpad must pass pointer events through.
- The persistent Applications and Search buttons toggle their own surfaces. Don't add a second close button there. Anchor Applications and Search at bottom left, and keyboard, touchpad, Expand/Restore and Close at bottom right. Center the app group on the screen when it fits; scroll only the apps when space runs out. The full-width drawer uses an adaptive grid of MoreWaita icons and app names. Filter dock apps without changing their saved slots. Hold to edit, group apps by dropping on the center, and reorder at the edges. Search includes folder contents. Keep folder renaming separate from search. Super toggles both bars without opening a menu; typing while they are explicitly revealed opens the dedicated Search panel with the initial character preserved. `toggleKeyboardChrome` toggles the bars without capturing typing.
- Show actual workspace layouts in the top bar. Invert the current slot, fill the focused tile and keep positional numbers for shortcuts and accessible names. Hosts running a dynamic workspace manager may set `dynamicWorkspaces: true`: slots become positions 1..N of the occupied workspaces, renumbered on close, with a `+` key (shown only on a workspace with windows) appending one workspace at the end. Leave gestures outside the reveal corner to applications.

## Workspace overview

The bottom bar’s magnifying glass toggles Search. Overview remains accessible via IPC and keyboard shortcuts. No separate title or close button. Keep workspace positions predictable, including empty destinations. Outline the actual workspace and window geometry; reserve a heavy outer outline for a live drop target.

Use Sway’s layout, not screenshots or a second tiling algorithm. `SwayTree.qml` feeds both the shell and the overview from one event-driven snapshot. Keep the container hierarchy available for future layout tools. Project leaf rectangles relative to their workspace origin. Overview keeps the original aspect ratio. In the top bar, clamp the frame between 4:5 and 5:4 and scale each axis independently so split positions remain proportional. With `hideEmptyWorkspaces` enabled, empty workspace cards are hidden in the overview; top-bar layouts and drag destinations remain available.

Keep navigation separate from editing. Switching or focusing leaves the overview; moving a window keeps the overview open. Address the original container by ID, never by its title or whichever app happens to be focused when a gesture ends.

## Split handles

Project the same Sway dividers onto the live workspace. Draw a 28 px circle with a 48 px input area on touch devices, or a 12 px circle with a 20 px input area on compact desktops. Keep the black and white rim. Never reserve space or draw a permanent divider. Resize live while dragging, coalescing movement and stopping if the split identity changes. Recheck the tree before applying menu actions. A tap or right-click reveals split controls on the divider and Move, Expand and Close on each tile. Target the tile by container ID, not by focus. The edge-expansion return handle can be tapped or pulled inward to restore the split, even if shell focus changes. Tap × once to close a tile. Touch mode still requires a hold on the bottom bar’s × or confirmation in Overview. Never close on right-click. Dynamic destinations use positions 1…N and + for N+1. No tabbed or stacking actions.

For a three-tile T, combine the two perpendicular grips at their junction. The disk shows the three tile sectors and fills the focused sector white. A diagonal drag adjusts both splits; = equalizes the selected split. The layout menu can switch between the two splits so each keeps its own controls. Other layouts retain one grip per divider.

## Cost and checks

Prefer Qt Quick primitives and event-driven service bindings. Load only visible pages; sample metrics only while System is open. Avoid parallel status pollers. Test both orientations, long names, search, folder edits, back/close, outside taps, fullscreen access, and switching between control pages without layout jumps.
