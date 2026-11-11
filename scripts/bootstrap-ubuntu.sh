#!/usr/bin/env bash
# bootstrap-ubuntu.sh - first-time setup of the standalone home-manager config
# (homeConfigurations."jsanzone@ubuntu-laptop") on an Ubuntu laptop.
#
#   curl/clone this repo, then:  scripts/bootstrap-ubuntu.sh [--dry-run]
#
# Steps (each skipped if already done):
#   1. clone ~/.Dotfiles and ~/src/nixConfig
#   2. symlink the dotfiles this host uses
#   3. install Nix (machine-specific hook in the dotfiles repo, if present)
#   4. build + activate the home-manager config
#   5. GPU drivers for Nix GUI apps        (sudo)
#   6. "Mango" session for the display manager (sudo)
# Then run scripts/ubuntu-laptop-cleanup.sh to drop the old apt/hand-built copies.
#
# Must run in a real terminal (sudo prompts). Safe to re-run.
set -euo pipefail

DOTFILES="${DOTFILES:-$HOME/.Dotfiles}"
DOTFILES_REPO="${DOTFILES_REPO:-git@github.com:jasanz1/.Dotfiles.git}"
CONFIG_DIR="${CONFIG_DIR:-$HOME/src/nixConfig}"
CONFIG_REPO="${CONFIG_REPO:-https://github.com/jasanz1/nixConfig.git}"
HM_CONFIG="${HM_CONFIG:-jsanzone@ubuntu-laptop}"

# Dotfiles linked into $HOME on this host (others in the repo are for other machines)
HOME_LINKS=(.bashrc .bash_profile .zshrc)
CONFIG_LINKS=(alacritty dms fish ghostty kitty lazygit mango nvim rofi starship.toml
              swaylock swaync tmux waybar wlogout wofi yazi)

DRY=0
case "${1:-}" in
    -n|--dry-run) DRY=1 ;;
    -h|--help) sed -n '2,16p' "$0"; exit 0 ;;
    "") ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
esac

bold() { printf '\n\033[1m== %s\033[0m\n' "$*"; }
run()  { echo "+ $*"; [ "$DRY" = 1 ] || "$@"; }
[ -t 0 ] || [ "$DRY" = 1 ] || { echo "run this in a terminal (sudo needs a password prompt)" >&2; exit 1; }

bold "1. Repos"
[ -d "$DOTFILES/.git" ]   && echo "dotfiles: $DOTFILES" || run git clone --recurse-submodules "$DOTFILES_REPO" "$DOTFILES"
[ -d "$CONFIG_DIR/.git" ] && echo "config:   $CONFIG_DIR" || run git clone "$CONFIG_REPO" "$CONFIG_DIR"

bold "2. Dotfile links"
link() {  # link <repo path> <target>
    local src="$DOTFILES/$1" dst="$2"
    if [ ! -e "$src" ]; then echo "skip $1: not in dotfiles repo"
    elif [ -L "$dst" ] && [ "$(readlink -f "$dst")" = "$(readlink -f "$src")" ]; then :
    elif [ -e "$dst" ] || [ -L "$dst" ]; then
        run mv "$dst" "$dst.pre-dotfiles"; run ln -s "$src" "$dst"
    else run ln -s "$src" "$dst"; fi
}
run mkdir -p "$HOME/.config"
for f in "${HOME_LINKS[@]}";   do link "$f" "$HOME/$f"; done
for f in "${CONFIG_LINKS[@]}"; do link ".config/$f" "$HOME/.config/$f"; done
echo "linked (existing files moved to *.pre-dotfiles)"

bold "3. Nix"
if [ -x "$DOTFILES/nix/install-nix.sh" ]; then
    run "$DOTFILES/nix/install-nix.sh"
elif command -v nix >/dev/null; then
    echo "using $(command -v nix)"
else
    echo "No Nix found and no $DOTFILES/nix/install-nix.sh hook." >&2
    echo "Install Nix (single-user or daemon), then re-run." >&2
    exit 1
fi
hash -r
# Machine-local environment for Nix (sourced by nixRebuild too)
[ -f "$DOTFILES/nix/env.sh" ] && . "$DOTFILES/nix/env.sh"
export NIX_CONFIG="${NIX_CONFIG:+$NIX_CONFIG
}extra-experimental-features = nix-command flakes"

bold "4. home-manager ($HM_CONFIG)"
if [ "$DRY" = 1 ]; then
    echo "+ nix build $CONFIG_DIR#homeConfigurations.\"$HM_CONFIG\".activationPackage && activate"
else
    gen=$(nix build --no-link --print-out-paths \
        "$CONFIG_DIR#homeConfigurations.\"$HM_CONFIG\".activationPackage")
    # -b hm-backup equivalent: move clashing regular files aside
    HOME_MANAGER_BACKUP_EXT=hm-backup "$gen/activate"
fi

bold "5. GPU drivers for Nix packages"
if [ -e /run/opengl-driver ]; then echo "already set up"
else
    setup="$HOME/.nix-profile/bin/non-nixos-gpu-setup"
    [ -x "$setup" ] || setup=$(ls -d /nix/store/*-non-nixos-gpu/bin/non-nixos-gpu-setup 2>/dev/null | tail -1 || true)
    [ -n "$setup" ] && run sudo "$setup" || echo "skip: non-nixos-gpu-setup not found"
fi

bold "6. Display manager session"
session=/usr/local/share/wayland-sessions/mango.desktop
want='[Desktop Entry]
Encoding=UTF-8
Name=Mango
DesktopNames=mango;wlroots
Comment=mango WM (Nix, via login shell for Nix PATH)
Exec=bash -lc "exec mango"
Icon=mango
Type=Application'
if [ -f "$session" ] && [ "$(cat "$session")" = "$want" ]; then echo "already installed"
else
    # The display manager doesn't see ~/.nix-profile/bin; a login shell does (via .bashrc).
    run sudo install -d /usr/local/share/wayland-sessions
    if [ "$DRY" = 1 ]; then echo "+ write $session"
    else printf '%s\n' "$want" | sudo tee "$session" >/dev/null; fi
fi

bold "Done"
echo "Next: $CONFIG_DIR/scripts/ubuntu-laptop-cleanup.sh   (removes old apt/hand-built copies)"
echo "Then log out and pick 'Mango' in the display manager. Later changes: nixRebuild"
