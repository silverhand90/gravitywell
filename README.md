# GRAVITY WELL — native iOS proof of concept

A tilt-steered survival game for iPhone. One screen, no assets, no network.

**What it proves** (all real device APIs, no web wrapper):
- CoreMotion attitude → tilt steering
- Multi-touch pulse that repels hazards
- CoreHaptics transient + continuous events
- Torch blinking on impact (back camera LED)
- System sounds for pickup / hit / game over
- Live battery state and level in the HUD
- SpriteKit 60 fps rendering, SwiftUI host

**How it gets onto the phone** — no Mac, no Xcode download:
1. GitHub's macOS runner builds it (`xcodebuild`, unsigned).
2. Sideloadly on your Windows PC signs it with your Apple ID and installs it over USB.

---

## Step 1 — make a public repo

Go to <https://github.com/new>. Name: `gravitywell`. Visibility: **Public**
(public matters: it makes the build log readable, and there is nothing secret here).
Do not add a README or .gitignore — keep it empty.

## Step 2 — upload these files

On the empty repo page click **uploading an existing file**, then drag in:
- `Sources` folder (all three .swift files)
- `project.yml`
- `README.md`

Then click **Commit changes**.

The workflow file cannot be dragged reliably (the web uploader skips dot-folders).
So create it by hand: **Add file → Create new file**, type the path
`.github/workflows/build.yml` exactly, and paste the whole of `WORKFLOW.txt`.
Commit.

## Step 3 — let it build

Open the **Actions** tab. The `ios-build` job runs automatically (~3-5 minutes:
installs XcodeGen, generates the project, builds for iphoneos, zips the .ipa).
When it is green, open the run and download the artifact **GravityWell-ipa**.
Unzip it — you get `GravityWell.ipa`.

## Step 4 — sign and install with Sideloadly

1. Install Apple's iTunes from **apple.com/itunes** — not the Microsoft Store
   version. The Store build is the usual cause of "device not recognised".
2. Install Sideloadly from **sideloadly.io**.
3. Plug the iPhone in, unlock it, tap **Trust**.
4. Drag `GravityWell.ipa` into Sideloadly, put your Apple ID in the Apple account
   field, press **Start**. Your password goes to Apple, never to me.
5. On the iPhone: **Settings → General → VPN & Device Management** → trust your
   developer certificate. Then **Settings → Privacy & Security → Developer Mode**
   → on → restart the phone.

## Step 5 — play

Tilt to steer the orb. Tap anywhere to fire a pulse that shoves the red shards
away. Collect green motes (+10). Three hits and the field collapses; tap to
run again.

---

## If the build fails

Expected on a first attempt: this code has never been through a compiler
(there is no iOS SDK on the Linux box it was written on). Send me the failing
step's log lines — I read the Actions page directly and fix the source.

## Why not xtool on the Linux VM?

`xtool sdk install` requires a local `Xcode.xip` (~10-15 GB, Apple ID, browser)
to generate the Darwin SDK; there is no public prebuilt bundle. The macOS runner
does the same job without that download.
