# Force-SteamLink-OSC

A [ResoniteModLoader](https://github.com/resonite-modding-group/ResoniteModLoader) mod that
forces Resonite to open its **Steam Link OSC receiver** so you can get **Quest Pro eye/face
tracking into Resonite on Linux via WiVRn** — paired with [Edrakon](https://github.com/BlueCyro/Edrakon)
as the tracking source.

Resonite only opens that receiver (UDP 9000) when it detects a real Steam Link / Oculus
headset, which never happens under WiVRn — so the mod registers the driver itself. Full
explanation: **[docs/HOW-IT-WORKS.md](docs/HOW-IT-WORKS.md)**.

---

## Just want the mod file? 📦

You don't need the installer or any build tools. **Download the prebuilt DLL directly:**

➡️ **[`dist/ForceSteamLinkOSC.dll`](https://github.com/dalekcoffee/Force-SteamLink-OSC/raw/main/dist/ForceSteamLinkOSC.dll)** (right-click → *Save link as…*)

Drop it into your Resonite **`rml_mods/`** folder (needs
[ResoniteModLoader](https://github.com/resonite-modding-group/ResoniteModLoader), easiest via
[Resolute](https://github.com/Gawdl3y/resolute)). That's the whole mod — you'll still need a
tracking source streaming Steam Link-format OSC to port 9000 (e.g. **Edrakon**) for it to do
anything.

---

## Requirements

| Component | Notes |
|---|---|
| Linux | WiVRn/xrizer setup |
| [WiVRn](https://github.com/WiVRn/WiVRn) + [xrizer](https://github.com/Supreeeme/xrizer) | Working VR into Resonite already (the active OpenXR runtime must be WiVRn) |
| Quest Pro | with Eye + Face tracking enabled and permitted, and forwarded by WiVRn |
| Resonite | the `net10.0` build |
| [ResoniteModLoader](https://github.com/resonite-modding-group/ResoniteModLoader) | easiest via [Resolute](https://github.com/Gawdl3y/resolute) |
| .NET 10 SDK | needed only to build **Edrakon** (`dotnet-sdk-10.0`; it has no prebuilt releases). The **mod ships prebuilt**. |
| git, python3 | used by the installer; both ship with virtually every Linux desktop (no pip packages) |

> **Minimal footprint:** the only thing most users need to install is the .NET 10 SDK
> (unavoidable — Edrakon is built from source). `git` and `python3` are already present on
> essentially all desktop Linux. The installer adds **no** other tools.

---

## Quick start (recommended) — one-click installer

```bash
git clone https://github.com/dalekcoffee/Force-SteamLink-OSC
cd Force-SteamLink-OSC
./install.sh
```

On launch it asks you to pick a **mode** — **Detailed** (confirms every step/path) or
**Quick** (auto-accepts detected defaults, only asks when something's missing). It then:

1. Checks prerequisites — **WiVRn** (installed + active OpenXR runtime), .NET 10, git, python3, ResoniteModLoader.
2. Finds your Resonite install (confirms it).
3. Installs the prebuilt mod into `rml_mods/` — or, if you don't use Resolute/RML, points you to the mod file to install yourself.
4. **Asks for your consent**, then clones + builds **Edrakon** and **KoboldOSC** into a `Dependencies/` folder inside this repo (keep the repo in place — Edrakon runs from there).
5. Adds a WiVRn auto-start hook so Edrakon launches when the headset connects — **preserving** any command your WiVRn `application` already runs (e.g. `motoc`).

Every file it edits is backed up first, and re-running it is safe.
Flags: `--detailed`, `--quick`, `--yes`, `--help`. Log it with `./install.sh 2>&1 | tee install.log`.

> **Two things the installer can't do for you:**
> - **Set Resonite's Steam launch option** — add `-LoadAssembly Libraries/ResoniteModLoader.dll`
>   to Resonite → Properties → Launch Options, and make sure `-Screen` is **not** there.
> - **Install WiVRn/xrizer/ResoniteModLoader** — those are assumed already working.

After it finishes: **restart WiVRn**, connect the headset, and launch Resonite in VR.

---

## Documentation

- 📖 **[How it works](docs/HOW-IT-WORKS.md)** — what the mod patches and why.
- 🛠 **[Manual installation](docs/MANUAL-INSTALL.md)** — do every step by hand (no installer).
- ✅ **[Verifying & troubleshooting](docs/TROUBLESHOOTING.md)** — confirm it works, fix common issues.

---

## Updating

- **Mod:** re-run the installer, or just download the latest
  [`dist/ForceSteamLinkOSC.dll`](https://github.com/dalekcoffee/Force-SteamLink-OSC/raw/main/dist/ForceSteamLinkOSC.dll)
  into `rml_mods/`.
- **Edrakon/KoboldOSC:** re-running `./install.sh` pulls their latest source and rebuilds.

## Uninstalling

`./uninstall.sh` removes **only** this project's components. It **lists everything first and
asks once before doing anything**, runs without `sudo`, edits the WiVRn config surgically
(restoring your previous `application` value), and refuses to delete anything that isn't
actually the Edrakon/KoboldOSC folder.

## Credits
- **[Edrakon](https://github.com/BlueCyro/Edrakon)** and **[KoboldOSC](https://github.com/BlueCyro/KoboldOSC)**
  by **BlueCyro** (a.k.a. "Cyro") — a well-known developer in the Resonite community and author
  of several widely-used Resonite mods and tooling. This project depends on their work (the
  installer downloads/builds/runs it, with your consent); all credit for the tracking bridge
  goes to them.
- ResoniteModLoader, Resolute, WiVRn, xrizer by their respective authors.
- This mod (`ForceSteamLinkOSC`) and installer: the only original code is the small Harmony
  patch that makes Resonite open its Steam Link OSC receiver under WiVRn.
