# Orla: a touch-first Sway shell

Make actions easy to hit and state easy to read. Use alignment, spacing and inversion rather than decoration. Keep QML components beside `shell/shell.qml`; `nix/bundle.nix` packages this directory unchanged.

## Restraint

Keep an element only if it helps someone find their way, read state or act. Prefer spacing to nested frames. Name actions in everyday language; avoid implementation details, normal-state badges and instructions that repeat a button. Keep accessible names even when visible labels are redundant. Don't remove a safety check just to save space.

Use buttons only for actions, not headings, instructions or status messages. Show a state once. Prefer the existing selected style over extra checkmarks. Keep instructions in the gesture guide unless the user needs them to recover or finish an action.

## Visual rules

- Inherit `panel.paletteData` from the runtime profile (`nix/defaults.nix`). Dark is black on white for selections, white on black otherwise. Keep the shared warm light palette. Use `inactive` for outlines and `fg` for text. No local palettes or accent colors.
- Use `panel.settings.mono` from the runtime profile throughout. Regular weight; `panel.ui.type` follows the calibrated scale: 16–18 px titles, 14–16 actions, 14–15 text, 12–13 secondary labels, 19–22 functional symbols.
- Use whitespace instead of separators and keep surfaces opaque. Keep control panels square. The floating dock, launcher tiles and search field use rounded corners. On occupied workspaces, reveal both overlays from the top-left corner (64 × 16). They stay until dismissed with Escape or an outside tap. Keep them visible on empty workspaces and in menus. Fit the dock above the keyboard when revealed; let Sway account for the keyboard's exclusive zone. Only input panels reserve space. No blur, gradients, shadows, decorative images or transition animations.
- Use `panel.ui` for dimensions. The touch preset keeps 4 px increments, typically 12–16 px padding, 56 px controls and at least 48 px touch targets; the compact preset scales chrome down for dense keyboard workspaces without changing input behavior. A narrow slider track still needs a full-height touch area.
- Reuse `Key` for actions and selections, `ControlTile` for switches and quick actions, `Level` for sliders. Invert the ON indicator, not the entire switch. Invert the whole target on press. Use `›` for navigation and `↻` for cycling.

## Navigation

- Register control pages in `shell.qml`'s `routes` with a title and parent. Keep the same top-right 560 × 560 frame across pages, bounded by available screen space. Keep `PanelHeader` in place. Only System shows `MetricsFooter`; other pages use that space for content. The bar already shows the time and charge percentage, so System adds the date and battery estimate. Scroll overflowing lists rather than resizing the panel.
- On control pages, back is upper left and close is upper right. The session button is next to close on System. Outside taps dismiss without interacting with the underlying app. The virtual touchpad must pass pointer events through.
- The persistent Applications and Overview buttons toggle their own surfaces. Don't add a second close button there. Open windows on the left and device controls on the right. The full-width drawer uses an adaptive grid of MoreWaita icons and app names. Filter dock apps without changing their saved slots. Hold to edit, group apps by dropping on the center, and reorder at the edges. Search includes folder contents. Keep folder renaming separate from search.
- Keep the bar's fixed-position symbols and five numbered workspaces. Hosts running a dynamic workspace manager may set `dynamicWorkspaces: true`: slots become positions 1..N of the occupied workspaces, renumbered on close, with a `+` key (shown only on a workspace with windows) appending one workspace at the end. Leave gestures outside the reveal corner to applications.

## Workspace overview

The bar’s magnifying glass toggles the overview and stays selected while open. No separate title or close button. Keep workspace positions predictable, including empty destinations. Outline the actual workspace and window geometry; reserve a heavy outer outline for a live drop target.

Use Sway’s layout, not screenshots or a second tiling algorithm. `SwayTree.qml` feeds both the shell and the overview from one event-driven snapshot. Keep the container hierarchy available for future layout tools. Project leaf rectangles relative to their workspace origin and preserve their proportions. With `hideEmptyWorkspaces` enabled, empty workspace cards are hidden in the overview; numbered bar shortcuts and Arrange targets remain available.

Keep navigation separate from editing. Switching or focusing leaves the overview; moving a window keeps the overview open. Address the original container by ID, never by its title or whichever app happens to be focused when a gesture ends.

## Arrange

Overview is for moving between workspaces. Arrange is for changing the current split tree. Use the same Sway snapshot. Selection is local to the overlay until the user chooses Focus. Preview the drag, then recheck the workspace and geometry before sending one targeted command on release. A canceled gesture must not change the layout.

Give dividers a 48 px hit area without drawing a 48 px bar. Only offer directional moves on a single display, since Sway can move a window to a neighboring output. Keep the original controls available for layouts that can't be represented safely as editable splits.

## Cost and checks

Prefer Qt Quick primitives and event-driven service bindings. Load only visible pages; sample metrics only while System is open. Avoid parallel status pollers. Test both orientations, long names, search, folder edits, back/close, outside taps, fullscreen access, and switching between control pages without layout jumps.
