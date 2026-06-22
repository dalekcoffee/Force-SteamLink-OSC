#!/usr/bin/env bash
#
# Force-SteamLink-OSC — one-click installer
# =========================================
# Sets up Quest Pro eye/face tracking into Resonite on Linux/WiVRn:
#   1. Builds & installs the ForceSteamLinkOSC ResoniteModLoader mod (opens Resonite's
#      Steam Link OSC receiver on UDP 9000, which it otherwise never does under WiVRn).
#   2. Clones & builds Edrakon + KoboldOSC (reads Quest Pro tracking from OpenXR and
#      streams it as Steam Link-format OSC).
#   3. Wires Edrakon to auto-start when your headset connects, via the WiVRn config.
#
# This script is intentionally VERY verbose: it explains every step. In 'detailed' mode it
# confirms before each change; in 'quick' mode it auto-accepts detected defaults but STILL
# asks before downloading third-party code. Every file it edits is backed up first.
#
# Re-running it is safe (idempotent): it updates clones, rebuilds, and re-applies config.
#
# Usage:
#   ./install.sh              # pick a mode interactively (recommended)
#   ./install.sh --detailed   # confirm every step and every detected path
#   ./install.sh --quick      # show actions, auto-accept detected defaults, ask only if needed
#   ./install.sh --yes        # fully unattended (use defaults even if empty; for scripting)
#   ./install.sh --help
#
set -euo pipefail

# ---------------------------------------------------------------------------------------
# Pretty output helpers
# ---------------------------------------------------------------------------------------
if [[ -t 1 ]]; then
    BOLD=$'\e[1m'; DIM=$'\e[2m'; RED=$'\e[31m'; GRN=$'\e[32m'; YLW=$'\e[33m'; BLU=$'\e[34m'; CYN=$'\e[36m'; RST=$'\e[0m'
else
    BOLD=""; DIM=""; RED=""; GRN=""; YLW=""; BLU=""; CYN=""; RST=""
fi
step()  { echo; echo "${BOLD}${BLU}==> $*${RST}"; }
info()  { echo "    $*"; }
good()  { echo "    ${GRN}✓ $*${RST}"; }
warn()  { echo "    ${YLW}! $*${RST}"; }
err()   { echo "    ${RED}✗ $*${RST}" >&2; }
die()   { echo; err "$*"; echo "    ${RED}Aborting. Nothing further was changed.${RST}" >&2; exit 1; }

# Quieter, more predictable dotnet output.
export DOTNET_NOLOGO=1 DOTNET_CLI_TELEMETRY_OPTOUT=1

# Install modes:
#   detailed - confirm every step and every detected path (most control)
#   quick    - show every action, auto-accept confirmations and detected defaults,
#              but still prompt for anything that couldn't be auto-detected
#   yes      - fully unattended: never prompt, use defaults even if empty (for scripting)
MODE=""
for a in "$@"; do
    case "$a" in
        --detailed)  MODE="detailed" ;;
        --quick)     MODE="quick" ;;
        --yes|-y)    MODE="yes" ;;
        --help|-h)
            sed -n '2,24p' "$0" | sed 's/^# \{0,1\}//'
            exit 0 ;;
        *) die "Unknown argument: $a (try --help)" ;;
    esac
done

# confirm "Question?"   -> returns 0 (yes) automatically in quick/yes modes
confirm() {
    local q="$1" ans
    [[ "$MODE" == quick || "$MODE" == yes ]] && return 0
    read -r -p "    ${CYN}${q}${RST} [y/N]: " ans || true
    [[ "$ans" =~ ^[Yy] ]]
}
# confirm_yes "Question?"  -> like confirm, but defaults to YES (Enter = accept).
# Use when confirming something we already detected and expect to be right.
confirm_yes() {
    local q="$1" ans
    [[ "$MODE" == quick || "$MODE" == yes ]] && return 0
    read -r -p "    ${CYN}${q}${RST} [Y/n]: " ans || true
    [[ ! "$ans" =~ ^[Nn] ]]
}
# confirm_trust "Question?"  -> like confirm, but ALWAYS prompts except in fully-unattended
# --yes mode. Used for trust decisions (downloading + running third-party code), so 'quick'
# mode does not silently auto-accept them.
confirm_trust() {
    local q="$1" ans
    [[ "$MODE" == yes ]] && return 0
    if [[ ! -t 0 ]]; then
        warn "Not running interactively, so I can't ask for download consent."
        info "Re-run with ${BOLD}--yes${RST} to accept downloading/building third-party code unattended."
        return 1
    fi
    read -r -p "    ${CYN}${q}${RST} [y/N]: " ans || true
    [[ "$ans" =~ ^[Yy] ]]
}
# ask "Question?" "default"  -> echoes answer.
#   yes  : always returns the default (even if empty)
#   quick: returns the default WITHOUT prompting *if* there is one; prompts when default is empty
#   detailed: always prompts (default pre-filled)
ask() {
    local q="$1" def="${2:-}" ans
    [[ "$MODE" == yes ]] && { echo "$def"; return; }
    if [[ "$MODE" == quick && -n "$def" ]]; then
        echo "${DIM}    ${q}: ${def}${RST}" >&2   # show what we auto-picked
        echo "$def"; return
    fi
    if [[ -n "$def" ]]; then read -r -p "    ${CYN}${q}${RST} [${def}]: " ans || true; echo "${ans:-$def}"
    else read -r -p "    ${CYN}${q}${RST}: " ans || true; echo "$ans"; fi
}

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Friendly message if an unexpected command fails under 'set -e'.
trap 'echo; err "Unexpected failure (line $LINENO). The WiVRn config (and any pre-existing hook) were backed up before editing — look for *.bak.* next to them; other steps only add files."; exit 1' ERR

# ---------------------------------------------------------------------------------------
echo "${BOLD}${CYN}"
echo "  ┌─────────────────────────────────────────────────────────┐"
echo "  │   Force-SteamLink-OSC  —  Quest Pro face/eye → Resonite   │"
echo "  │   (Linux · WiVRn · xrizer · ResoniteModLoader)            │"
echo "  └─────────────────────────────────────────────────────────┘"
echo "${RST}"
cat <<EOF
    This installer will, with your confirmation:
      • verify prerequisites (Linux, .NET 10 SDK, git, python3, WiVRn, ResoniteModLoader)
      • install the ForceSteamLinkOSC mod (prebuilt) into Resonite's rml_mods/
        (or, if you don't use Resolute/RML, point you to the mod file to install yourself)
      • clone + build Edrakon and KoboldOSC (downloaded only with your consent)
      • add an auto-start hook to your WiVRn config (your existing one is preserved)

    It backs up every file it touches.
EOF

# Choose a mode if one wasn't given on the command line.
if [[ -z "$MODE" ]]; then
    if [[ ! -t 0 ]]; then
        MODE="quick"   # no terminal to prompt on
    else
        echo
        info "${BOLD}Choose an install mode:${RST}"
        info "  ${BOLD}1) Detailed${RST} — confirm every step and every detected path (most control)"
        info "  ${BOLD}2) Quick${RST}    — show every action, auto-accept detected defaults, only ask if something's missing"
        sel="$(ask "Mode (1=detailed, 2=quick)" "1")"
        case "$sel" in
            2|q|quick)    MODE="quick" ;;
            *)            MODE="detailed" ;;
        esac
    fi
fi
good "Install mode: ${BOLD}${MODE}${RST}"

# In detailed mode, get an explicit go-ahead. In quick/yes the mode choice IS the go-ahead.
if [[ "$MODE" == detailed ]]; then
    confirm "Proceed?" || die "Cancelled by user."
fi

# ---------------------------------------------------------------------------------------
step "Step 1 / 6 — Checking prerequisites"
# ---------------------------------------------------------------------------------------
[[ "$(uname -s)" == "Linux" ]] || die "This setup is Linux-only (WiVRn/xrizer)."
good "Running on Linux."

detect_pkg_install_hint() {
    if   command -v dnf     >/dev/null; then echo "sudo dnf install $1"
    elif command -v apt     >/dev/null; then echo "sudo apt install $1"
    elif command -v pacman  >/dev/null; then echo "sudo pacman -S $1"
    elif command -v zypper  >/dev/null; then echo "sudo zypper install $1"
    else echo "(install '$1' with your package manager)"; fi
}

need_cmd() {
    local cmd="$1" pkg="${2:-$1}"
    if command -v "$cmd" >/dev/null; then good "Found '$cmd'."; return 0; fi
    err "Missing required command: '$cmd'"
    info "Install it with:  ${BOLD}$(detect_pkg_install_hint "$pkg")${RST}"
    return 1
}

MISSING=0
need_cmd git     git        || MISSING=1
need_cmd python3 python3    || MISSING=1   # stdlib json only — no pip packages

# .NET 10 SDK (needed to build Edrakon, KoboldOSC and the mod)
if command -v dotnet >/dev/null && dotnet --list-sdks 2>/dev/null | grep -qE '^10\.'; then
    good ".NET SDK 10 present ($(dotnet --list-sdks | grep -E '^10\.' | head -1 | awk '{print $1}'))."
else
    err "A .NET 10 SDK is required to build Edrakon (it has no prebuilt releases)."
    info "Fedora:  ${BOLD}sudo dnf install dotnet-sdk-10.0${RST}"
    info "Others:  https://dotnet.microsoft.com/download/dotnet/10.0"
    info "(The mod itself ships prebuilt and needs no SDK — only Edrakon does.)"
    MISSING=1
fi
[[ "$MISSING" == 0 ]] || die "Install the missing prerequisites above and re-run."

# WiVRn must be installed — it's the runtime that streams the Quest Pro to the PC, and
# Edrakon reads tracking from it. We don't install it (that's its own setup), only verify.
step "Checking WiVRn"
WIVRN_FOUND=0
if command -v wivrn-server >/dev/null; then
    good "WiVRn server found (system): $(command -v wivrn-server)"; WIVRN_FOUND=1
elif command -v flatpak >/dev/null && flatpak info io.github.wivrn.wivrn >/dev/null 2>&1; then
    good "WiVRn found (Flatpak: io.github.wivrn.wivrn)."; WIVRN_FOUND=1
elif pgrep -x wivrn-server >/dev/null; then
    good "WiVRn server is currently running."; WIVRN_FOUND=1
fi
if [[ "$WIVRN_FOUND" == 0 ]]; then
    err "WiVRn does not appear to be installed."
    info "WiVRn streams your Quest Pro to the PC and provides the OpenXR tracking Edrakon reads."
    info "Install it first:  ${BOLD}https://github.com/WiVRn/WiVRn${RST}"
    info "  (Flatpak:  ${BOLD}flatpak install flathub io.github.wivrn.wivrn${RST})"
    confirm "Continue anyway (only if you know WiVRn is installed in a way I can't detect)?" \
        || die "WiVRn is required. Install it and re-run."
fi

# Edrakon needs WiVRn to be the ACTIVE OpenXR runtime, or it won't see the headset.
ACTIVE_RT="$HOME/.config/openxr/1/active_runtime.json"
if [[ -f "$ACTIVE_RT" ]] && grep -qi 'wivrn' "$ACTIVE_RT"; then
    good "Active OpenXR runtime is WiVRn."
elif [[ -n "${XR_RUNTIME_JSON:-}" ]] && grep -qi 'wivrn' "${XR_RUNTIME_JSON:-/nonexistent}" 2>/dev/null; then
    good "Active OpenXR runtime is WiVRn (via \$XR_RUNTIME_JSON)."
else
    warn "WiVRn doesn't look like your active OpenXR runtime (checked $ACTIVE_RT)."
    warn "Edrakon needs WiVRn selected as the active OpenXR runtime to read tracking."
    warn "Select WiVRn in its dashboard, or set it active, before relying on auto-start."
fi

# ---------------------------------------------------------------------------------------
step "Step 2 / 6 — Locating your Resonite install"
# ---------------------------------------------------------------------------------------
RESONITE=""
declare -a CANDS=(
    "$HOME/.local/share/Steam/steamapps/common/Resonite"
    "$HOME/.steam/steam/steamapps/common/Resonite"
    "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam/steamapps/common/Resonite"
)
# Read Steam's library list so installs on other drives are found too.
for vdf in \
    "$HOME/.local/share/Steam/steamapps/libraryfolders.vdf" \
    "$HOME/.steam/steam/steamapps/libraryfolders.vdf" \
    "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam/steamapps/libraryfolders.vdf" ; do
    [[ -f "$vdf" ]] || continue
    while IFS= read -r p; do
        [[ -n "$p" ]] && CANDS+=("$p/steamapps/common/Resonite")
    done < <(grep -oE '"path"[[:space:]]+"[^"]+"' "$vdf" | sed -E 's/.*"path"[[:space:]]+"([^"]+)".*/\1/')
done
CANDS+=( /mnt/*/SteamLibrary/steamapps/common/Resonite /run/media/*/*/steamapps/common/Resonite )
for c in "${CANDS[@]}"; do
    [[ -f "$c/FrooxEngine.dll" ]] && { RESONITE="$c"; break; }
done
if [[ -n "$RESONITE" ]]; then
    good "Detected: $RESONITE"
    confirm_yes "Is this your Resonite install folder?" || RESONITE=""
else
    warn "Could not auto-detect Resonite."
fi
[[ -z "$RESONITE" ]] && RESONITE="$(ask "Enter the full path to your Resonite install folder" "")"
[[ -f "$RESONITE/FrooxEngine.dll" ]] || die "No FrooxEngine.dll in '$RESONITE' — that isn't a Resonite install."
RESONITE="${RESONITE%/}"
good "Using Resonite at: $RESONITE"

# ---------------------------------------------------------------------------------------
step "Step 3 / 6 — Installing the ForceSteamLinkOSC mod"
# ---------------------------------------------------------------------------------------
# The mod ships prebuilt (the usual way RML mods are distributed), so installing it needs
# no build step or SDK. Advanced users can rebuild from ./src — see the README.
MOD_DLL="$SCRIPT_DIR/dist/ForceSteamLinkOSC.dll"
[[ -f "$MOD_DLL" ]] || die "Prebuilt mod missing at $MOD_DLL (run this from the cloned repo)."

# Is ResoniteModLoader actually present in this Resonite install?
if [[ -f "$RESONITE/Libraries/ResoniteModLoader.dll" && -f "$RESONITE/rml_libs/0Harmony.dll" ]]; then
    good "ResoniteModLoader detected."
    mkdir -p "$RESONITE/rml_mods"
    cp -f "$MOD_DLL" "$RESONITE/rml_mods/ForceSteamLinkOSC.dll"
    good "Installed mod → $RESONITE/rml_mods/ForceSteamLinkOSC.dll"
else
    warn "ResoniteModLoader isn't installed in this Resonite — not auto-installing the mod."
    if command -v resolute >/dev/null || [[ -d "$HOME/.local/share/dev.gawdl3y.resolute" ]]; then
        info "You have ${BOLD}Resolute${RST}: install 'ResoniteModLoader' in it, then re-run this installer"
        info "(or copy the mod in manually, below)."
    else
        info "Install ResoniteModLoader first — easiest via Resolute: ${CYN}https://github.com/Gawdl3y/resolute${RST}"
        info "and add ${BOLD}-LoadAssembly Libraries/ResoniteModLoader.dll${RST} to Resonite's Steam launch options."
    fi
    info "${BOLD}The mod file to install manually is here:${RST}"
    info "    ${CYN}$MOD_DLL${RST}"
    info "Drop it into your Resonite ${BOLD}rml_mods/${RST} folder once ResoniteModLoader is set up."
    if confirm "Copy it into $RESONITE/rml_mods/ now anyway (loads once RML is installed)?"; then
        mkdir -p "$RESONITE/rml_mods"
        cp -f "$MOD_DLL" "$RESONITE/rml_mods/ForceSteamLinkOSC.dll"
        good "Copied mod → $RESONITE/rml_mods/ForceSteamLinkOSC.dll"
    else
        warn "Skipped. Grab the mod from $MOD_DLL when ready."
    fi
fi

# ---------------------------------------------------------------------------------------
step "Step 4 / 6 — Installing Edrakon + KoboldOSC (the tracking source)"
# ---------------------------------------------------------------------------------------
cat <<EOF
    Edrakon reads Quest Pro eye/face tracking from OpenXR and streams it as Steam Link
    OSC. It depends on KoboldOSC, which must sit next to it.

    ${BOLD}These are third-party, open-source projects by BlueCyro (a.k.a. "Cyro")${RST} — a
    well-known developer in the Resonite community, author of several widely-used Resonite
    mods and tooling. This installer will ${BOLD}download${RST} their source from GitHub,
    ${BOLD}build${RST} it locally, and ${BOLD}run${RST} it (incl. auto-starting it on headset connect):
        ${CYN}https://github.com/BlueCyro/Edrakon${RST}
        ${CYN}https://github.com/BlueCyro/KoboldOSC${RST}
    You are running code from these repositories — feel free to review them first. Nothing
    is installed system-wide; everything lands under a 'Dependencies' folder in this repo:
        $SCRIPT_DIR/Dependencies/{Edrakon,KoboldOSC}
    NOTE: Edrakon runs from here, so keep this repo folder in place after installing
    (the auto-start hook points at its absolute path).
EOF
confirm_trust "Download, build and run Edrakon + KoboldOSC from the URLs above?" \
    || die "Declined — no third-party code was downloaded. (Re-run when ready.)"
BASE_DEFAULT="$SCRIPT_DIR/Dependencies"
if confirm_yes "Install Edrakon + KoboldOSC into $BASE_DEFAULT?"; then
    BASE="$BASE_DEFAULT"
else
    BASE="$(ask "Enter the folder to install Edrakon + KoboldOSC into" "$BASE_DEFAULT")"
fi
BASE="${BASE%/}"
mkdir -p "$BASE"

clone_or_update() {
    local url="$1" dir="$2" name; name="$(basename "$dir")"
    if [[ -d "$dir/.git" ]]; then
        info "Updating $name (git pull) ..."
        git -C "$dir" pull --ff-only 2>&1 | sed 's/^/      /' \
            || warn "Could not fast-forward $name; using the existing checkout."
    elif [[ -e "$dir" ]]; then
        # Folder exists but isn't a git repo — don't risk clobbering unknown contents.
        die "$dir already exists but is not a git checkout. Move/remove it, or choose another folder, then re-run."
    else
        info "Cloning $name from $url ..."
        git clone --depth 1 "$url" "$dir" 2>&1 | sed 's/^/      /' \
            || die "Failed to clone $name from $url (network problem, or the repo moved?)."
    fi
}
clone_or_update "https://github.com/BlueCyro/KoboldOSC" "$BASE/KoboldOSC"
clone_or_update "https://github.com/BlueCyro/Edrakon"   "$BASE/Edrakon"

info "Building Edrakon (this also builds KoboldOSC via project reference)..."
dotnet build -c Release "$BASE/Edrakon/Edrakon.csproj" | sed 's/^/      /' \
    || die "Edrakon build failed (see output above)."
EDRAKON_BIN="$BASE/Edrakon/bin/Release/net10.0/Edrakon"
[[ -x "$EDRAKON_BIN" ]] || die "Edrakon built but binary not found at $EDRAKON_BIN"
good "Built Edrakon → $EDRAKON_BIN"

if confirm_yes "Use the default OSC port 9000 (the Steam Link default)?"; then
    OSC_PORT="9000"
else
    OSC_PORT="$(ask "Enter the OSC port Resonite listens on" "9000")"
fi
# Resonite's SteamLinkSettings.OSC_Port only offers 9000 (Direct) or 9015 (Alt). Any other
# value won't be received unless that in-game setting matches — which it can't for arbitrary
# ports. Warn so the user isn't left wondering why nothing arrives.
if [[ "$OSC_PORT" != "9000" && "$OSC_PORT" != "9015" ]]; then
    warn "Resonite can only listen on 9000 or 9015 (the SteamLinkSettings options)."
    warn "Port '$OSC_PORT' won't be received unless you change it in-game — and only 9000/9015 exist."
    if [[ "$MODE" == detailed ]]; then
        OSC_PORT="$(ask "Use 9000 instead? (enter a port)" "9000")"
    else
        warn "Continuing with $OSC_PORT as requested."
    fi
fi
if [[ "$OSC_PORT" == "9015" ]]; then
    warn "Using 9015: in Resonite, set Settings → Devices → Steam Link OSC port to 'Alt 9015'"
    warn "(it defaults to 9000), or tracking won't be received."
fi

# ---------------------------------------------------------------------------------------
step "Step 5 / 6 — Auto-start Edrakon when the headset connects (WiVRn)"
# ---------------------------------------------------------------------------------------
# Find the WiVRn config the running server uses (system vs flatpak), then confirm it.
WIVRN_CFG_DETECTED=""
for c in \
    "$HOME/.config/wivrn/config.json" \
    "$HOME/.var/app/io.github.wivrn.wivrn/config/wivrn/config.json" ; do
    [[ -f "$c" ]] && { WIVRN_CFG_DETECTED="$c"; break; }
done
if [[ -n "$WIVRN_CFG_DETECTED" ]]; then
    good "Detected WiVRn config: $WIVRN_CFG_DETECTED"
    if confirm_yes "Use this WiVRn config for auto-start?"; then
        WIVRN_CFG="$WIVRN_CFG_DETECTED"
    else
        WIVRN_CFG="$(ask "Enter the WiVRn config.json path (blank to skip auto-start)" "")"
    fi
else
    warn "No WiVRn config.json found. Is WiVRn installed/run at least once?"
    WIVRN_CFG="$(ask "Enter the WiVRn config.json path (blank to skip auto-start)" "")"
fi

if [[ -z "$WIVRN_CFG" || ! -f "$WIVRN_CFG" ]]; then
    warn "Skipping WiVRn auto-start. You can run Edrakon manually instead:"
    info "    $EDRAKON_BIN $OSC_PORT"
else
    good "Using WiVRn config: $WIVRN_CFG"
    WIVRN_DIR="$(dirname "$WIVRN_CFG")"
    HOOK="$WIVRN_DIR/on-headset-connect.sh"
    PRIOR_FILE="$WIVRN_DIR/.force-steamlink-osc.prior-application.json"

    # Determine the "prior" application command to preserve (e.g. your motoc step), as a
    # ready-to-embed, shell-quoted argv string. On a fresh install we read it from the
    # current config; on re-runs we read the saved sidecar so we don't lose it after we've
    # already taken over the 'application' field.
    CUR_APP0="$(python3 - "$WIVRN_CFG" <<'PY'
import json, sys
try:
    app = json.load(open(sys.argv[1])).get("application") or []
    print(app[0] if isinstance(app, list) and app else "")
except Exception:
    print("")
PY
)"
    if [[ "$CUR_APP0" == "$HOOK" ]]; then
        info "WiVRn already points at our hook; preserving previously-saved prior command."
        PRIOR_ARGV_SH="$(cat "$PRIOR_FILE" 2>/dev/null || echo "")"
    else
        PRIOR_ARGV_SH="$(python3 - "$WIVRN_CFG" <<'PY'
import json, sys, shlex
try:
    app = json.load(open(sys.argv[1])).get("application") or []
    print(" ".join(shlex.quote(str(x)) for x in app) if isinstance(app, list) else "")
except Exception:
    print("")
PY
)"
        printf '%s\n' "$PRIOR_ARGV_SH" > "$PRIOR_FILE"
    fi
    if [[ -n "$PRIOR_ARGV_SH" ]]; then
        info "Preserving your existing on-connect command:"
        echo "      ${DIM}${PRIOR_ARGV_SH}${RST}"
    fi

    # If a hook already exists that we DIDN'T generate, back it up before overwriting.
    if [[ -f "$HOOK" ]] && ! grep -q "Generated by Force-SteamLink-OSC" "$HOOK" 2>/dev/null; then
        HOOK_BAK="$HOOK.bak.$(date +%Y%m%d-%H%M%S)"
        cp "$HOOK" "$HOOK_BAK"
        warn "An existing (non-ours) $HOOK was backed up to $HOOK_BAK"
    fi

    info "Writing hook script → $HOOK"
    cat > "$HOOK" <<EOF
#!/usr/bin/env bash
# Generated by Force-SteamLink-OSC installer. Run by WiVRn when the headset connects;
# WiVRn stops it on disconnect. Re-run the installer to regenerate.
EDRAKON="$EDRAKON_BIN"
OSC_PORT="$OSC_PORT"
PRIOR_APP=( $PRIOR_ARGV_SH )

# Don't stack instances across reconnects.
pkill -f "\$EDRAKON" 2>/dev/null

# Preserve whatever your WiVRn 'application' used to run (e.g. motoc), in the background.
if [[ \${#PRIOR_APP[@]} -gt 0 ]]; then
    ( "\${PRIOR_APP[@]}" ) &
fi

# Stream Quest Pro eye/face tracking to Resonite's Steam Link OSC port. Bounded retry:
# the face/eye OpenXR extensions may not be ready the instant the headset connects.
for attempt in \$(seq 1 20); do
    "\$EDRAKON" "\$OSC_PORT" && break
    sleep 3
done
EOF
    chmod +x "$HOOK"
    bash -n "$HOOK" || die "Generated hook failed syntax check."
    good "Hook script written and validated."

    # Back up config, then point 'application' at our hook (rewritten with python3).
    BACKUP="$WIVRN_CFG.bak.$(date +%Y%m%d-%H%M%S)"
    cp "$WIVRN_CFG" "$BACKUP"
    good "Backed up config → $BACKUP"
    # Rewrite only the 'application' field, preserving every other key. Writing to a temp
    # first means a parse/write error can't leave a half-written config.
    TMP="$(mktemp)"
    if python3 - "$WIVRN_CFG" "$HOOK" "$TMP" <<'PY'
import json, sys
src, hook, dst = sys.argv[1], sys.argv[2], sys.argv[3]
cfg = json.load(open(src))
cfg["application"] = [hook]
with open(dst, "w") as f:
    json.dump(cfg, f, indent=2)
    f.write("\n")
PY
    then
        mv "$TMP" "$WIVRN_CFG"
        good "WiVRn 'application' now launches the auto-start hook."
    else
        rm -f "$TMP"
        die "Failed to update WiVRn config (restore from $BACKUP if needed)."
    fi
fi

# ---------------------------------------------------------------------------------------
step "Step 6 / 6 — Done. Final checklist"
# ---------------------------------------------------------------------------------------
cat <<EOF
    ${GRN}${BOLD}Installation complete.${RST}

    Installed:
      • Mod:      $RESONITE/rml_mods/ForceSteamLinkOSC.dll
      • Edrakon:  $EDRAKON_BIN
                  ${YLW}(keep this repo folder in place — the auto-start hook runs Edrakon from here)${RST}
EOF
[[ -n "${HOOK:-}" ]] && echo "      • Hook:     $HOOK  (via $WIVRN_CFG)"
cat <<EOF

    To use it:
      1. ${BOLD}Restart the WiVRn server${RST} so it picks up the new config
         (disconnect the headset, restart WiVRn, reconnect).
      2. Make sure Resonite's Steam launch options include:
            ${BOLD}-LoadAssembly Libraries/ResoniteModLoader.dll${RST}
         and do NOT include ${BOLD}-Screen${RST} (that forces desktop mode; the mod only
         arms in VR).
      3. Connect the headset (Edrakon auto-starts) and launch Resonite ${BOLD}in VR${RST}.
      4. Enable Eye + Face tracking in the WiVRn dashboard and grant tracking
         permissions on the Quest Pro.

    Verify it's working:
        ${DIM}ss -uln | grep ':$OSC_PORT'${RST}                 # Resonite's receiver is bound
        ${DIM}pgrep -af Edrakon${RST}                       # Edrakon is streaming
        ${DIM}grep ForceSteamLinkOSC "$RESONITE/Logs/"*.log | tail${RST}

    Uninstall any time with:  ${BOLD}./uninstall.sh${RST}
EOF
