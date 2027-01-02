# Optional overlay on the caller's Stevia (including any host keyboard keys).
{
  stevia,
  orla-ink-panel,
}:
stevia.overrideAttrs (old: {
  postPatch = (old.postPatch or "") + ''
    patch -p1 < ${./stevia-ink.patch}
    patch -p1 < ${./stevia-ink-key.patch}
    substituteInPlace src/pos-input-surface.c \
      --replace-fail '@ink-panel@' '${orla-ink-panel}/bin/orla-ink-panel'
  '';
})
