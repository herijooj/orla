# Orla: a touch-first Sway shell

Make actions easy to hit and state easy to read. Use alignment, spacing and inversion rather than decoration. Keep QML components beside `shell/shell.qml`; `nix/bundle.nix` packages this directory unchanged.

## Visual rules

- Inherit `panel.paletteData` from the runtime profile (`nix/defaults.nix`). Dark is black on white for selections, white on black otherwise. Keep the shared warm light palette. Use `inactive` for outlines and `fg` for text. No local palettes or accent colors.
- Use `panel.settings.mono` from `../typography.nix` throughout. Regular weight; 18 px titles, 16 actions, 15 text, 14 secondary labels, 13 metrics, 20–24 functional symbols.
- Use whitespace instead of separators and keep surfaces opaque. Keep control panels square. The floating dock, launcher tiles and search field use rounded corners. On occupied workspaces, reveal both overlays for five seconds from the top-left corner (64 × 16). Tap outside to dismiss. Keep them visible on empty workspaces and in menus. Fit the dock above the keyboard when revealed; let Sway account for the keyboard's exclusive zone. Only input panels reserve space. No blur, gradients, shadows, decorative images or transition animations.
- Use 4 px spacing increments, typically 12–16 px padding. Aim for 56 px controls, at least 48 px touch targets. A narrow slider track still needs a full-height touch area.
- Reuse `Key` for actions and selections, `ControlTile` for switches and quick actions, `Level` for sliders. Invert the ON indicator, not the entire switch. Invert the whole target on press. Use `›` for navigation and `↻` for cycling.

## Navigation

- Register control pages in `shell.qml`'s `routes` with a title and parent. Keep the same top-right 560 × 560 frame across pages, bounded by available screen space. `PanelHeader` and `MetricsFooter` stay mounted. Only the page body changes. Scroll overflowing lists rather than resizing the panel.
- Back is upper left, close upper right. The session button is next to close on the root page. Outside taps dismiss without interacting with the underlying app. The virtual touchpad must pass pointer events through.
- Open windows on the left and device controls on the right. The full-width drawer uses an adaptive grid of MoreWaita icons and app names. Filter dock apps without changing their saved slots. Hold to edit, group apps by dropping on the center, and reorder at the edges. Search includes folder contents.
- Keep the bar's fixed-position symbols and five numbered workspaces. Leave gestures outside the reveal corner to applications.

## Cost and checks

Prefer Qt Quick primitives and event-driven service bindings. Load only visible pages; sample metrics only while the control frame exists. Avoid parallel status pollers. Test both orientations, long names, search, folder edits, back/close, outside taps, fullscreen access, and switching between control pages without layout jumps.
