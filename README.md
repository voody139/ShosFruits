# ShosFruits

Customization studio, device toolkit and honest capability reference for iOS 17+.
Swift · SwiftUI · WidgetKit. Author: [t.me/voodynn](https://t.me/voodynn)

Read **[RESEARCH.md](RESEARCH.md)** first: it is the technical map this codebase was
built from, including what was verified about Swiss Knife and HotD0g and why no
privileged capability ships in the binary.

---

## What the app actually does

| Area | Implemented with public API | Cannot be done by a signed app |
|---|---|---|
| Device info | model, machine id, SoC cores, RAM, screen, kernel | — |
| Diagnostics | battery, thermal, uptime, footprint, storage; exportable report | — |
| Wallpapers | 8 procedural styles, deterministic seeds, export at exact panel resolution | setting the wallpaper (system action) |
| Icons | icon-sheet composer, 5 visual styles, per-cell editing, PNG export | replacing SpringBoard icons |
| Fonts | every system family, live preview, specimen export, per-app font registration | overwriting `/System/Library/Fonts` |
| Widgets | small / medium / lock-screen widget, configured in-app | live wallpaper, overlay above other apps |
| Files | real browser over the app container, document picker import, rename, delete, share | reading another app's container |
| Backup | `.shosbundle` archive of any workshop folder, readable in five lines of any language | full device backup (host-side job) |
| Plugins | registry + declarative `.shosplugin` JSON bundles | loading executable plugin code |

Every row in the third column is *displayed* in the app as unavailable, with the
reason. Nothing is faked, and there is no placebo toggle anywhere.

## Screens

* **Home** — device card, live runtime, quick actions, capability budget, module list driven by the plugin registry.
* **Studio** — Wallpaper Studio, Icon Studio, Font Lab, Widget Composer.
* **Files** — folder tabs, storage meter, preview sheet, bulk archive.
* **System** — Diagnostics, Capability Explorer, module inspector, self inspection.
* **Settings** — theme, accent, behaviour toggles, storage, about.

## Design language

Dark-first "studio" palette: `#0B0E12` base, `#12171D` panels, lime `#B6F09C` accent,
cyan `#7FD1E8` secondary, 18/12 pt continuous radii, 1 px hairlines at 8 % white,
4/8/12/20/28 spacing scale. Numbers use SF Rounded; identifiers use SF Mono.
Cards over lists, and every screen ends with what it cannot do — the honesty is
the visual motif.

## Build

**CI is green.** `.github/workflows/ios-unsigned.yml` compiles the project on a
`macos-15` runner without any Apple account and uploads `ShosFruits-unsigned.zip`.
The signed workflow produces an installable `.ipa` once the five secrets in
[GITHUB_BUILD.md](GITHUB_BUILD.md) are set.

### Local

```bash
python3 scripts/gen_project.py     # regenerate ShosFruits.xcodeproj from the file lists
bash    scripts/verify.sh          # structural checks that run without Xcode
./scripts/make_ipa.sh TEAMID ad-hoc   # macOS + Xcode 15 only
```

`gen_project.py` derives every pbxproj UUID from the file path, so adding a Swift
file means adding one line to `APP_SOURCES` and re-running it. That removes the
usual class of "Xcode will not open the project" bugs.

### Requirements

* iOS 17.0 deployment target (uses `@Observable`, `ScrollView` APIs, modern SwiftUI).
* Xcode 15+, Swift 5.9.
* A signing team for the app and the widget extension, plus the App Group
  `group.com.shosfruits.app` enabled on both.
* `NSPhotoLibraryAddUsageDescription` is already declared in `Info.plist`.

### About the `.ipa`

An `.ipa` is produced by `xcodebuild archive` + `exportArchive`, which requires
macOS and a provisioning profile. There is no way to build or sign one on the
device this repository was authored on, so `make_ipa.sh` is the deliverable: it
generates the project, archives, exports, and prints the distribution summary.
Unsigned/`-allowProvisioningUpdates` variants are supported by the same script.

## Architecture notes

* `AppModel` is a single `@Observable` root injected through the environment; no
  singleton state apart from the deliberately narrow `AppStorageBridge` used by
  the file importer.
* `Capabilities` is the single source of truth for the feature matrix. The
  teacher-facing screen, the module availability logic and the build banner all
  read from it, so the docs cannot drift from the code.
* `WorkshopStorage` owns every filesystem write. All paths are inside the
  container; user files arrive through the document picker with a
  security-scoped URL that is released immediately after copying.
* `WallpaperDesign.Rng` is a deterministic xorshift, so a seed reproduces a
  wallpaper exactly on any device — the gallery thumbnail and the 1290×2796
  export are the same image by construction.
* `BundleArchiver` defines `.shosbundle`: JSON manifest plus base64 payloads.
  Chosen over ZIP because Foundation has no public zip API and a third-party
  archiver would hide the interesting part of the lesson.

## Compliance

No kernel exploit, sandbox escape, private API, daemon, or hidden persistence.
All filesystem access is container-scoped or user-granted. Every unavailable
feature is labelled as such rather than faked. See RESEARCH.md §5.
