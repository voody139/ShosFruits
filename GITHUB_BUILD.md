# Building the .ipa through GitHub

Two workflows are included. Start with the first one — it needs no Apple account
and answers "does it compile?" in about six minutes.

---

## Step 0 — what you need

| Thing | Why | Cost |
|---|---|---|
| GitHub account | runs the macOS builder | free |
| `gh` CLI *or* a browser | to upload the repo | free |
| Apple Developer account | only for a **signed** `.ipa` | 99 USD/year |
| A Mac | **not needed** — the runner is a macOS VM | — |

The unsigned job works today. The signed job is gated on the paid Apple
membership; there is no way around that, because only Apple issues the
certificates Xcode needs to sign.

> **Runner note:** the workflows use `runs-on: macos-15`. `macos-14` is rejected
> for some accounts with *"The configuration 'macos-14-arm64-us-default' is not
> supported"*, and the job is cancelled before the first step. If `macos-15`
> ever stops working, the error appears as an annotation on the cancelled run,
> not in the log — check the run page, not the step output.

---

## Step 1 — push the repository

The repo is already initialised and committed on this device. From a shell where
you can reach it, run one of these.

### Option A: you have the `gh` CLI

```bash
cd ShosFruits
gh repo create ShosFruits --private --source=. --remote=origin --push
```

That creates the repo, sets `origin`, and pushes `main`. Done — skip to Step 2.

### Option B: you have a GitHub repo already

```bash
cd ShosFruits
git remote add origin https://github.com/<YOUR_USER>/ShosFruits.git
git push -u origin main
```

### Option C: no CLI, browser only

1. github.com → **New repository** → name `ShosFruits` → **Private** → *do not*
   add a README (you already have one) → **Create**.
2. **Uploading an existing file** → drag the whole `ShosFruits` folder in.
   GitHub's uploader keeps directory structure.
3. Commit.

> If the upload drops the `.github` folder (some drag-and-drop paths hide dot
> directories), create the two files by hand: **Add file → Create new file**,
> and type the path `.github/workflows/ios-unsigned.yml`. Pasting the content is
> enough. Without that folder GitHub runs nothing.

---

## Step 2 — run the unsigned build

1. Repo → **Actions** tab.
2. A banner may ask you to enable workflows — click **I understand my workflows, go ahead and enable them**.
3. Left sidebar → **iOS build (unsigned)** → **Run workflow** → branch `main` → **Run workflow**.
4. Wait ~6 minutes. Refresh.
5. Open the finished run → scroll to **Artifacts** → download **ShosFruits-unsigned**.

You get `ShosFruits-unsigned.zip` containing `ShosFruits.app`. An unsigned
`.app` cannot be installed on a phone by itself — it is proof that the code
compiles, and it can be signed later with `codesign` on any Mac.

### If it fails

Open the failed step. The errors you are most likely to see, and what they
mean — the first four were all hit and fixed while bringing this repo up:

| Error | Meaning | Fix |
|---|---|---|
| `The configuration 'macos-14-arm64-us-default' is not supported` | runner label not available for your account | the job is cancelled in under a second and shows **no steps**; switch `runs-on` to `macos-15` |
| `xcodebuild: error: Unable to read project ... damaged ... parse error` | `project.pbxproj` is not a valid OpenStep plist — usually an unquoted `<group>` | run `python3 scripts/check_pbxproj.py`, it names the line |
| `None of the input catalogs contained a matching ... set named "AppIcon"` | the asset catalogue path resolved one level short, or the icon manifest has no `filename` | `bash scripts/verify.sh` checks 8 and 9 catch both |
| `value of optional type 'String?' must be unwrapped` | a real Swift type error | the compiler names file and line; fix and push |
| `No signing certificate "iOS Development" found` | you ran the signed workflow without secrets | use the *unsigned* workflow, or follow step 3 |
| `403` on artifact upload | artifact storage quota | delete old artifacts from previous runs |

`bash scripts/verify.sh` runs nine checks and needs no macOS. It catches the
first three classes above before CI ever sees them.

---

## Step 3 — signed `.ipa` (needs Apple Developer)

### 3a. Make the certificate `.p12`

On a Mac, with your Apple ID added in **Xcode → Settings → Accounts**:

1. Open **Keychain Access** → category **My Certificates**.
2. Find **Apple Development: you@example.com**. If it is not there:
   Xcode → Settings → Accounts → **Manage Certificates** → **+** → *Apple Development*.
3. Right-click → **Export "Apple Development: …"** → save as `cert.p12` →
   set a password. **Remember the password.**
4. Base64 it:

```bash
base64 -i cert.p12 -o cert.p12.base64
cat cert.p12.base64        # copy this whole blob
```

No Mac? Then you cannot mint a certificate — this is the one genuinely
Mac-only step. A rented macOS instance for ten minutes does the job.

### 3b. Make the two provisioning profiles

App ID must exist first: **developer.apple.com → Certificates, Identifiers & Profiles
→ Identifiers → +** → App ID → Bundle ID **explicit** → `com.shosfruits.app` →
enable **App Groups** → create group `group.com.shosfruits.app`.
Then repeat for `com.shosfruits.app.widget`.

Now **Profiles → +** → *iOS App Development* → pick the App ID → pick your
certificate → pick your device → **Generate** → **Download**.

Do it twice: once for the app, once for the widget (`.widget`).

```bash
base64 -i ShosFruits_App.mobileprovision -o app.b64
base64 -i ShosFruits_Widget.mobileprovision -o widget.b64
```

> In practice Xcode's automatic signing generates these for you on first
> archive, and you can fish them out of
> `~/Library/MobileDevice/Provisioning Profiles/`. Either route works; the
> manual one is what a CI runner needs.

### 3c. Add the secrets

Repo → **Settings** → **Secrets and variables** → **Actions** → **New repository secret**:

| Name | Value |
|---|---|
| `BUILD_CERTIFICATE_BASE64` | contents of `cert.p12.base64` |
| `P12_PASSWORD` | the password from step 3a |
| `PROVISIONING_PROFILE_B64` | contents of `app.b64` |
| `WIDGET_PROFILE_B64` | contents of `widget.b64` |
| `KEYCHAIN_PASSWORD` | any random string, e.g. `openssl rand -hex 16` |

Then on the **Variables** tab add `TEAM_ID` — your 10-character team identifier
(visible at developer.apple.com top-right, or in the certificate name).

### 3d. Run it

**Actions** → **iOS signed IPA** → **Run workflow** →
method `development` (for your own registered devices) or `ad-hoc` (for a
handful of others' devices) → **Run workflow**.

Artifacts → **ShosFruits-development-ipa** → `ShosFruits.ipa`.

Install it with **Apple Configurator**, **Xcode → Devices and Simulators**,
or a signing service. On the phone: Settings → General → VPN & Device
Management → trust your developer certificate.

---

## Step 4 — iterate

Change anything, `git commit`, `git push` — the unsigned workflow re-runs
automatically on every push to `main`. Use `workflow_dispatch` runs for the
signed build so you do not burn minutes.

Local checks before pushing, which need no Mac:

```bash
bash scripts/verify.sh          # six structural checks
python3 scripts/gen_project.py  # regenerate the pbxproj after adding a file
```

---

## Honest notes

* **macOS runner minutes are free for public repos; private repos get 2000
  min/month on the free plan.** This build uses ~6 min, so roughly 300 builds
  a month. Switch the repo to public if you want it unlimited — nothing in the
  source is sensitive.
* **The signed workflow needs the paid Apple account**, and the app will only
  install on devices registered in the profiles (or all devices, with a
  Distribution certificate and an App Store/Ad Hoc profile).
* **Do not commit `cert.p12`, `.mobileprovision`, or base64 blobs.** `.gitignore`
  already excludes the raw forms; the base64 strings belong in Secrets only.
  If one leaks, revoke the certificate at developer.apple.com immediately.
* The widget extension has its own bundle id and therefore its own profile.
  Forgetting the second profile is the single most common reason the signed job
  fails with *"Provisioning profile doesn't include the com.apple.security.application-groups
  entitlement"*.
