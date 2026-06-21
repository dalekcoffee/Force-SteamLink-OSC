# Verifying & troubleshooting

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
