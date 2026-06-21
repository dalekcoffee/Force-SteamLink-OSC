# Just want the mod file? 📦

You don't need the installer or any build tools. **Download the prebuilt DLL directly:**

➡️ **[`dist/ForceSteamLinkOSC.dll`](https://github.com/dalekcoffee/Force-SteamLink-OSC/raw/main/dist/ForceSteamLinkOSC.dll)** (right-click → *Save link as…*)

Then drop it into your Resonite **`rml_mods/`** folder. You'll need
[ResoniteModLoader](https://github.com/resonite-modding-group/ResoniteModLoader) installed —
easiest via [Resolute](https://github.com/Gawdl3y/resolute) — and Resonite's Steam launch
options must include `-LoadAssembly Libraries/ResoniteModLoader.dll`.

That's the whole mod. On its own it just opens Resonite's Steam Link OSC receiver on port
9000 — you still need a tracking source streaming Steam Link-format OSC there (e.g.
**Edrakon**) for anything to actually move. See the
[README](../README.md) for the full setup, or [MANUAL-INSTALL.md](MANUAL-INSTALL.md) to set
up Edrakon by hand.
