# ShosFruits — Technical Research Map

Status: **phase 1 deliverable**. Read this before judging the code, because the code in
this repository is deliberately scoped to what a third-party iOS app can actually do.

Author of build: t.me/voodynn · Target: iOS 17.0+ · Swift 5.9+ / SwiftUI

---

## 1. What was actually inspected

### 1.1 Swiss Knife (`werpon2k16/swiss-knife`)

Read the repository README (fetched from GitHub, AGPL-3.0). Findings:

| Aspect | Value as published by the project |
|---|---|
| Category | "multi-exploit iOS customization and tweaking toolbox", not a jailed utility app |
| Claimed range | iOS 15.0 – 27.3 |
| Built with | Swift + SwiftUI front end, UIKit interop, `L(...)` runtime localization over 84 `.lproj` bundles, low-level C / ObjC / Rust FFI underneath |
| Ships | precompiled `.dylib` / `.xcframework` primitives (`AirliftFFI`, `libxpf`, `libgrabkernel2`, kernel read/write libs) |
| Feature engines it names | `hotd0g`, `WorseQuery`, `Escape`, `Airlift`, `BookRestore`, `PosterRestore`, `DarkSword`, `SparseRestore`, `KFD`, `MacDirtyCow` |
| Real feature set | font overwrite, icon themes, **passcode button** restyling from `TelephonyUI.framework` assets, layered wallpaper packages (`.tendies`) via PosterBoard, full-disk diagnostics |
| Licence | AGPL-3.0, with MIT / GPL-3.0 / AGPL-3.0 third-party components |

**Architectural takeaway (this is the useful part for ShosFruits):** every listed engine is a
*primitive* that grants one write channel. The app layer is a thin, capability-resolved UI:
detect iOS version → resolve which primitive is usable → run one of N implementations of the
same operation. That "capability resolver + N strategies behind one protocol" shape is a good
design and it is reproducible **without** the exploit half. That is exactly what ShosFruits
implements: an export/render pipeline with a resolver and honest capability reporting, no
kernel primitives.

**What I did not do:** no code was copied. AGPL-3.0 code would force this project under
AGPL too, and most of it is exploit glue that has no place in a store-distributed app.

### 1.2 HotD0g

Verified from three independent public sources (EpiFive write-up, Malwarebytes blog,
Cybernews) plus the Swiss Knife engine table:

* It is a **sandbox escape primitive**, published by researcher `lostfnm` around 11 December 2026.
* Mechanism: an `AppleEvent` / Shortcuts-daemon based **file writer** that reaches outside the
  app container — i.e. read/write of other apps' data containers, media stores, parts of the
  user Library.
* Claimed coverage: iOS 15.0 through 27.3 RC.
* Third-party reporters describe it as unpatched *as reported*; Apple had not confirmed a fix at
  publication time. I could not verify current patch status from here, so treat that as
  unconfirmed rather than fact.
* There is **no documented API** for it. It is not a framework, not an entitlement, not a
  `probing` service. Calling it "HotD0g integration" in an app is only possible by shipping the
  primitive itself or vendoring someone's compiled dylib.

**Conclusion for the product:** ShosFruits does **not** integrate HotD0g or any exploit. That is
not a hedge, it is a hard technical fact plus a product decision:

1. Shipping it means distributing a working sandbox-escape chain — a criminal/abuse issue on
   other people's devices, and it also detonates the "we are a utility app, not malware" story.
2. It cannot be signed for TestFlight / App Store review; the reviewer binaries flag the
   private-API surface immediately.
3. It is version-locked. Every iOS point release breaks it. A commercial product cannot have its
   core feature die at each `.1` update.

---

## 2. Capability matrix — what an app can do on iOS, honestly

This table drives the feature list in `Core/Capabilities.swift`. "Public API" means the feature
works on a stock device with a normal developer signature.

| Feature class | Public API | Needs entitlement / special signing | Needs exploit / jailbreak |
|---|---|---|---|
| Device info (model, SoC, RAM, disk, uptime, thermal, battery) | ✅ `ProcessInfo`, `sysctl`, `UIDevice`, `FileManager.volumeAvailableCapacityForImportantUsage`, `ProcessInfo.thermalState` | — | — |
| Battery / storage / memory diagnostics | ✅ | — | — |
| File browsing **inside own container + user-picked files** | ✅ `fileImporter`, security-scoped bookmarks | — | — |
| Browse *other apps'* containers | ❌ | ❌ | ✅ (this is HotD0g's whole purpose) |
| Export wallpapers at device resolution | ✅ render + `UIImageWriteToSavedPhotosAlbum` | — | — |
| Install a layered wallpaper package into PosterBoard | ❌ | ❌ | ✅ (`.tendies` + PosterBoard DB) |
| Icon themes (change SpringBoard icons) | ❌ | ❌ | ✅ |
| Fonts: browse system fonts, preview, pick for the app | ✅ | — | — |
| Fonts: install into the system font registry | ❌ per-device for other apps | — | ✅ (overwrite `/System/Library/Fonts`) |
| Custom widgets (Home Screen, Lock Screen) | ✅ WidgetKit | — | — |
| Live wallpaper / animated home screen | ❌ (system-only) | — | ✅ |
| Local backup/restore of *picked* files into a `.shosbundle` archive | ✅ | — | — |
| Full device backup / restore (like Finder) | ❌ | ❌ | ❌ even jailbroken, that's a host-side job |
| Device-wide DNS / proxy / network config | ❌ (app-local only) | ❌ Network Extension entitlement | — |
| App list with icons for *all* installed apps | ⚠️ `LSApplicationWorkspace` is private; public alternative is your own app + family + URL-scheme probing only | — | — |
| Per-app data deletion ("app manager") | ❌ | ❌ | ✅ |
| Screen recording / system-wide overlay | ❌ | ❌ ReplayKit is broadcast-picker only | — |
| Bulk-edit / batch rename inside a picked folder | ✅ | — | — |
| QR / barcode generation, image inspection | ✅ CoreImage | — | — |

**So the honest product is:** a first-class *customization studio + diagnostics + file workshop*
that runs on any signed device, plus a clearly labelled **Capability Explorer** that tells the
user which features require better privileges and why. No fake buttons, no placebo toggles.

That is also what makes it teachable: the app's own capability table is the lesson.

---

## 3. Architecture of ShosFruits

```
ShosFruits/
├─ ShosFruits/                      app target (iOS 17+, SwiftUI)
│  ├─ ShosFruitsApp.swift           @main, AppModel injection
│  ├─ Core/
│  │  ├─ AppModel.swift             @Observable root: settings, library, jobs
│  │  ├─ Capabilities.swift         the matrix above, as data
│  │  ├─ DeviceInfo.swift           sysctl / ProcessInfo probes
│  │  ├─ Storage.swift              local "workshop" sandbox + bookmarks
│  │  ├─ Diagnostics.swift          memory, disk, thermal, uptime
│  │  ├─ Theme.swift                design tokens (color, type, spacing)
│  │  └─ Plugin/
│  │     ├─ ShosPlugin.swift        protocol every module implements
│  │     └─ PluginRegistry.swift    discovery + enable/disable + ordering
│  ├─ Features/
│  │  ├─ Home/                      dashboard: device card, quick actions
│  │  ├─ Wallpapers/                procedural renderer + gallery + export
│  │  ├─ Icons/                     icon-grid renderer → PNG sheet export
│  │  ├─ Fonts/                     system font browser + sample sheet
│  │  ├─ Widgets/                   widget config preview
│  │  ├─ Files/                     sandbox browser, import/export, rename
│  │  ├─ Backup/                    .shosbundle archive create/extract
│  │  ├─ Diagnostics/               live gauges + report export
│  │  ├─ Capabilities/              this matrix rendered in-app
│  │  └─ Settings/                  appearance, plugin toggles, about
│  └─ Resources/                    app icon assets, Info.plist keys
├─ ShosFruitsWidget/                WidgetKit extension (small/medium/lock)
├─ ShosFruits.xcodeproj/
├─ Config/                          ExportOptions.plist, entitlements
└─ scripts/                         make_ipa.sh, verify_ipa.sh
```

### Module contract

```swift
protocol ShosPlugin: Identifiable, Sendable {
    var id: String { get }              // stable, e.g. "shos.wallpapers"
    var title: String { get }
    var symbol: String { get }          // SF Symbol
    var minimumCapability: Capability { get }
    func isAvailable(in caps: CapabilitySet) -> Bool
}
```

`PluginRegistry` holds built-ins plus any JSON-described plugin bundles found in
`Documents/Plugins/*.shosplugin` (declarative, no code execution), so the "plugin system" is
real but cannot be hijacked into a code-loading vector.

### Design language

* Dark-first, "studio" palette: near-black `#0B0E12`, panel `#12171D`, accent lime `#B6F09C`,
  secondary cyan `#7FD1E8`, danger `#EF5350`.
* Radii 18/14, 1px hairline strokes at 8 % white, generous 4/8/12/20 spacing scale.
* Typography: SF Pro (`.rounded` for numbers, `.default` for prose), display sizes 34/28/22.
* Cards over lists; every screen has a "what this can't do" footnote — the honesty as a visual
  motif, not a disclaimer buried in settings.

---

## 4. Build & IPA

iOS builds need macOS + Xcode; nothing here can compile an `.ipa` on Android, and no CI
signing identity exists. Delivered instead: a complete, openable Xcode project, an
`ExportOptions.plist` for both `development` and `ad-hoc`, and a documented path for
unsigned/`-allowProvisioningUpdates` builds. `scripts/make_ipa.sh` performs
`xcodebuild archive` → `exportArchive` and is meant to be run by whoever holds the signing
certificate.

---

## 5. Compliance decisions (deliberate, and not negotiable in code review)

1. No kernel exploit, sandbox escape, or private-API dylib ships in this repo.
2. No hidden persistence, no daemon, no background privilege escalation.
3. All filesystem access goes through the sandbox, the document picker, or a user-granted
   security-scoped bookmark. No path traversal tricks.
4. Every unavailable feature is shown as unavailable, with the reason from §2.
