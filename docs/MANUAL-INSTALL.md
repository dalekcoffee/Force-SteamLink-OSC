# Manual installation

Prefer the one-click installer? See the [README](../README.md#quick-start-recommended--one-click-installer).
These are the equivalent steps done by hand.

## 1. Prerequisites
- WiVRn + xrizer working (you can already enter Resonite in VR).
- ResoniteModLoader installed (via [Resolute](https://github.com/Gawdl3y/resolute), or manually),
  and Resonite's Steam launch options include `-LoadAssembly Libraries/ResoniteModLoader.dll`.
- `.NET 10 SDK` — only needed for **Edrakon** (step 3). The mod itself is prebuilt.
  (`git` and `python3` are already on essentially all desktop Linux.)

## 2. Install the mod (prebuilt — no build needed)
The mod ships as a ready-to-use DLL. Just copy it into your Resonite `rml_mods/` folder:
```bash
git clone https://github.com/dalekcoffee/Force-SteamLink-OSC
cd Force-SteamLink-OSC
cp dist/ForceSteamLinkOSC.dll \
    "$HOME/.local/share/Steam/steamapps/common/Resonite/rml_mods/"
```
<sub>Advanced / rebuild from source (optional, needs the SDK + ResoniteModLoader installed):
`dotnet build -c Release src/ForceSteamLinkOSC.csproj -p:ResonitePath="$HOME/.local/share/Steam/steamapps/common/Resonite/"` → output in `src/bin/Release/`.</sub>

## 3. Install & build Edrakon + KoboldOSC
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

> Edrakon and KoboldOSC are third-party projects by **BlueCyro** — see the README Credits.

## 4. Run Edrakon
**You must pass the port `9000`** — Edrakon defaults to 8000 otherwise:
```bash
cd Dependencies/Edrakon/bin/Release/net10.0
./Edrakon 9000            # or: dotnet Edrakon.dll 9000
```
Good output ends with `Opening sender to endpoint: 127.0.0.1:9000` and
`Starting Quest Pro face tracking bridge`. If it exits with *"Required extensions are
missing"*, enable Eye + Face tracking in the WiVRn dashboard and re-grant permissions on the
Quest Pro, then try again.

## 5. (Optional) Auto-start Edrakon when the headset connects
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

---

When you're done, verify everything with [TROUBLESHOOTING.md](TROUBLESHOOTING.md).
