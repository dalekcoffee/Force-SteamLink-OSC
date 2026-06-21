#!/usr/bin/env bash
#
# Force-SteamLink-OSC — uninstaller
# Removes the mod, restores the WiVRn config, and (optionally) deletes the Edrakon clone.
# It does NOT touch ResoniteModLoader or WiVRn themselves.
#
set -euo pipefail

if [[ -t 1 ]]; then BOLD=$'\e[1m'; GRN=$'\e[32m'; YLW=$'\e[33m'; CYN=$'\e[36m'; RST=$'\e[0m'; else BOLD=""; GRN=""; YLW=""; CYN=""; RST=""; fi
step() { echo; echo "${BOLD}==> $*${RST}"; }
good() { echo "    ${GRN}✓ $*${RST}"; }
warn() { echo "    ${YLW}! $*${RST}"; }
ask()  { local q="$1" def="${2:-}" a; read -r -p "    ${CYN}${q}${RST} [${def}]: " a || true; echo "${a:-$def}"; }
confirm() { local a; read -r -p "    ${CYN}$1${RST} [y/N]: " a || true; [[ "$a" =~ ^[Yy] ]]; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

step "Remove the ForceSteamLinkOSC mod"
RESONITE="$(ask "Resonite install folder" "$HOME/.local/share/Steam/steamapps/common/Resonite")"
RESONITE="${RESONITE%/}"
if [[ -f "$RESONITE/rml_mods/ForceSteamLinkOSC.dll" ]]; then
    rm -f "$RESONITE/rml_mods/ForceSteamLinkOSC.dll"
    good "Deleted $RESONITE/rml_mods/ForceSteamLinkOSC.dll"
else
    warn "Mod not found in $RESONITE/rml_mods (already removed?)."
fi

step "Restore the WiVRn config"
WIVRN_CFG=""
for c in "$HOME/.config/wivrn/config.json" "$HOME/.var/app/io.github.wivrn.wivrn/config/wivrn/config.json"; do
    [[ -f "$c" ]] && { WIVRN_CFG="$c"; break; }
done
WIVRN_CFG="$(ask "WiVRn config.json" "$WIVRN_CFG")"
if [[ -f "$WIVRN_CFG" ]]; then
    LATEST_BAK="$(ls -t "$WIVRN_CFG".bak.* 2>/dev/null | head -1 || true)"
    if [[ -n "$LATEST_BAK" ]] && confirm "Restore most recent backup ($LATEST_BAK)?"; then
        cp "$LATEST_BAK" "$WIVRN_CFG"
        good "Restored config from $LATEST_BAK"
    else
        warn "Left config as-is. Edit the 'application' field manually if needed."
    fi
    HOOK="$(dirname "$WIVRN_CFG")/on-headset-connect.sh"
    [[ -f "$HOOK" ]] && confirm "Delete hook script $HOOK?" && rm -f "$HOOK" && good "Deleted hook."
    rm -f "$(dirname "$WIVRN_CFG")/.force-steamlink-osc.prior-application.json"
else
    warn "No WiVRn config found; skipping."
fi

step "Stop any running Edrakon"
if pgrep -af 'Edrakon' | grep -qv -e 'grep' -e 'ark '; then
    pkill -f '/Edrakon/bin/Release/.*/Edrakon' 2>/dev/null || true
    pkill -f 'Edrakon.dll' 2>/dev/null || true
    good "Asked any running Edrakon to stop."
else
    good "No running Edrakon found."
fi

step "Edrakon / KoboldOSC clone"
BASE="$(ask "Folder they were installed into (blank to keep)" "$SCRIPT_DIR/Dependencies")"
if [[ -n "$BASE" && -d "$BASE" ]] && confirm "Delete $BASE (Edrakon + KoboldOSC)?"; then
    rm -rf "$BASE"
    good "Deleted $BASE"
else
    warn "Left Edrakon/KoboldOSC in place."
fi

echo; good "Uninstall complete. Restart WiVRn to drop the auto-start hook."
