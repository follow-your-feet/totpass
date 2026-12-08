# TOTPass design guidelines

Rules every change to the UI follows. Add to this file when a new rule is agreed.

## Top bar / toolbar: icons, not words

- If an SF Symbol says it clearly, the top bar shows the icon instead of a word.
  The word stays as the button's title, so VoiceOver and long-press still read it:
  `Button("Abbrechen", systemImage: "xmark") { … }` – never `Button("Abbrechen")`.
- Cancel / close: `xmark`, placement `.cancellationAction`.
- Save / done / confirm: `checkmark`, placement `.confirmationAction`, prominent (tinted) Liquid Glass.
- Other common ones: add `plus`, settings `gearshape`, share `square.and.arrow.up`, edit `pencil`,
  delete `trash`, scan `qrcode.viewfinder`, more `ellipsis`.
- Words only when no symbol is unambiguous.
- iOS: use the shared `CancelButton` and `ConfirmButton` in `Sources/TOTPassiOS/App.swift`
  instead of building these by hand.

## Liquid Glass (iOS 26+)

- Follow the current iOS look: let system bars and toolbars render their own glass;
  don't paint backgrounds behind toolbar items.
- Prominent actions use `.buttonStyle(.glassProminent)`; guard with `#available(iOS 26, *)`
  while the deployment target is below 26, falling back to the plain system button.
