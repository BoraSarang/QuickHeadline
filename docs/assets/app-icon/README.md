# App icon sources

These are the source images kept alongside the asset catalog.

| File | Use |
|---|---|
| `icon_1024.png` | Light app icon master (1024×1024) |
| `icon_dark_1024.png` | Dark app icon master, kept for a future Icon Composer or runtime swap |

## Why the dark variants are not in `Assets.xcassets`

A classic macOS `AppIcon.appiconset` does not accept dark `appearances`
entries the way an iOS icon set does. Adding them makes `actool` report
`The app icon set "AppIcon" has 10 unassigned children` and silently drops the
dark files. The light icon is therefore the bundle icon; the menu bar icon is a
template image and adapts to light/dark automatically.

The dark slot PNGs that used to sit in the asset catalog are preserved in Git
history and can be regenerated from `icon_dark_1024.png` with `sips`.

If macOS dark Dock icons become a requirement, the options are:

1. Add an Icon Composer `.icon` bundle for macOS 26 and its appearances.
2. Swap `NSApplication.shared.applicationIconImage` at runtime when
   `NSApp.effectiveAppearance` changes, using `icon_dark_1024.png`.

`Scripts/make-icons.swift` still draws the 10 light slots and the menu bar
template from vector, so these PNGs are references rather than build inputs.
