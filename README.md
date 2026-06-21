# Force-SteamLink-OSC

A [ResoniteModLoader](https://github.com/resonite-modding-group/ResoniteModLoader) mod that
forces Resonite to open its **Steam Link OSC receiver** so you can get **Quest Pro eye/face
tracking into Resonite on Linux via WiVRn** — paired with [Edrakon](https://github.com/BlueCyro/Edrakon)
as the tracking source.

---

## Why this is needed

Resonite already knows how to receive eye/face tracking in the Steam Link OSC format (the
`SteamLinkOSC_Driver`, listening on UDP **9000**). But it only ever starts that receiver when
it thinks a **real Steam Link or Oculus** headset is connected. Internally the gate is:

```csharp
// FrooxEngine.VR_Manager.HandleHeadsetState
if (state.connectionType == HeadsetConnection.WirelessSteamLink
    || state.headsetModel.Contains("oculus", ...))
{
    Input.RegisterInputDriver(new SteamLinkOSC_Driver());
}
```

Under **WiVRn + xrizer**, your headset reports as a generic HMD (`connection=Wired`, no
`"oculus"` in the model), so that branch never runs, the receiver never binds 9000, and no
tracking can arrive.

**This mod registers `SteamLinkOSC_Driver` itself** — at the exact same point the stock code
would — so the receiver binds regardless of the detected headset. Then **Edrakon** reads the
Quest Pro's eye/face tracking from OpenXR and streams it to 9000 in the Steam Link format the
receiver expects.

```
Quest Pro ──WiVRn──> OpenXR ──> Edrakon ──OSC /sl/...──> 127.0.0.1:9000
                                                              │
                          ForceSteamLinkOSC mod opens this ───┘  ──> your avatar's face/eyes
```

---

## Just want the mod file? 📦

You don't need the installer or any build tools. **Download the prebuilt DLL directly:**

➡️ **[`dist/ForceSteamLinkOSC.dll`](https://github.com/dalekcoffee/Force-SteamLink-OSC/raw/main/dist/ForceSteamLinkOSC.dll)** (right-click → *Save link as…*)

Then drop it into your Resonite **`rml_mods/`** folder (you'll need
[ResoniteModLoader](https://github.com/resonite-modding-group/ResoniteModLoader) installed —
easiest via [Resolute](https://github.com/Gawdl3y/resolute)). That's the whole mod. You'll
still need a tracking source streaming Steam Link-format OSC to port 9000 (e.g. **Edrakon**,
set up below) for it to actually do anything.

---

## Requirements

| Component | Notes |
|---|---|
| Linux | WiVRn/xrizer setup |
| [WiVRn](https://github.com/WiVRn/WiVRn) + [xrizer](https://github.com/Supreeeme/xrizer) | Working VR into Resonite already (the active OpenXR runtime must be WiVRn) |
| Quest Pro | with Eye + Face tracking enabled and permitted, and forwarded by WiVRn |
| Resonite | the `net10.0` build |
| [ResoniteModLoader](https://github.com/resonite-modding-group/ResoniteModLoader) | easiest via [Resolute](https://github.com/Gawdl3y/resolute) |
| .NET 10 SDK | needed only to build **Edrakon** (`dotnet-sdk-10.0`; Edrakon has no prebuilt releases). The **mod ships prebuilt**, so it needs no SDK. |
| git, python3 | used by the installer to fetch the deps and edit the WiVRn config — both ship with virtually every Linux desktop (no pip packages, just python3's stdlib) |

> **Minimal footprint:** the only thing most users need to install is the .NET 10 SDK
> (unavoidable — Edrakon must be compiled from source). `git` and `python3` are already
> present on essentially all desktop Linux. The installer adds **no** other tools.

---

## Quick start (recommended) — one-click installer

```bash
git clone https://github.com/dalekcoffee/Force-SteamLink-OSC
cd Force-SteamLink-OSC
./install.sh
```

On launch it asks you to pick a **mode**:

- **Detailed** — confirms every step and every detected path (most control).
- **Quick** — shows every action and auto-accepts detected paths/defaults, only stopping to
  ask when something can't be auto-detected. The fast path for a known-good setup.

It then:

1. Checks prerequisites — **WiVRn** (installed + active OpenXR runtime), .NET 10, git, python3, ResoniteModLoader.
2. Finds your Resonite install (confirms it; asks if it can't detect it).
3. Installs the prebuilt mod into `rml_mods/` — or, if you don't use Resolute/RML, points you
   to the mod file so you can drop it in yourself.
4. **Asks for your consent**, then clones + builds **Edrakon** and **KoboldOSC** (third-party
   projects by **BlueCyro** — see Credits) into a `Dependencies/` folder inside this repo
   (keep the repo where it is afterwards — Edrakon runs from there).
5. Adds a WiVRn auto-start hook so Edrakon launches whenever the headset connects —
   **preserving** any command your WiVRn `application` field already runs (e.g. `motoc`).

Every file it edits is backed up first, and re-running it is safe (it updates and re-applies).

Flags: `--detailed`, `--quick`, `--yes` (fully unattended), `--help`. Tip: capture a log with
`./install.sh 2>&1 | tee install.log`. Remove everything with `./uninstall.sh`.

> **Two things the installer can't do for you** (and will tell you about):
> - **Set Resonite's Steam launch option.** Add `-LoadAssembly Libraries/ResoniteModLoader.dll`
>   to Resonite → Properties → Launch Options, and make sure `-Screen` is **not** there
>   (it forces desktop mode; the mod only arms in VR).
> - **Install WiVRn/xrizer/ResoniteModLoader.** Those are assumed already working.

After it finishes: **restart WiVRn**, connect the headset, and launch Resonite in VR.

---

## Manual installation

<details>
<summary>Click to expand the manual steps</summary>

### 1. Prerequisites
- WiVRn + xrizer working (you can already enter Resonite in VR).
- ResoniteModLoader installed (via Resolute, or manually + the launch option above).
- `.NET 10 SDK` — only needed for **Edrakon** (step 3). The mod itself is prebuilt.
  (`git` and `python3` are already on essentially all desktop Linux.)

### 2. Install the mod (prebuilt — no build needed)
The mod ships as a ready-to-use DLL. Just copy it into your Resonite `rml_mods/` folder:
```bash
git clone https://github.com/dalekcoffee/Force-SteamLink-OSC
cd Force-SteamLink-OSC
cp dist/ForceSteamLinkOSC.dll \
    "$HOME/.local/share/Steam/steamapps/common/Resonite/rml_mods/"
```
<sub>Advanced / rebuild from source (optional, needs the SDK + ResoniteModLoader installed):
`dotnet build -c Release src/ForceSteamLinkOSC.csproj -p:ResonitePath="$HOME/.local/share/Steam/steamapps/common/Resonite/"` → output in `src/bin/Release/`.</sub>

### 3. Install & build Edrakon + KoboldOSC
Edrakon depends on KoboldOSC and expects it as a **sibling** folder. From inside the cloned
`Force-SteamLink-OSC` repo:
```bash
mkdir -p Dependencies && cd Dependencies
git clone https://github.com/BlueCyro/KoboldOSC
git clone https://github.com/BlueCyro/Edrakon
dotnet build -c Release Edrakon/Edrakon.csproj
```
This produces the binary at (relative to the repo):
```
Dependencies/Edrakon/bin/Release/net10.0/Edrakon
```

### 4. Run Edrakon
**You must pass the port `9000`** — Edrakon defaults to 8000 otherwise:
```bash
cd Dependencies/Edrakon/bin/Release/net10.0
./Edrakon 9000            # or: dotnet Edrakon.dll 9000
```
Good output ends with `Opening sender to endpoint: 127.0.0.1:9000` and
`Starting Quest Pro face tracking bridge`. If it exits with *"Required extensions are
missing"*, enable Eye + Face tracking in the WiVRn dashboard and re-grant permissions on the
Quest Pro, then try again.

### 5. (Optional) Auto-start Edrakon when the headset connects
WiVRn runs the command in its config's `application` field when a headset connects and stops
it on disconnect. Put a hook script there. Create `~/.config/wivrn/on-headset-connect.sh`:
```bash
#!/usr/bin/env bash
# Use the ABSOLUTE path to where you cloned the repo (WiVRn launches this directly):
EDRAKON="/path/to/Force-SteamLink-OSC/Dependencies/Edrakon/bin/Release/net10.0/Edrakon"
OSC_PORT=9000
pkill -f "$EDRAKON" 2>/dev/null
# (optional) keep anything your 'application' used to run, e.g.:
# ( sleep 10 && "$HOME/.cargo/bin/motoc" continue ) &
for attempt in $(seq 1 20); do "$EDRAKON" "$OSC_PORT" && break; sleep 3; done
```
```bash
chmod +x ~/.config/wivrn/on-headset-connect.sh
```
Then set it in `~/.config/wivrn/config.json` (back the file up first):
```json
"application": ["/home/YOU/.config/wivrn/on-headset-connect.sh"]
```
Restart the WiVRn server for it to take effect.

</details>

---

## Verifying it works

In VR, with Edrakon running:
```bash
ss -uln | grep ':9000'                      # Resonite's receiver is bound (0.0.0.0:9000)
pgrep -af Edrakon                            # Edrakon is streaming
grep ForceSteamLinkOSC "$HOME/.local/share/Steam/steamapps/common/Resonite/Logs/"*.log | tail
```
The Resonite log should show:
```
ForceSteamLinkOSC: registered SteamLinkOSC_Driver (...)
Starting SteamLinkOSC_Driver OSC listener on on port 9000
Processing SteamLinkOSC_Driver OSC on on port 9000
```
Then your avatar's eyes/face should move (tracking activates once Edrakon's confidence values
cross 0.5, so make sure tracking is calibrated on your Quest Pro).

---

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| Nothing on 9000, no `registered SteamLinkOSC_Driver` in log | You're in **desktop mode**. Remove `-Screen` from launch options and enter VR — the mod only arms when a VR headset state is processed. |
| Edrakon exits: *"Required extensions are missing"* | WiVRn isn't forwarding face/eye tracking. Enable Eye + Face tracking in the WiVRn dashboard and grant permissions on the headset. |
| Receiver up but no face movement | Edrakon not running, or started without `9000` (it defaults to 8000). Check `pgrep -af Edrakon`. |
| Mod didn't load | Confirm `-LoadAssembly Libraries/ResoniteModLoader.dll` is in launch options and the DLL is in `rml_mods/`. |

> **Security note:** Resonite's stock receiver binds `0.0.0.0:9000` (all interfaces), so anyone
> on your LAN could send it OSC. This is stock Resonite behavior. If that matters to you,
> firewall UDP 9000 to loopback.

---

## Updating

- **Mod:** pull the repo and re-run the installer (or just download the latest
  [`dist/ForceSteamLinkOSC.dll`](https://github.com/dalekcoffee/Force-SteamLink-OSC/raw/main/dist/ForceSteamLinkOSC.dll)
  into `rml_mods/`).
- **Edrakon/KoboldOSC:** re-running `./install.sh` pulls their latest source, rebuilds them,
  and re-applies the WiVRn hook.

## Uninstalling

`./uninstall.sh` removes **only** this project's components. It **lists everything it will
remove and asks once before doing anything**, runs without `sudo`, edits the WiVRn config
surgically (restoring your previous `application` value), and refuses to delete anything that
isn't actually the Edrakon/KoboldOSC folder.

## Credits
- **[Edrakon](https://github.com/BlueCyro/Edrakon)** and **[KoboldOSC](https://github.com/BlueCyro/KoboldOSC)**
  by **BlueCyro** (a.k.a. "Cyro") — a well-known developer in the Resonite community and author
  of several widely-used Resonite mods and tooling. This project depends on their work; the
  installer downloads, builds and runs it (and asks for your consent before doing so). All
  credit for the tracking bridge itself goes to them.
- ResoniteModLoader, Resolute, WiVRn, xrizer by their respective authors.
- This mod (`ForceSteamLinkOSC`) and the installer: the only original code here is the small
  Harmony patch that makes Resonite open its Steam Link OSC receiver under WiVRn.
