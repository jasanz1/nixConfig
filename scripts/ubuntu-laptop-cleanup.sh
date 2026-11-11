#!/usr/bin/env bash
# ubuntu-laptop-cleanup.sh - remove pre-Nix copies of tools now provided by
# home-manager on the Ubuntu laptop. Run in a real terminal (needs sudo).
#
#   scripts/ubuntu-laptop-cleanup.sh            # interactive, asks per step
#   scripts/ubuntu-laptop-cleanup.sh --yes      # no prompts
#   scripts/ubuntu-laptop-cleanup.sh --dry-run  # show what would happen
#
# Every removal is skipped unless the Nix replacement is present in
# ~/.nix-profile/bin. Only the packages listed below are touched.
set -euo pipefail

YES=0 DRY=0
for a in "$@"; do
    case "$a" in
        -y|--yes) YES=1 ;;
        -n|--dry-run) DRY=1 ;;
        -h|--help) sed -n '2,10p' "$0"; exit 0 ;;
        *) echo "unknown option: $a" >&2; exit 2 ;;
    esac
done

NIXBIN="$HOME/.nix-profile/bin"
bold() { printf '\n\033[1m== %s\033[0m\n' "$*"; }
run()  { echo "+ $*"; [ "$DRY" = 1 ] || "$@"; }
ask()  { [ "$YES" = 1 ] && return 0; read -r -p "$1 [y/N] " r; [[ $r =~ ^[Yy]$ ]]; }
have_nix() { local m=(); for c in "$@"; do [ -x "$NIXBIN/$c" ] || m+=("$c"); done
             [ ${#m[@]} -eq 0 ] || { echo "skip: Nix replacement missing: ${m[*]} (run nixRebuild first)"; return 1; }; }

[ -x "$NIXBIN/nixRebuild" ] || { echo "home-manager profile not active (no $NIXBIN/nixRebuild); aborting." >&2; exit 1; }

# 1. GPU drivers for Nix GUI apps
bold "GPU setup for Nix packages"
if [ -e /run/opengl-driver ]; then
    echo "already set up"
else
    setup=$(command -v non-nixos-gpu-setup || ls -d /nix/store/*-non-nixos-gpu/bin/non-nixos-gpu-setup 2>/dev/null | tail -1 || true)
    if [ -z "$setup" ]; then echo "skip: non-nixos-gpu-setup not found in /nix/store"
    elif ask "Run sudo $setup?"; then run sudo "$setup"; fi
fi

# 2. Old binaries in ~/.local/bin that shadow the Nix ones on PATH
bold "~/.local/bin copies (jj, starship)"
for c in jj starship; do
    f="$HOME/.local/bin/$c"
    [ -e "$f" ] || { echo "$c: already gone"; continue; }
    have_nix "$c" && ask "Remove $f?" && run rm -f "$f"
done

# 3. Hand-built mango in /usr/local/bin
bold "/usr/local/bin mango (built from ~/src/mango)"
old=(); for c in mango mmsg mangonag; do [ -e "/usr/local/bin/$c" ] && old+=("/usr/local/bin/$c"); done
if [ ${#old[@]} -eq 0 ]; then echo "already gone"
elif have_nix mango mmsg mangonag && ask "Remove ${old[*]}?"; then run sudo rm -f "${old[@]}"; fi

# 4. duxlabs PPA packages (DMS stack, ghostty, matugen)
bold "duxlabs PPA packages"
pkgs=(dms quickshell ghostty matugen dux-search dux-gop)
inst=(); for p in "${pkgs[@]}"; do dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q 'ok installed' && inst+=("$p"); done
if [ ${#inst[@]} -eq 0 ]; then echo "already removed"
elif have_nix dms quickshell ghostty matugen dsearch dgop; then
    echo "installed: ${inst[*]}"
    [ "$DRY" = 1 ] && apt-get -s remove "${inst[@]}" | grep '^Remv' || true
    ask "sudo apt remove ${inst[*]}?" && run sudo apt-get remove -y "${inst[@]}"
fi

# 5. The PPA sources themselves (optional)
bold "duxlabs PPA sources"
srcs=(/etc/apt/sources.list.d/duxlabs-ubuntu-*.sources)
left=(); for p in "${pkgs[@]}"; do dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q 'ok installed' && left+=("$p"); done
if [ ! -e "${srcs[0]}" ]; then echo "already removed"
elif [ ${#left[@]} -gt 0 ]; then echo "skip: PPA packages still installed (${left[*]}); keeping their sources"
elif ask "Remove ${srcs[*]} (no more updates from the PPA)?"; then run sudo rm -f "${srcs[@]}"; fi

bold "Done"
echo "Log out and back in (or restart mango) to pick up the Nix-provided session."
echo "Optional, by hand: 'sudo apt autoremove' and the mango build deps (libwayland-dev, meson, ninja-build, ...)."
