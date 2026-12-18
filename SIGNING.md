# Getting a real .ipa

Read this top to bottom once. It is short, and it answers the question "why is
there no .ipa in the zip".

---

## Why your zip had no .ipa

The artifact you downloaded, `ShosFruits-unsigned.zip`, contains
`ShosFruits.app` — a compiled, **unsigned** application bundle. That is all an
unsigned build can ever produce. An `.ipa` is just a zip with a `Payload/` folder
whose contents carry a code signature; without a signature there is nothing valid
to put there. So:

| What you have | What it means | Can it install? |
|---|---|---|
| `ShosFruits-unsigned.ipa` | correct `.ipa` layout, **no signature** | no — sign it, then yes |
| `ShosFruits-unsigned.zip` | bare `.app`, same thing unpacked | **no** |
| `ShosFruits-ipa` from the *signed* workflow | signed by CI | **yes**, on allowed devices |

**Yes, you can build first and sign later.** That is exactly what the unsigned
workflow is for. It now emits `ShosFruits-unsigned.ipa` — the file has the right
`Payload/ShosFruits.app` structure, it just carries no signature, so iOS refuses
it until you run `codesign`. See "Sign later yourself" below.

The signed workflow is the same thing done in one step in CI, once the four
secrets exist.

---

## Sign later yourself (no secrets, no CI signing)

Do this on a **Mac**. `codesign` exists only there.

```bash
# 1. download ShosFruits-unsigned.ipa from the Actions artifact
# 2. list your identities
security find-identity -v -p codesigning

# 3. sign
./scripts/sign_ipa.sh \
    ShosFruits-unsigned.ipa \
    ShosFruits.ipa \
    "Apple Development: you@example.com (XXXXXXXXXX)" \
    ShosFruits_App.mobileprovision
```

The script unzips, embeds the profile, takes the entitlements **from the
profile** (so they cannot disagree with it), signs every nested binary deepest
first, signs the app, re-zips with `Payload/` at the root, and verifies.

Then install with Xcode → Window → Devices and Simulators, or Apple Configurator.
The device must be in the profile.

### Why the build uses Release, not Debug

A Debug build produces `ShosFruits.debug.dylib` and `__preview.dylib` inside the
bundle. Every one of those is nested code and needs its own signature, and the
`__preview.dylib` is a SwiftUI preview artefact that has no business shipping.
Release has no nested dylibs at all — only the main binary and, if enabled, the
widget extension. That is why the unsigned workflow builds Release.

---

## What you need, exactly

You told me: **Apple Development certificate** + **one provisioning profile**.
That is enough for an installable .ipa. One consequence to know up front:

> The widget extension has its own bundle id (`com.shosfruits.app.widget`).
> Your single profile covers `com.shosfruits.app` only, so the workflow builds
> **without** the widget by default. The app itself is complete; only the
> home-screen widget is absent. Setting `include_widget: true` later works once
> you add the second profile.

---

## Step 1 — export the .p12 correctly

This is where most people fail, so follow it exactly.

The `.p12` must contain **both the certificate and its private key**. A file
downloaded from the developer portal *Certificates* page contains only the
certificate and will fail with *"No Apple signing identity in the .p12"*.

**On a Mac:**

1. Open **Keychain Access** → left sidebar → category **My Certificates**
   (not "Certificates").
2. Find a row like `Apple Development: you@example.com (XXXXXXXXXX)` that has a
   disclosure triangle — the triangle means the private key is there.
3. Right-click it → **Export "Apple Development: …"**.
4. Format **Personal Information Exchange (.p12)**, set a password, save.

**No Mac?** You cannot mint or export a certificate from Windows/Linux — Apple
only ships the private key in the macOS keychain. A rented macOS instance for ten
minutes fixes this; see the note at the end.

## Step 2 — base64 both files

On macOS or Linux:

```bash
base64 -i cert.p12 -o cert.b64
base64 -i ShosFruits_App.mobileprovision -o profile.b64
```

On Windows PowerShell:

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("cert.p12"))  | Set-Content cert.b64
```

The result is one long line with no newlines. That whole line is the secret value.

## Step 3 — add four secrets

Repo → **Settings** → **Secrets and variables** → **Actions** → **New repository secret**:

| Name | Value |
|---|---|
| `BUILD_CERTIFICATE_BASE64` | the contents of `cert.b64` |
| `P12_PASSWORD` | the password from step 1 |
| `PROVISIONING_PROFILE_B64` | the contents of `profile.b64` |
| `KEYCHAIN_PASSWORD` | any random string, e.g. from `openssl rand -hex 16` |

`TEAM_ID` is **not** needed — the workflow reads it from the profile and prints it
in the log. Add it as a repository *variable* only if you want to override it.

## Step 4 — run it

**Actions** → **iOS signed IPA** → **Run workflow**:

* `method`: `development`
* `include_widget`: leave **off** (your profile does not cover the widget)

Wait ~8 minutes. The artifact **ShosFruits-ipa** contains `ShosFruits.ipa`.

## Step 5 — install it

An Apple Development .ipa installs only on devices listed in the profile.

* **Xcode** → Window → Devices and Simulators → drag the .ipa onto your device.
* or **Apple Configurator 2** → drag it onto the device.
* First launch: Settings → General → VPN & Device Management → tap your
  developer certificate → **Trust**.

If it says *"Unable to install"*, the device's UDID is not in the profile:
add it at developer.apple.com → Devices, then regenerate the profile.

---

## The rules this workflow enforces for you

It fails early and tells you why, instead of dying inside `codesign`:

| Check | Message you would see |
|---|---|
| secrets missing | `Missing secrets: ...` |
| .p12 has no private key | `No Apple signing identity in the .p12` |
| profile belongs to another app id | `Profile app-id is '...', expected '...'` |
| profile lists no devices | a `::warning::` before the build, not a silent bad .ipa |
| widget requested without its profile | `include_widget is on but WIDGET_PROFILE_B64 is empty` |
| export produced nothing | `No .ipa produced` plus the export folder listing |

---

## Runner label

`runs-on: macos-15`. `macos-14` is rejected for some accounts with
*"The configuration 'macos-14-arm64-us-default' is not supported"* — the job is
cancelled in under a second and **shows no steps at all**. If you ever see a run
that died instantly with an empty step list, that message is an annotation on the
run page, not in the log.

---

## If you later want the widget

1. developer.apple.com → Identifiers → **+** → App ID → `com.shosfruits.app.widget`
   → enable **App Groups** → `group.com.shosfruits.app`.
2. Profiles → **+** → iOS App Development → that App ID → your certificate →
   your device → download.
3. Add it as the secret `WIDGET_PROFILE_B64`.
4. Run the workflow with `include_widget: true`.

---

## Costs, honestly

* Public repo → GitHub macOS minutes are free and unlimited. Yours is public.
* Private repo on the free plan → 2000 min/month, roughly 200 signed builds.
* An `.ipa` built with an **Apple Development** certificate expires when the
  profile expires (a year, usually), and after 7 days if you ever sign with a
  free Apple ID instead.
