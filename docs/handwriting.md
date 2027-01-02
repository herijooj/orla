# Handwriting — experimental, x86_64 Linux

`orla-ink` replays one handwritten line offline. It is not installed by the shell and does not connect to Stevia or send keystrokes. From the Orla checkout (use `path:` while files are untracked):

```sh
nix build "path:$PWD#orla-ink"
./result/bin/orla-ink < line.csv           # pt-BR (Brazilian.dct)
./result/bin/orla-ink en-US < line.csv     # English.dct
```

Use one `x, y` pair per row, top-left origin, `-1, -1` between strokes, optional `X, Y` header. Keep delayed accents in chronological order. Output is UTF-8 text on stdout; errors go to stderr. The tool uses fixed pressure and the central 80% of vertical positions scaled to 50 engine units. This is a starting point, not a calibration for the Surface.

The Nix build replays the first line of WritePad's Linux example through both dictionaries, checks the default locale, malformed input and UTF-16 conversion. The English result initially merged “is a” into “isa”. This English sample does not measure Brazilian Portuguese accuracy.

## Standalone panel

From the Orla checkout run `nix run "path:$PWD#orla-ink-panel"` in Sway. Pointer input is enabled by default because the Surface Pen can arrive as a pointer. Append `-- --pen-only` to require native tablet events. The bottom overlay requests no keyboard focus and does not resize other windows. Close it with **Close**. No text is inserted, and ink is not saved.

Write on the lower rule, then pause for 400 ms. Switch PT-BR / EN-US or tap **Size** and use − / + to recognize the same strokes again. Increase scale if words merge; decrease it if letters split. The CLI also accepts a target height, e.g. `orla-ink pt-BR 60 < line.csv` (20–100, default 50). Undo removes a stroke, Clear removes the whole line.

The offscreen build test draws with a simulated mouse, waits for the preview worker, undoes the stroke, then sends upstream ink through the worker. Physical pen contact, palm behavior and rotation need Surface testing.

## Optional Stevia keyboard

Build `nix build "path:$PWD#stevia-ink"`. This does not replace the normal keyboard. Do not start it alongside another input method. The package extends Orla's Sway-compatible Stevia. For a host-specific keyboard, pass the already patched Stevia derivation and `orla-ink-panel` to `nix/stevia-ink.nix` instead.

Focus a Wayland text field and tap the pen key beside the globe. The globe menu → **Handwriting keyboard** remains available. The panel overlays the keyboard at its allocated height and uses Orla’s `Key.qml`, font and palette. Set `TABLET_THEME` and `ORLA_PROFILE` in Stevia's service to the same files used by the shell; without them the panel uses the default Orla state path and built-in profile. `ORLA_CONFIG` overrides are read at launch.

**Auto** is the default for normal, alphabetic and name fields. After 200 ms without a stroke, the panel previews the result and Stevia sends Wayland preedit. Applications choose how to show it. A second after a successful preview, Stevia commits the text and clears the pad. Another pen stroke cancels that deadline. No match leaves the ink available. The next automatic segment gets a leading space where appropriate, not a trailing space on the previous word. This does not correct spacing inside a single recognized segment.

Once a preview is available and the most recent stroke ends past 80% of the pad, starting in the leftmost 16% below the upper guide commits the previous segment without a newline. Higher strokes are reserved for delayed accents. This is a heuristic. **Enter** is never automatic.

Tap **Auto** to switch to **Manual** and use **Insert** explicitly. Non-prose fields, including terminals, URLs, email and numbers, use manual mode when the application advertises them correctly. **Size** suspends automatic insertion while adjusting scale. **Undo** removes a stroke; **Clear** cancels the preview. Tap Backspace to undo a pending stroke in Auto or delete a character in the application. Hold for 650 ms to remove one word, once. With a ready Auto preview, the hold removes its last word and commits only the preceding words. Otherwise, committed-word deletion uses the application's surrounding text, includes trailing horizontal whitespace and stops at line breaks. It does nothing when context is missing or text is selected. Space and Enter finish a ready Auto draft before acting. **Keyboard** closes the overlay and discards pending ink.

Stevia owns the Wayland input method. It launches one child with private pipes, reads commands from stdout and closes stdin on deactivation. The panel has no public text-injection service. The bridge rejects inactive contexts, password/PIN purposes and hidden/sensitive hints. This depends on applications advertising the field correctly. In testing, `zenity --password` reported a protected field, but `zenity --entry --hide-text` reported normal input. Never use the panel for secrets.

Run `bash tests/ink-stevia.sh "$(readlink -f result)"` with Orla, jq, Sway, dbus-run-session and Zenity on PATH. The optional second argument is the Orla virtual-pointer executable. This coordinate-based smoke test uses an isolated compositor, a synthetic stroke and disposable fields with the stock layout. For the Surface layout with the extra Orla key, set `PEN_X=485`. It checks preedit, timed insertion, deferred spacing, wrap, cancellation, explicit insertion, editing, deactivation and a password dialog. Protocol tracing is confined to this disposable test; do not enable it in a real desktop session.

## Integration plan

1. **Replay (implemented):** pinned WritePad, explicit dictionary and language checks, no user dictionary or stroke logging.
2. **Pen prototype (implemented, hardware testing pending):** separate non-focusable Qt Quick writing panel. Verify contact vs hover, palm rejection, rotation and delayed accents on the Surface. Toggle PT-BR/EN-US and replay the same strokes. Save samples only by explicit action. Compare spacing and accents across writing sizes using “A reunião será amanhã”, “Não há razão para preocupação” and “This is a pen”.
3. **Recognition feedback:** the prototype cancels stale asynchronous jobs. Next expose word alternatives and preserve stroke IDs for corrections.
4. **Stevia integration (opt-in):** isolated GTK tests passed, including switching to a password dialog mid-draft. Verify timing, wrap and compatibility with Qt, browser and terminal clients on the Surface.

Recognition settings informed by Bob Beckett's [plasma-keyboard wrapper](https://gitlab.com/FluffGlitter/plasma-keyboard/-/blob/b735f46/src/handwriting/writepadrecognizer.cpp) (GPL-3.0 option). WritePad is a separate GPLv3 dependency; review dictionary redistribution terms before publishing binaries.
