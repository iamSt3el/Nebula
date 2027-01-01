#!/usr/bin/env bash
# Nebula Shell — standalone installer
# Usage: bash <(curl -fsSL https://raw.githubusercontent.com/iamSt3el/Nebula/master/install.sh)
#        bash install.sh [--force] [--skip-sysupdate] [--no-wizard]
#
# Installs the Nebula shell and its Hyprland config (hyprland.lua, lua/, nebula/)
# into ~/.config/hypr, offering a backup of that folder first.

# ── colours ────────────────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; CYAN='\033[0;36m'; MAGENTA='\033[0;35m'
BOLD='\033[1m'; DIM='\033[2m'; RESET='\033[0m'

RULE='──────────────────────────────────────────────────────────────'
WIZARD_RUN=false

STEP_N=0
TOTAL_STEPS=0
WARNINGS=()
START_TS=$SECONDS

ok()     { echo -e "   ${GREEN}✓${RESET} $*"; }
warn()   { echo -e "   ${YELLOW}▲${RESET} $*"; WARNINGS+=("$*"); $WIZARD_RUN && echo "@@warn $*"; return 0; }
info()   { echo -e "   ${DIM}· $*${RESET}"; }
step()   {
  STEP_N=$((STEP_N + 1))
  printf "\n${BOLD}${MAGENTA}%02d${RESET}${DIM}/%02d${RESET}  ${BOLD}%s${RESET}\n" \
    "$STEP_N" "$TOTAL_STEPS" "$*"
  echo -e "${DIM}${RULE}${RESET}"
}
banner() { echo -e "${BOLD}${CYAN}$*${RESET}"; }
die()    { $WIZARD_RUN && echo "@@die $*"; echo -e "\n  ${RED}${BOLD}✗ FATAL${RESET}  ${RED}$*${RESET}\n" >&2; exit 1; }
has()    { command -v "$1" &>/dev/null; }
use_keys() {
  if ! "$INSTALL_DIR/bin/nebula" keys use "$W_KEYS" >/dev/null; then
    warn "The shortcuts were not changed. Try: $NEBULA_CMD keys use $W_KEYS"
    return 0
  fi
  case "$W_KEYS" in
    nebula) ok "Nebula's shortcuts, the ones in your config are paused" ;;
    both)   ok "Your shortcuts, with Nebula's on keys you don't use" ;;
    mine)   ok "Only your own shortcuts" ;;
  esac
}

PRELOADS=()
for lib in ${LD_PRELOAD//:/ }; do [[ $lib == *tcmalloc* ]] || PRELOADS+=("$lib"); done
if [[ ${#PRELOADS[@]} -gt 0 ]]; then export LD_PRELOAD="${PRELOADS[*]}"; else unset LD_PRELOAD; fi

# ── XDG dirs ───────────────────────────────────────────────────────────────────
XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"

# ── constants ─────────────────────────────────────────────────────────────────
REPO_URL="https://github.com/iamSt3el/Nebula.git"
LEGACY_DIR="$XDG_CONFIG_HOME/quickshell"
INSTALL_DIR="${NEBULA_INSTALL_DIR:-$LEGACY_DIR/nebula}"
VENV_DIR="$XDG_STATE_HOME/quickshell/.venv"
RECORDER_DIR="$INSTALL_DIR/plugins/ScreenRecorder"
MOTION_DIR="$INSTALL_DIR/plugins/WindowMotion"
NEBULA_PLUGIN_DIR="$INSTALL_DIR/plugins/Nebula"
VIDEOWALL_DIR="$INSTALL_DIR/plugins/VideoWall"
LAUNCHER_DIR="$INSTALL_DIR/cli/launcher"
FONTS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/fonts"
PENDING_FILE="$XDG_STATE_HOME/nebula/update-pending"
NEBULA_BIN="/usr/local/bin/nebula"
NEBULA_CMD="nebula"
[[ ! -x "$NEBULA_BIN" && -e "$HOME/.local/bin/nebula" ]] && NEBULA_CMD="$HOME/.local/bin/nebula"

# ── option defaults ───────────────────────────────────────────────────────────
ask=true
SKIP_SYSUPDATE=false
NO_WIZARD=false
UPDATE=false
W_STEPS=""
W_HYPR=keep
W_KEYS=""
W_LATER=false
T_KITTY=true
T_STAR=true
T_GREET=true

# ── parse flags ───────────────────────────────────────────────────────────────
while [[ $# -gt 0 ]]; do
  case $1 in
    -f|--force)           ask=false ;;
    -s|--skip-sysupdate)  SKIP_SYSUPDATE=true ;;
    --no-wizard)          NO_WIZARD=true ;;
    --update)             UPDATE=true; ask=false ;;
    --wizard-run)         WIZARD_RUN=true; ask=false ;;
    --steps)              W_STEPS=",$2,"; shift ;;
    --hypr)               W_HYPR="$2"; shift ;;
    --keys)               W_KEYS="$2"; shift ;;
    --basics)             shift ;;
    --later)              W_LATER=true ;;
    --kitty)              [[ $2 == 1 ]] && T_KITTY=true || T_KITTY=false; shift ;;
    --starship)           [[ $2 == 1 ]] && T_STAR=true || T_STAR=false; shift ;;
    --greeter)            [[ $2 == 1 ]] && T_GREET=true || T_GREET=false; shift ;;
    -h|--help)
      echo "Usage: $0 [OPTIONS]"
      echo "  -f, --force            Skip all confirmations (no setup window)"
      echo "  -s, --skip-sysupdate   Skip pacman -Syu"
      echo "      --no-wizard        Ask in the terminal instead of opening the setup window"
      echo "      --update           Refresh packages, plugins and Nebula's files after a pull (used by nebula update)"
      echo "  -h, --help             Show this help"
      exit 0 ;;
  esac
  shift
done

MODE=full
if $WIZARD_RUN; then
  MODE=run
elif $UPDATE; then
  MODE=update
  SKIP_SYSUPDATE=true
elif $ask && ! $NO_WIZARD && [[ -n "$WAYLAND_DISPLAY" ]]; then
  MODE=boot
fi
want() {
  case $MODE in
    full) [[ $1 != keys ]] ;;
    boot) [[ ",base,sysupdate,source,fonts," == *",$1,"* ]] ;;
    update) [[ "${W_STEPS:-,base,packages,fonts,python,plugins,system,hypr,}" == *",$1,"* ]] ;;
    run)  [[ "$W_STEPS" == *",$1,"* ]] ;;
  esac
}
group() { $WIZARD_RUN && echo "@@group $1"; return 0; }

if $WIZARD_RUN; then
  RED=''; GREEN=''; YELLOW=''; BLUE=''; CYAN=''; MAGENTA=''; BOLD=''; DIM=''; RESET=''
  want sysupdate || SKIP_SYSUPDATE=true
  exec 3<&0 0</dev/null
  umask 077
  W_TMP="$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/nebula-setup.XXXXXX")"
  trap 'rm -rf "$W_TMP"' EXIT
  IFS= read -r -u 3 W_PW || W_PW=""
  if [[ -n "$W_PW" ]]; then
    mkdir -p "$W_TMP/bin"
    printf '%s\n' "$W_PW" > "$W_TMP/pw"
    printf '#!/bin/sh\ncat "%s"\n' "$W_TMP/pw" > "$W_TMP/askpass"
    printf '#!/bin/sh\n[ "$1" = pacman ] && set -- stdbuf -oL "$@"\nexec /usr/bin/sudo -A "$@"\n' > "$W_TMP/bin/sudo"
    chmod 700 "$W_TMP/askpass" "$W_TMP/bin/sudo"
    export SUDO_ASKPASS="$W_TMP/askpass"
    export PATH="$W_TMP/bin:$PATH"
  fi
  unset W_PW
  umask 022
fi

for pair in backup:1 base:1 sysupdate:1 source:1 packages:2 fonts:1 python:1 plugins:3 system:6 hypr:1 keys:1 terminal:1; do
  [[ $pair == sysupdate:* ]] && $SKIP_SYSUPDATE && continue
  want "${pair%:*}" && TOTAL_STEPS=$((TOTAL_STEPS + ${pair#*:}))
done
[[ $MODE == boot ]] && TOTAL_STEPS=$((TOTAL_STEPS + 2))

# ── interactive wrapper (mirrors dots-hyprland's v()) ─────────────────────────
# Shows the command, optionally waits for confirmation, and handles failures.
v() {
  local execute=true
  if $ask; then
    echo -e "   ${DIM}${RULE}${RESET}"
    echo -e "   ${BOLD}run${RESET}  ${GREEN}$*${RESET}"
    while true; do
      echo -e "   ${DIM}[y] run    [s] skip    [e] exit    [!] run all without asking${RESET}"
      read -rp "   ❯ " p
      case $p in
        y|Y|"")  break ;;
        s|S)     execute=false; break ;;
        e|E)     die "Aborted by user." ;;
        "!")     ask=false; break ;;
        *)       echo -e "   ${DIM}enter y / s / e / !${RESET}" ;;
      esac
    done
  else
    echo -e "   ${DIM}❯ $*${RESET}"
  fi
  if $execute; then
    x "$@"
  else
    warn "Skipped: $*"
    return 1
  fi
}

# ── error-handling executor (mirrors dots-hyprland's x()) ─────────────────────
x() {
  local status=0
  "$@" || status=$?
  while [[ $status -ne 0 ]]; do
    echo -e "   ${RED}✗ failed${RESET}  ${YELLOW}$*${RESET}"
    if $WIZARD_RUN; then
      echo "@@fail $status $*"
      IFS= read -r -u 3 p || p=e
    else
      echo -e "   ${DIM}[r] retry    [i] ignore    [e] exit${RESET}"
      read -rp "   ❯ " p || p=e
    fi
    case $p in
      r|R|"") "$@" && status=0 || status=$? ;;
      i|I)    warn "Ignoring failure: $*"; return 1 ;;
      e|E)    die "Aborted." ;;
    esac
  done
}

install_pkgs() {
  local -a need
  mapfile -t need < <(pacman -T "$@")
  if [[ ${#need[@]} -eq 0 ]]; then
    ok "Already installed"
    return 0
  fi
  info "If pacman can't find a file (404), update with: sudo pacman -Syu"
  v sudo pacman -S --needed --noconfirm "${need[@]}"
}

symbols_font() {
  fc-list 2>/dev/null | grep -q "Material Symbols Rounded" || echo ttf-material-symbols-variable
}

build_aur() {
  local dir status=0
  dir="$(mktemp -d)"
  (git clone -q "https://aur.archlinux.org/$1.git" "$dir/$1" && cd "$dir/$1" && makepkg -si --noconfirm) || status=$?
  rm -rf "$dir"
  return $status
}

hypr_version() {
  has Hyprland && Hyprland --version 2>/dev/null | sed -n 's/^Hyprland \([0-9][0-9.]*\).*/\1/p' | head -n1
}

hypr_too_old() {
  [[ -n "$1" && "$(printf '%s\n' 0.56 "$1" | sort -V | head -n1)" != "0.56" ]]
}

shipped_lua() {
  local hash
  hash="$(sed 's|"[^" ]*/nebula start|"nebula start|' "$2" | git hash-object --stdin)"
  git -C "$INSTALL_DIR" log --format= --raw --no-abbrev -- "config/hypr/nebula/$1" 2>/dev/null | grep -q "$hash"
}

clear_pending() {
  [[ -f "$PENDING_FILE" ]] || return 0
  local left=""
  [[ -n "$W_STEPS" ]] && left="$(tr ',' '\n' <<<"$W_STEPS" | sed '/^$/d' | grep -vxFf - "$PENDING_FILE")"
  if [[ -n "$left" ]]; then
    printf '%s\n' "$left" > "$PENDING_FILE"
  else
    rm -f "$PENDING_FILE"
  fi
}

legacy_install() {
  [[ ! -e "$INSTALL_DIR" && -d "$LEGACY_DIR/.git" && -f "$LEGACY_DIR/cli/nebula/__main__.py" ]]
}

# ── guard: no sudo / root ─────────────────────────────────────────────────────
[[ "$(whoami)" == "root" ]] && die "Run as your normal user, NOT as root or with sudo."

# ── banner ────────────────────────────────────────────────────────────────────
if ! $WIZARD_RUN && ! $UPDATE; then
clear
banner "
  ███╗   ██╗███████╗██████╗ ██╗   ██╗██╗      █████╗
  ████╗  ██║██╔════╝██╔══██╗██║   ██║██║     ██╔══██╗
  ██╔██╗ ██║█████╗  ██████╔╝██║   ██║██║     ███████║
  ██║╚██╗██║██╔══╝  ██╔══██╗██║   ██║██║     ██╔══██║
  ██║ ╚████║███████╗██████╔╝╚██████╔╝███████╗██║  ██║
  ╚═╝  ╚═══╝╚══════╝╚═════╝  ╚═════╝ ╚══════╝╚═╝  ╚═╝
"
echo -e "  ${DIM}a dreamy desktop shell for Hyprland, built with Quickshell${RESET}"
echo ""
echo -e "  ${DIM}repo${RESET}    ${CYAN}${REPO_URL}${RESET}"
echo -e "  ${DIM}target${RESET}  ${CYAN}${INSTALL_DIR}${RESET}"
echo -e "  ${DIM}venv${RESET}    ${CYAN}${VENV_DIR}${RESET}"

REMOTE_JSON="$(curl -fsS --max-time 5 https://api.github.com/repos/iamSt3el/Nebula/commits/master 2>/dev/null)"
REMOTE_SHA="$(sed -n 's/^  "sha": "\([0-9a-f]*\)".*/\1/p' <<<"$REMOTE_JSON" | head -n1)"
REMOTE_DATE="$(sed -n 's/^ *"date": "\([^"]*\)".*/\1/p' <<<"$REMOTE_JSON" | head -n1)"
if [[ -n "$REMOTE_SHA" ]]; then
  echo -e "  ${DIM}latest${RESET}  ${CYAN}${REMOTE_SHA:0:7}${RESET}  ${DIM}$(date -d "$REMOTE_DATE" '+%Y-%m-%d %H:%M' 2>/dev/null)${RESET}"
fi
LOCAL_SHA=""
LOCAL_DIR="$INSTALL_DIR"
legacy_install && LOCAL_DIR="$LEGACY_DIR"
if has git && [[ -d "$LOCAL_DIR/.git" ]]; then
  LOCAL_SHA="$(git -C "$LOCAL_DIR" rev-parse HEAD 2>/dev/null)"
  echo -e "  ${DIM}local${RESET}   ${CYAN}${LOCAL_SHA:0:7}${RESET}  ${DIM}$(git -C "$LOCAL_DIR" log -1 --format=%cd --date=format:'%Y-%m-%d %H:%M' 2>/dev/null)${RESET}"
fi
if legacy_install; then
  echo -e "  ${DIM}moves${RESET}   ${CYAN}${LEGACY_DIR}${RESET} ${DIM}→${RESET} ${CYAN}${INSTALL_DIR}${RESET}"
fi
SELF="$(readlink -f "$0" 2>/dev/null)"
if [[ -n "$REMOTE_SHA" && -n "$LOCAL_SHA" && "$LOCAL_SHA" != "$REMOTE_SHA" && "$SELF" == "$LOCAL_DIR/install.sh" ]]; then
  echo ""
  echo -e "  ${YELLOW}▲ This installer is from your local copy, which is behind GitHub.${RESET}"
  echo -e "  ${DIM}  For the latest installer run:${RESET} ${CYAN}bash <(curl -fsSL https://raw.githubusercontent.com/iamSt3el/Nebula/master/install.sh)${RESET}"
fi
echo ""
echo -e "  ${DIM}If you already have ~/.config/hypr/hyprland.lua it is kept; Nebula only adds ~/.config/hypr/nebula/${RESET}"
echo -e "  ${DIM}and one require line per file. Without one, Nebula's starter config is copied in.${RESET}"
echo ""
fi

# ── sanity: must be Arch ──────────────────────────────────────────────────────
has pacman || die "pacman not found — this installer is for Arch Linux only."

HYPR_DIR="$XDG_CONFIG_HOME/hypr"

echo -e "  ${BOLD}Nebula needs Hyprland 0.56+ with a Lua config${RESET} ${DIM}(~/.config/hypr/hyprland.lua).${RESET}"
HYPR_VER="$(hypr_version)"
if hypr_too_old "$HYPR_VER"; then
  $SKIP_SYSUPDATE && die "Hyprland $HYPR_VER is older than 0.56 and --skip-sysupdate is set. Update Hyprland first, then re-run."
  echo -e "  ${YELLOW}▲ Hyprland $HYPR_VER is older than 0.56.${RESET} ${DIM}The system update step upgrades it.${RESET}"
elif [[ -n "$HYPR_VER" ]]; then
  echo -e "  ${DIM}Found Hyprland $HYPR_VER.${RESET}"
fi
if [[ -f "$HYPR_DIR/hyprland.conf" && ! -f "$HYPR_DIR/hyprland.lua" ]]; then
  echo ""
  echo -e "  ${YELLOW}▲ You have hyprland.conf but no hyprland.lua.${RESET}"
  echo -e "  ${DIM}  Nebula only works with the Lua config, so it adds a starter hyprland.lua next to it.${RESET}"
  echo -e "  ${DIM}  Your hypr folder is backed up first. Move your own settings into Lua afterwards to keep them${RESET}"
  echo -e "  ${DIM}  (Hyprland drops hyprland.conf support in 0.57 anyway).${RESET}"
  if $ask; then
    echo -e "  Continue? [y/N]"
    read -rp "   ❯ " cont
    [[ "${cont,,}" == "y" ]] || die "Stopped before changing anything."
  fi
fi
echo ""

# ── offer backup ──────────────────────────────────────────────────────────────
if want backup; then
group backup
step "Backup (optional)"
bk=n
$WIZARD_RUN && bk=y
if $ask; then
  echo -e "  Back up ${CYAN}~/.config${RESET} before we start? [y/N]"
  read -rp "   ❯ " bk
fi
case $bk in
  y|Y)
    BACKUP_DIR="$HOME/nebula-backup-$(date +%Y%m%d-%H%M%S)"
    info "Backing up to $BACKUP_DIR ..."
    has rsync || sudo pacman -S --needed --noconfirm rsync
    rsync -a --info=progress2 "$XDG_CONFIG_HOME/" "$BACKUP_DIR/config/"
    ok "Backup complete"
    ;;
  *) info "Skipping backup" ;;
esac

fi

# ── base tools ────────────────────────────────────────────────────────────────
if want base; then
group base
step "Base tools"
has git || v sudo pacman -S --needed --noconfirm git
has rsync || v sudo pacman -S --needed --noconfirm rsync
ok "git, rsync"

if ! has hyprland; then
  warn "Hyprland not found. You should have a running Hyprland session before launching Nebula."
fi

fi

# ── system update ─────────────────────────────────────────────────────────────
if ! $SKIP_SYSUPDATE && want sysupdate; then
  group sysupdate
  step "System update"
  if ! $ask; then
    v sudo pacman -Syu --noconfirm
  else
    v sudo pacman -Syu
  fi
  HYPR_VER="$(hypr_version)"
  hypr_too_old "$HYPR_VER" && die "Hyprland $HYPR_VER is still older than 0.56. Update the system, then re-run."
fi

# ── clone / update repo ───────────────────────────────────────────────────────
if want source; then
step "Nebula source"
if legacy_install; then
  info "Nebula now lives in $INSTALL_DIR so other Quickshell configs can sit beside it."
  "$LEGACY_DIR/bin/nebula" stop >/dev/null 2>&1 && info "Stopped the running shell so its folder can move"
  MOVE_TMP="$XDG_CONFIG_HOME/.quickshell-nebula-move.$$"
  mv "$LEGACY_DIR" "$MOVE_TMP" && mkdir -p "$LEGACY_DIR" && mv "$MOVE_TMP" "$INSTALL_DIR" \
    || die "Could not move $LEGACY_DIR to $INSTALL_DIR"
  ok "Moved $LEGACY_DIR → $INSTALL_DIR"
  if grep -rqsF "$LEGACY_DIR/greeter.qml" /etc/greetd; then
    warn "Your greetd config still runs $LEGACY_DIR/greeter.qml — change it to $INSTALL_DIR/greeter.qml"
  fi
fi
if [[ -d "$INSTALL_DIR/.git" ]]; then
  warn "$INSTALL_DIR already exists."
  upd=y
  if $ask; then
    echo -e "  Update to latest? [Y/n]"
    read -rp "   ❯ " upd
  fi
  if [[ "${upd,,}" != "n" ]]; then
    v git -C "$INSTALL_DIR" fetch
    if git -C "$INSTALL_DIR" merge --ff-only "@{u}"; then
      ok "Updated to $(git -C "$INSTALL_DIR" log -1 --format='%h  %cd' --date=format:'%Y-%m-%d %H:%M')"
    else
      warn "Local changes in $INSTALL_DIR block the update."
      rst=n
      if $ask; then
        echo -e "  Back up the folder and reset it to the latest version? [y/N]"
        read -rp "   ❯ " rst
      fi
      if [[ "${rst,,}" == "y" ]]; then
        RESET_BAK="${INSTALL_DIR}.bak.$(date +%s)"
        cp -a "$INSTALL_DIR" "$RESET_BAK"
        ok "Backed up to $RESET_BAK"
        v git -C "$INSTALL_DIR" reset --hard "@{u}"
      else
        die "Commit, stash or remove your changes in $INSTALL_DIR and re-run."
      fi
    fi
  else
    ok "Keeping existing install at $(git -C "$INSTALL_DIR" log -1 --format='%h  %cd' --date=format:'%Y-%m-%d %H:%M')"
  fi
else
  if [[ -d "$INSTALL_DIR" ]]; then
    warn "$INSTALL_DIR exists but is not a git repo."
    rep=n
    if $ask; then
      echo -e "  Back it up and replace? [y/N]"
      read -rp "   ❯ " rep
    fi
    [[ "${rep,,}" == "y" ]] || die "Move or delete $INSTALL_DIR and re-run."
    mv "$INSTALL_DIR" "${INSTALL_DIR}.bak.$(date +%s)"
    ok "Backed up"
  fi
  v git clone "$REPO_URL" "$INSTALL_DIR" || die "Nebula was not downloaded, so there is nothing to install."
fi

fi

if [[ $MODE == boot ]]; then
  step "Setup window"
  install_pkgs quickshell qt6-base qt6-declarative qt6-wayland qt6-svg qt6-shadertools qt6-5compat qt6-imageformats \
    gcc make pkgconf cmake extra-cmake-modules python fontconfig $(symbols_font)
  step "Interface plugins"
  v bash "$NEBULA_PLUGIN_DIR/build.sh" || die "The setup window can't open without this plugin. Run again with --no-wizard to see each step in the terminal."
  ok "Nebula built"
fi

# ── pacman packages ───────────────────────────────────────────────────────────
if want packages; then
group packages
step "Pacman packages"
PACMAN_PKGS=(
  quickshell hyprland hypridle hyprpicker
  pipewire pipewire-pulse wireplumber libpipewire libpulse
  networkmanager bluez bluez-utils upower
  python python-gobject uv grim slurp wf-recorder swappy wl-clipboard wtype ffmpeg ffmpegthumbnailer
  cava brightnessctl playerctl curl unzip jq xdg-utils xdg-user-dirs libnotify qrencode sound-theme-freedesktop
  imagemagick kdeconnect sshfs mpv tesseract tesseract-data-eng gperftools
  matugen cliphist rsync pciutils pacman-contrib
  qt6-base qt6-declarative qt6-wayland qt6-svg qt6-multimedia qt6-shadertools qt6-5compat qt6-imageformats
  libqalculate
  fontconfig noto-fonts noto-fonts-cjk noto-fonts-emoji ttf-fira-sans ttf-fira-code ttf-jetbrains-mono ttf-firacode-nerd
  kitty fastfetch librsvg starship
  gcc make pkgconf cmake extra-cmake-modules
  libva wayland wayland-protocols
  $(symbols_font)
)
PACMAN_PKGS_OPT=(ddcutil papirus-icon-theme yt-dlp easyeffects qt6ct adw-gtk-theme)
install_pkgs "${PACMAN_PKGS[@]}"
mapfile -t OPT_NEED < <(pacman -T "${PACMAN_PKGS_OPT[@]}")
if [[ ${#OPT_NEED[@]} -gt 0 ]] && ! sudo pacman -S --needed --noconfirm "${OPT_NEED[@]}"; then
  for pkg in "${OPT_NEED[@]}"; do
    sudo pacman -S --needed --noconfirm "$pkg" || warn "Optional package failed: $pkg"
  done
fi

step "Screenshot tool"
if has grimblast; then
  ok "grimblast already installed"
else
  AUR_HELPER=""
  for h in yay paru; do has "$h" && { AUR_HELPER="$h"; break; }; done
  if [[ -n "$AUR_HELPER" ]]; then
    v "$AUR_HELPER" -S --needed --noconfirm grimblast-git
  else
    install_pkgs base-devel git && v build_aur grimblast-git
  fi
  has grimblast && ok "grimblast installed" || warn "grimblast is missing, so screenshots won't work. Install grimblast-git from the AUR."
fi

fi

# Rubik (UI), Titan One and Google Sans Flex (display) and Literata (reading)
if want fonts; then
group fonts
# straight from the Google Fonts repo;
# the ttf-rubik AUR package is broken
step "Fonts"
GF="https://raw.githubusercontent.com/google/fonts/main"
mkdir -p "$FONTS_DIR"

fetch_font() {
  local name="$1" dir="$2"; shift 2
  if fc-list | grep -qi "$name"; then
    ok "$name already installed"
    return
  fi
  local pair
  for pair in "$@"; do
    curl -L --fail -s "$GF/$dir/${pair%%|*}" -o "$FONTS_DIR/${pair##*|}" \
      || { warn "$name download failed"; return; }
  done
  ok "$name installed"
}

fetch_font "Rubik"             ofl/rubik              "Rubik%5Bwght%5D.ttf|Rubik[wght].ttf" "Rubik-Italic%5Bwght%5D.ttf|Rubik-Italic[wght].ttf"
fetch_font "Titan One"         ofl/titanone           "TitanOne-Regular.ttf|TitanOne-Regular.ttf"
fetch_font "Just Another Hand" apache/justanotherhand "JustAnotherHand-Regular.ttf|JustAnotherHand-Regular.ttf"
fetch_font "Google Sans Flex"  ofl/googlesansflex     "GoogleSansFlex%5BROND%2Copsz%2Cslnt%2Cwdth%2Cwght%5D.ttf|GoogleSansFlex[ROND,opsz,slnt,wdth,wght].ttf"
fetch_font "Literata"          ofl/literata           "Literata%5Bopsz%2Cwght%5D.ttf|Literata[opsz,wght].ttf" "Literata-Italic%5Bopsz%2Cwght%5D.ttf|Literata-Italic[opsz,wght].ttf"
fc-cache -f "$FONTS_DIR" >/dev/null

fi

if [[ $MODE == boot ]]; then
  has qs || die "Quickshell did not install. Run again with --no-wizard to see each step in the terminal."
  echo ""
  info "Opening the setup window. It asks for your password and does the rest."
  info "If it doesn't open, run: bash install.sh --no-wizard"
  BOOT_LOG="$(mktemp -t nebula-setup.XXXXXX.log)"
  if QML_IMPORT_PATH="$HOME/.local/lib/qt6/qml:${QML_IMPORT_PATH:-}" NEBULA_SETUP_MODE=install NEBULA_INSTALL_DIR="$INSTALL_DIR" qs -n -p "$INSTALL_DIR/setup.qml" >"$BOOT_LOG" 2>&1; then
    rm -f "$BOOT_LOG"
    exit 0
  fi
  warn "The setup window stopped with an error. Its log is $BOOT_LOG"
  grep -E 'ERROR|caused by|FATAL' "$BOOT_LOG" | tail -n 8
  echo -e "  Carry on in the terminal instead? [Y/n]"
  read -rp "   ❯ " cont || cont=n
  [[ "${cont,,}" == "n" ]] && exit 1
  exec env NEBULA_INSTALL_DIR="$INSTALL_DIR" bash "$INSTALL_DIR/install.sh" --no-wizard --skip-sysupdate
fi

# ── Python venv via uv ────────────────────────────────────────────────────────
if want python; then
group python
step "Python environment"
mkdir -p "$(dirname "$VENV_DIR")" "$FONTS_DIR"
has uv || install_pkgs uv
if "$VENV_DIR/bin/python" -c 'import sys; sys.exit(sys.version_info[:2] != (3, 12))' 2>/dev/null; then
  ok "Python venv already there, keeping it"
else
  v uv venv --clear --prompt nebula "$VENV_DIR" -p 3.12
fi
v uv pip install materialyoucolor Pillow fonttools skia-pathops numpy onnxruntime --python "$VENV_DIR/bin/python" \
  && ok "Python venv ready at $VENV_DIR"
CLOCK_FONT_SRC="$FONTS_DIR/GoogleSansFlex[ROND,opsz,slnt,wdth,wght].ttf"
[[ -f "$CLOCK_FONT_SRC" ]] || CLOCK_FONT_SRC="$(fc-list -f '%{file}\n' 'Google Sans Flex' | grep -m1 'GoogleSansFlex\[')"
if [[ -f "$CLOCK_FONT_SRC" && ! -f "$FONTS_DIR/GoogleSansFlexClock-Regular.ttf" ]]; then
  "$VENV_DIR/bin/python" "$INSTALL_DIR/scripts/flex_clock_font.py" "$CLOCK_FONT_SRC" "$FONTS_DIR/GoogleSansFlexClock-Regular.ttf" \
    && fc-cache -f "$FONTS_DIR" >/dev/null && ok "Google Sans Flex Clock generated" \
    || warn "Google Sans Flex Clock generation failed"
fi

fi

# ── plugins ───────────────────────────────────────────────────────────────────
if want plugins; then
group plugins
step "Screen recorder"
install_pkgs gcc make pkgconf cmake extra-cmake-modules wayland-protocols
if v bash "$RECORDER_DIR/build.sh"; then
  rm -rf "$HOME/.local/lib/qt6/qml/WfRecorder"
  ok "Screen recorder built"
else
  warn "The screen recorder failed to build — build it later in Settings, Recording"
fi

# ── Nebula plugin (stats, sparklines, material shapes) ────────────────────────
step "Nebula plugin"
if [[ -f "$NEBULA_PLUGIN_DIR/build.sh" ]]; then
  v bash "$NEBULA_PLUGIN_DIR/build.sh" && ok "Plugin built"
else
  warn "No build.sh at $NEBULA_PLUGIN_DIR — stats, sparklines and shapes need it"
fi

# ── video wallpaper engine ────────────────────────────────────────────────────
step "Video wallpaper engine"
if [[ -f "$VIDEOWALL_DIR/build.sh" ]]; then
  v bash "$VIDEOWALL_DIR/build.sh" && ok "Engine built" || warn "Video wallpaper engine failed to build — videos show as still frames"
else
  warn "No build.sh at $VIDEOWALL_DIR — videos show as still frames"
fi

if [[ -e "$HOME/.local/lib/hyprland/window-motion.so" || -e "$HOME/.local/lib/hyprland/genie.so" ]]; then
  step "Window motion"
  v bash "$MOTION_DIR/build.sh" && ok "Window motion built" || warn "Window motion failed to build — build it again in Settings, Window motion"
fi

fi

# ── nebula command ────────────────────────────────────────────────────────────
if want system; then
group system
step "nebula command"
NEBULA_CMD="nebula"
if [[ -f "$LAUNCHER_DIR/build.sh" ]]; then
  v bash "$LAUNCHER_DIR/build.sh"
  [[ -x "$LAUNCHER_DIR/build/nebula" ]] && v sudo install -Dm755 "$LAUNCHER_DIR/build/nebula" "$NEBULA_BIN"
fi
if [[ -x "$NEBULA_BIN" ]] && cmp -s "$LAUNCHER_DIR/build/nebula" "$NEBULA_BIN"; then
  [[ -L "$HOME/.local/bin/nebula" ]] && rm -f "$HOME/.local/bin/nebula"
  ok "nebula installed to $NEBULA_BIN (run \`nebula help\`)"
else
  mkdir -p "$HOME/.local/bin"
  ln -sfn "$INSTALL_DIR/bin/nebula" "$HOME/.local/bin/nebula"
  NEBULA_CMD="$HOME/.local/bin/nebula"
  warn "nebula was not installed to $NEBULA_BIN — linked ~/.local/bin/nebula instead"
fi
NEBULA_EXEC="$NEBULA_BIN"
[[ "$NEBULA_CMD" == "nebula" ]] || NEBULA_EXEC="$NEBULA_CMD"
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
mkdir -p "$DATA_DIR/applications" "$DATA_DIR/icons/hicolor/scalable/apps"
sed "s|^Exec=nebula |Exec=\"$NEBULA_EXEC\" |" "$INSTALL_DIR/assets/applications/nebula-settings.desktop" \
  > "$DATA_DIR/applications/nebula-settings.desktop"
cp "$INSTALL_DIR/assets/applications/nebula-settings.svg" "$DATA_DIR/icons/hicolor/scalable/apps/"
command -v update-desktop-database &>/dev/null && update-desktop-database -q "$DATA_DIR/applications" 2>/dev/null
ok "Nebula Settings added to the app list"
MIGRATED="$("$INSTALL_DIR/bin/nebula" migrate --quiet 2>/dev/null)"
[[ -n "$MIGRATED" ]] && ok "Settings moved to $XDG_CONFIG_HOME/nebula, history to $XDG_STATE_HOME/nebula"

# ── wallpaper directory ───────────────────────────────────────────────────────
step "Wallpaper directory"
WALLPAPER_DIR="$HOME/wallpaper"
[[ -d "$WALLPAPER_DIR" ]] || { mkdir -p "$WALLPAPER_DIR"; ok "Created $WALLPAPER_DIR"; }
if [[ -z "$(ls -A "$WALLPAPER_DIR" 2>/dev/null)" ]]; then
  cp "$INSTALL_DIR/assets/wallpapers/"*.jpg "$WALLPAPER_DIR/" && ok "Added the starter wallpapers"
fi
ok "Wallpapers → $WALLPAPER_DIR"

# ── services ──────────────────────────────────────────────────────────────────
step "Systemd services"
for svc in pipewire pipewire-pulse.socket wireplumber; do
  systemctl --user enable --now "$svc" 2>/dev/null && ok "$svc (user)" || warn "Could not enable $svc"
done
OTHER_NET=""
if ! systemctl is-active -q NetworkManager; then
  for svc in systemd-networkd iwd dhcpcd connman; do
    systemctl is-active -q "$svc" && { OTHER_NET="$svc"; break; }
  done
fi
for svc in NetworkManager bluetooth upower; do
  if [[ $svc == NetworkManager && -n "$OTHER_NET" ]]; then
    warn "$OTHER_NET runs your network, so NetworkManager was left off. Nebula's Wi-Fi panel needs it: turn $OTHER_NET off, then run sudo systemctl enable --now NetworkManager"
    continue
  fi
  sudo systemctl enable --now "$svc" 2>/dev/null && ok "$svc (system)" || warn "Could not enable $svc"
done

# ── user groups ───────────────────────────────────────────────────────────────
step "User groups"
if id -nG "$(whoami)" | grep -qw video; then
  ok "Already in the video group"
else
  v sudo usermod -aG video "$(whoami)" && ok "Added to the video group"
fi

# ── NEBULA_VENV env var + QML_IMPORT_PATH ─────────────────────────────────────
step "Shell environment"

ENV_BLOCK="
# Nebula shell
export NEBULA_VENV=\"$VENV_DIR\"
export QML_IMPORT_PATH=\"\$HOME/.local/lib/qt6/qml:\${QML_IMPORT_PATH:-}\"
"

patch_profile() {
  local file="$1"
  [[ -f "$file" ]] || return
  if grep -q "NEBULA_VENV" "$file"; then
    ok "Already patched: $file"
  else
    echo "$ENV_BLOCK" >> "$file"
    ok "Patched: $file"
  fi
}

patch_profile "$HOME/.bashrc"
patch_profile "$HOME/.zshrc"
patch_profile "$HOME/.profile"

FISH_CONF="$XDG_CONFIG_HOME/fish/config.fish"
if [[ -f "$FISH_CONF" ]] && ! grep -q "NEBULA_VENV" "$FISH_CONF"; then
  {
    echo ""
    echo "# Nebula shell"
    echo "set -gx NEBULA_VENV \"$VENV_DIR\""
    echo "set -gx QML_IMPORT_PATH \"\$HOME/.local/lib/qt6/qml\" \$QML_IMPORT_PATH"
  } >> "$FISH_CONF"
  ok "Patched: $FISH_CONF"
fi

# ── colour templates ──────────────────────────────────────────────────────────
# Nebula renders app colours itself (`nebula apps`) from these templates;
# matugen is only used for the album-art palette.
step "Colour templates"
MATUGEN_DIR="$XDG_CONFIG_HOME/matugen"
TPL_SRC="$INSTALL_DIR/config/matugen"
mkdir -p "$MATUGEN_DIR/templates"
rsync -a --update "$TPL_SRC/templates/" "$MATUGEN_DIR/templates/"
if [[ -f "$MATUGEN_DIR/music_config.toml" ]]; then
  ok "music_config.toml already present"
else
  cp "$TPL_SRC/music_config.toml" "$MATUGEN_DIR/music_config.toml"
  ok "Created $MATUGEN_DIR/music_config.toml"
fi
ok "Templates in $MATUGEN_DIR/templates"

fi

if $W_LATER; then
  echo "@@answers"
  IFS= read -r -u 3 W_ANSWERS || die "The setup window closed before the last steps."
  for pair in $W_ANSWERS; do
    case ${pair%%=*} in
      steps)    W_STEPS="$W_STEPS${pair#*=}," ;;
      hypr)     W_HYPR="${pair#*=}" ;;
      keys)     W_KEYS="${pair#*=}" ;;
      kitty)    [[ ${pair#*=} == 1 ]] && T_KITTY=true || T_KITTY=false ;;
      starship) [[ ${pair#*=} == 1 ]] && T_STAR=true || T_STAR=false ;;
      greeter)  [[ ${pair#*=} == 1 ]] && T_GREET=true || T_GREET=false ;;
    esac
  done
fi

# ── Hyprland config ───────────────────────────────────────────────────────────
if want hypr; then
group hypr
step "Hyprland config"
HYPR_OWN=false
[[ -f "$HYPR_DIR/hyprland.lua" ]] && HYPR_OWN=true
$WIZARD_RUN && [[ $W_HYPR == starter ]] && HYPR_OWN=false
if $HYPR_OWN; then
  info "Keeping your Hyprland config. Nebula only adds its own files in $HYPR_DIR/nebula/."
else
  hb=y
  if $ask && [[ -d "$HYPR_DIR" ]]; then
    echo -e "  Back up ${CYAN}$HYPR_DIR${RESET} before Nebula's starter config is copied in? [Y/n]"
    read -rp "   ❯ " hb
  fi
  if [[ -d "$HYPR_DIR" && "${hb,,}" != "n" ]]; then
    HYPR_BAK="$HYPR_DIR.bak.$(date +%s)"
    cp -a "$HYPR_DIR" "$HYPR_BAK"
    ok "Backed up to $HYPR_BAK"
  fi
  mkdir -p "$HYPR_DIR/lua"
  cp "$INSTALL_DIR/config/hypr/hyprland.lua" "$HYPR_DIR/"
  for f in "$INSTALL_DIR/config/hypr/lua/"*.lua; do
    [[ "$(basename "$f")" == "colors.lua" && -f "$HYPR_DIR/lua/colors.lua" ]] && continue
    cp "$f" "$HYPR_DIR/lua/"
  done
fi

mkdir -p "$HYPR_DIR/nebula"
KEYS_FILE="$HYPR_DIR/nebula/keybinds.lua"
KEYS_ON=true
if $HYPR_OWN && ! "$INSTALL_DIR/bin/nebula" hypr status "$KEYS_FILE" 2>/dev/null | grep -q '"required": true'; then
  KEYS_ON=false
fi
for f in "$INSTALL_DIR/config/hypr/nebula/"*.lua; do
  name="$(basename "$f")"
  if [[ "$name" == "keybinds.lua" ]]; then
    $KEYS_ON || continue
    head -n 1 "$KEYS_FILE" 2>/dev/null | grep -q "Written by Nebula" && continue
  fi
  if [[ -f "$HYPR_DIR/nebula/$name" ]] && ! cmp -s "$f" "$HYPR_DIR/nebula/$name" && ! shipped_lua "$name" "$HYPR_DIR/nebula/$name"; then
    cp "$HYPR_DIR/nebula/$name" "$HYPR_DIR/nebula/$name.bak"
    warn "You had changed nebula/$name. Your copy is kept as $HYPR_DIR/nebula/$name.bak"
  fi
  cp "$f" "$HYPR_DIR/nebula/"
done
[[ "$NEBULA_CMD" != "nebula" ]] && sed -i "s|\"nebula start|\"$NEBULA_CMD start|" "$HYPR_DIR/nebula/autostart.lua"
HYPR_FILES=(environment autostart rules)
$HYPR_OWN || HYPR_FILES+=(keybinds)
for name in "${HYPR_FILES[@]}"; do
  "$INSTALL_DIR/bin/nebula" hypr require "$HYPR_DIR/nebula/$name.lua" >/dev/null || warn "Could not add $name.lua to hyprland.lua"
done
if $HYPR_OWN; then
  if ! $KEYS_ON && $ask; then
    KEYS_TIP=2
    "$INSTALL_DIR/bin/nebula" keys list --json 2>/dev/null | grep -q '"stock": true' && KEYS_TIP=1
    echo -e "  Which shortcuts do you want?"
    echo -e "   ${CYAN}1${RESET}  Nebula's only  ${DIM}the ones in your Hyprland config are paused, not deleted${RESET}"
    echo -e "   ${CYAN}2${RESET}  Both           ${DIM}yours stay, Nebula's go on keys you don't use${RESET}"
    echo -e "   ${CYAN}3${RESET}  Only mine"
    read -rp "   ❯ [$KEYS_TIP] " k
    case "${k:-$KEYS_TIP}" in 1) W_KEYS=nebula ;; 2) W_KEYS=both ;; *) W_KEYS=mine ;; esac
  fi
  [[ "$W_KEYS" == 1 ]] && ! $KEYS_ON && W_KEYS=both
  case "$W_KEYS" in
    nebula|both|mine) use_keys ;;
    *) KEYS_TWICE="$("$INSTALL_DIR/bin/nebula" keys refresh 2>/dev/null)"
       [[ -z "$KEYS_TWICE" ]] || warn "These keys do two things, yours and Nebula's: $KEYS_TWICE. Pick one set in Settings › Keyboard & mouse › Shortcuts, or run: $NEBULA_CMD keys" ;;
  esac
fi
if $HYPR_OWN; then
  ok "nebula/ → $HYPR_DIR (your hyprland.lua now requires it)"
else
  ok "Starter hyprland.lua, lua/ and nebula/ → $HYPR_DIR"
fi

fi

if want keys; then
  group keys
  step "Shortcuts"
  [[ "$W_KEYS" == 1 ]] && W_KEYS=both
  case "$W_KEYS" in nebula|both|mine) use_keys ;; esac
fi

# ── terminal: kitty, starship, fastfetch greeter ─────────────────────────────
if want terminal; then
group terminal
step "Terminal: kitty, Starship, greeter"
KITTY_DIR="$XDG_CONFIG_HOME/kitty"
FETCH_DIR="$XDG_CONFIG_HOME/fastfetch"
kb=y
if $ask; then
  echo -e "  Back up ${CYAN}$KITTY_DIR${RESET}, ${CYAN}$FETCH_DIR${RESET} and ${CYAN}starship.toml${RESET} before Nebula's versions are copied in? [Y/n]"
  read -rp "   ❯ " kb
fi
if [[ "${kb,,}" != "n" ]]; then
  BAK_DIRS=()
  $T_KITTY && BAK_DIRS+=("$KITTY_DIR")
  $T_GREET && BAK_DIRS+=("$FETCH_DIR")
  for d in "${BAK_DIRS[@]}"; do
    [[ -d "$d" ]] || continue
    cp -a "$d" "$d.bak.$(date +%s)"
    ok "Backed up $d"
  done
  if $T_STAR && [[ -f "$XDG_CONFIG_HOME/starship.toml" ]]; then
    cp "$XDG_CONFIG_HOME/starship.toml" "$XDG_CONFIG_HOME/starship.toml.bak.$(date +%s)"
    ok "Backed up $XDG_CONFIG_HOME/starship.toml"
  fi
fi

if $T_KITTY; then
  mkdir -p "$KITTY_DIR"
  cp "$INSTALL_DIR/config/kitty/kitty.conf" "$KITTY_DIR/"
  [[ -f "$KITTY_DIR/colors.conf" ]] || cp "$INSTALL_DIR/config/kitty/colors.conf" "$KITTY_DIR/"
  ok "kitty.conf → $KITTY_DIR"
fi
if $T_GREET; then
  mkdir -p "$FETCH_DIR"
  install -m755 "$INSTALL_DIR/config/fastfetch/nebula-fetch" "$FETCH_DIR/nebula-fetch"
  ok "nebula-fetch → $FETCH_DIR"
fi
if $T_STAR; then
  cp "$INSTALL_DIR/config/starship.toml" "$XDG_CONFIG_HOME/starship.toml"
  ok "starship.toml → $XDG_CONFIG_HOME"
fi

FISH_CONF="$XDG_CONFIG_HOME/fish/config.fish"
GREETER="$FETCH_DIR/nebula-fetch"
if $T_GREET; then
for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
  [[ -f "$rc" ]] || continue
  extra=(); [[ "$rc" == *zshrc ]] && extra=("$XDG_CONFIG_HOME/zshrc")
  if grep -rqs "nebula-fetch" "$rc" "${extra[@]}"; then
    ok "Greeter already in $rc"
  else
    printf '\n# Nebula greeter\n[[ $- == *i* && -x "%s" ]] && "%s"\n' "$GREETER" "$GREETER" >> "$rc"
    ok "Greeter added to $rc"
  fi
done
if [[ -f "$FISH_CONF" ]] && ! grep -q "nebula-fetch" "$FISH_CONF"; then
  printf '\n# Nebula greeter\nstatus is-interactive; and test -x "%s"; and "%s"\n' "$GREETER" "$GREETER" >> "$FISH_CONF"
  ok "Greeter added to $FISH_CONF"
fi

fi

if $T_STAR; then
for sh in bash zsh; do
  rc="$HOME/.${sh}rc"
  [[ -f "$rc" ]] || continue
  extra=(); [[ "$sh" == zsh ]] && extra=("$XDG_CONFIG_HOME/zshrc")
  if grep -rqs "starship init" "$rc" "${extra[@]}"; then
    ok "Starship already started in $rc"
  else
    printf '\n# Starship prompt\ncommand -v starship >/dev/null && eval "$(starship init %s)"\n' "$sh" >> "$rc"
    ok "Starship added to $rc"
  fi
done
if [[ -f "$FISH_CONF" ]] && ! grep -q "starship init" "$FISH_CONF"; then
  printf '\n# Starship prompt\nstatus is-interactive; and command -q starship; and starship init fish | source\n' >> "$FISH_CONF"
  ok "Starship added to $FISH_CONF"
fi

fi
fi

# ── login screen: greetd with Nebula's greeter ───────────────────────────────
T_LOGIN=false
if $WIZARD_RUN; then
  want login && T_LOGIN=true
elif [[ $MODE == full ]] && $ask; then
  CUR_DM=""
  [[ -e /etc/systemd/system/display-manager.service ]] && CUR_DM="$(basename "$(readlink -f /etc/systemd/system/display-manager.service)" .service)"
  echo -e "\n  Use Nebula's login screen (greetd)?${CUR_DM:+ It replaces ${CYAN}$CUR_DM${RESET} from the next boot.} [y/N]"
  read -rp "   ❯ " lg
  [[ "${lg,,}" == "y" ]] && T_LOGIN=true
fi
if $T_LOGIN; then
  group login
  TOTAL_STEPS=$((TOTAL_STEPS + 1))
  step "Login screen"
  install_pkgs greetd sway
  v "$INSTALL_DIR/bin/nebula" greeter enable && ok "Nebula's login screen is set up for the next boot"
fi

# ── done ──────────────────────────────────────────────────────────────────────
if $WIZARD_RUN || $UPDATE; then
  clear_pending
fi
if $WIZARD_RUN; then
  echo "@@done"
  exit 0
fi
if $UPDATE; then
  echo ""
  echo -e "${GREEN}${BOLD}  ✓  Nebula updated${RESET}  ${DIM}to $(git -C "$INSTALL_DIR" log -1 --format='%h  %cd' --date=format:'%Y-%m-%d %H:%M' 2>/dev/null)${RESET}"
  if [[ ${#WARNINGS[@]} -gt 0 ]]; then
    for w in "${WARNINGS[@]}"; do echo -e "   ${YELLOW}▲${RESET} ${DIM}${w}${RESET}"; done
  fi
  echo ""
  exit 0
fi
ELAPSED=$((SECONDS - START_TS))

echo ""
echo -e "${GREEN}${BOLD}  ✓  Nebula installed${RESET}  ${DIM}in $((ELAPSED / 60))m $((ELAPSED % 60))s${RESET}"
echo -e "${DIM}  ${RULE}${RESET}"
echo ""
echo -e "  ${BOLD}launch${RESET}      ${CYAN}nebula start${RESET}"
echo -e "  ${BOLD}wallpapers${RESET}  ${CYAN}~/wallpaper/${RESET}"
echo -e "  ${BOLD}remove${RESET}      ${CYAN}nebula uninstall${RESET}"
echo ""
echo -e "  ${DIM}Reload your shell (or log out and back in) to pick up NEBULA_VENV${RESET}"
echo -e "  ${DIM}and QML_IMPORT_PATH.${RESET}"
echo ""
echo -e "${DIM}  ${RULE}${RESET}"
if $HYPR_OWN; then
  echo -e "  ${BOLD}Hyprland${RESET}    ${CYAN}$HYPR_DIR/nebula/${RESET}  ${DIM}(your hyprland.lua is unchanged apart from the require lines)${RESET}"
else
  echo -e "  ${BOLD}Hyprland${RESET}    ${CYAN}$HYPR_DIR/${RESET}  ${DIM}(starter hyprland.lua, lua/, nebula/)${RESET}"
fi
echo -e "  ${DIM}Hyprland pages in Settings are off until you turn them on in Settings › Features.${RESET}"
echo -e "  ${DIM}Log out and back in to start Nebula with Hyprland.${RESET}"
echo ""
echo -e "  ${YELLOW}Nebula needs Hyprland 0.56+ with a Lua config.${RESET} ${DIM}hyprland.conf is not supported.${RESET}"
echo ""

if [[ ${#WARNINGS[@]} -gt 0 ]]; then
  echo -e "${DIM}  ${RULE}${RESET}"
  echo -e "  ${YELLOW}${BOLD}${#WARNINGS[@]} warning(s) during install${RESET}"
  echo ""
  for w in "${WARNINGS[@]}"; do
    echo -e "   ${YELLOW}▲${RESET} ${DIM}${w}${RESET}"
  done
  echo ""
fi
