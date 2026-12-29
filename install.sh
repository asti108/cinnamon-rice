#!/bin/bash
# cinnamon-rice installer - Linux Mint 22.x Cinnamon (X11). Run as your normal user:
#
#   ./install.sh                 checks + apt packages (sudo asked once), then builds Quickshell
#                                in the background (~10-20 min, ~400 MB download). You get a
#                                desktop notification when it is ready.
#   ./install.sh --foreground    same, but the build runs in this terminal
#
# Nothing on your desktop changes until you run `rice enable` (it waits for the build if needed).
# Progress: rice log install      Undo everything: rice uninstall
set -euo pipefail

SRC="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
DEST="${RICE_DEST:-/home/Userscripts/cinnamon-rice}"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/rice"
LOGS="$STATE/logs"
LOG="$LOGS/install.log"
mkdir -p "$LOGS"

say()  { printf '\033[1;33m==>\033[0m %s\n' "$*"; }
note() { printf '    %s\n' "$*"; }
die()  { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

# =============================================================================== build stage
# Runs detached (systemd-run --user) or in the foreground. Everything goes to $LOG.
build_stage() {
    set -euo pipefail
    exec >>"$LOG" 2>&1
    echo "=== $(date '+%F %T') build started"
    # shellcheck disable=SC1091
    . "$DEST/build/versions.env"
    RT="$DEST/runtime"
    WORK="$RT/work"
    export MAMBA_ROOT_PREFIX="$RT/mamba"
    MM="$RT/micromamba"
    HASH=$(lock_hash)
    # conda environments must stay where they were created, so each version gets its own
    # folder and runtime/env is a symlink that is switched only once everything works
    NEW="$RT/env-$HASH"
    trap 'echo "=== $(date "+%F %T") BUILD FAILED (line $LINENO) - nothing on your desktop was changed"; notify-send -i dialog-error "cinnamon-rice" "Build failed - see: rice log install" 2>/dev/null || true; rm -rf "$NEW" "$RT/build-env" "$WORK" "$RT/mamba" "$MM" "$RT/.building"; exit 1' ERR
    mkdir -p "$RT"
    touch "$RT/.building"
    rm -rf "$WORK" "$RT/build-env" "$NEW"
    mkdir -p "$WORK"

    echo "--- micromamba"
    curl -fsSL --retry 3 -o "$MM.tmp" "$MICROMAMBA_URL" || true
    if ! echo "$MICROMAMBA_SHA256  $MM.tmp" | sha256sum -c - 2>/dev/null; then
        # the GitHub release file was replaced upstream: conda-forge still has the pinned binary
        v=$(printf '%s' "$MICROMAMBA_URL" | sed 's|.*/download/\([^/]*\)/.*|\1|')
        echo "    release file differs from the pinned one, using conda-forge's micromamba-$v"
        curl -fsSL --retry 3 "https://conda.anaconda.org/conda-forge/linux-64/micromamba-$v.tar.bz2" | tar -xjO -f - bin/micromamba >"$MM.tmp"
        echo "$MICROMAMBA_SHA256  $MM.tmp" | sha256sum -c -
    fi
    mv -f "$MM.tmp" "$MM"
    chmod +x "$MM"

    echo "--- runtime environment (Qt 6.10.1 from conda-forge, exact pinned packages)"
    "$MM" create -y -q -p "$NEW" --file "$DEST/build/runtime.lock"
    echo "--- build environment (same packages + compilers)"
    "$MM" create -y -q -p "$RT/build-env" --file "$DEST/build/build.lock"

    echo "--- Quickshell $QS_TAG source"
    git -c advice.detachedHead=false clone -q --depth 1 --branch "$QS_TAG" "$QS_REPO" "$WORK/quickshell"
    got=$(git -C "$WORK/quickshell" rev-parse HEAD)
    [ "$got" = "$QS_COMMIT" ] || { echo "source commit $got does not match pinned $QS_COMMIT"; false; }

    echo "--- compiling (nice 19, $(nproc) jobs)"
    B="$RT/build-env"
    (
        export PATH="$B/bin:$PATH" PKG_CONFIG_PATH="$B/lib/pkgconfig:$B/share/pkgconfig" CMAKE_PREFIX_PATH="$B"
        cmake -GNinja -S "$WORK/quickshell" -B "$WORK/build" \
            -DCMAKE_BUILD_TYPE=Release \
            -DCMAKE_C_COMPILER="$B/bin/x86_64-conda-linux-gnu-gcc" \
            -DCMAKE_CXX_COMPILER="$B/bin/x86_64-conda-linux-gnu-g++" \
            -DCMAKE_EXE_LINKER_FLAGS="-Wl,-rpath-link,$B/lib" \
            -DCMAKE_INSTALL_PREFIX="$NEW" \
            -DCMAKE_INSTALL_RPATH="$NEW/lib" \
            -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON \
            -DDISTRIBUTOR="cinnamon-rice (conda-forge Qt 6.10.1)" \
            -DDISTRIBUTOR_DEBUGINFO_AVAILABLE=NO \
            -DCRASH_HANDLER=OFF -DUSE_JEMALLOC=OFF -DWAYLAND=OFF -DX11=ON \
            -DSERVICE_PIPEWIRE=OFF -DSERVICE_PAM=OFF -DSERVICE_POLKIT=OFF -DSERVICE_GREETD=OFF
        nice -n 19 cmake --build "$WORK/build" -j "$(nproc)"
    )

    echo "--- installing"
    install -m 755 "$WORK/build/src/quickshell" "$NEW/bin/quickshell"
    ln -sfn quickshell "$NEW/bin/qs"
    "$B/bin/x86_64-conda-linux-gnu-strip" --strip-unneeded "$NEW/bin/quickshell" || true

    echo "--- checking the binary"
    if ldd "$NEW/bin/quickshell" | grep -E "not found|build-env"; then
        echo "quickshell links against missing or temporary libraries"; false
    fi
    "$NEW/bin/quickshell" --version
    # Qt must find its plugins in this environment (a moved conda env would point elsewhere)
    [ -f "$NEW/lib/qt6/plugins/platforms/libqxcb.so" ] || { echo "Qt xcb plugin missing"; false; }
    grep -q "$NEW" "$NEW/bin/qt6.conf" 2>/dev/null || { echo "Qt prefix does not point to $NEW"; false; }

    echo "--- switching runtime/env to the new build"
    [ -d "$RT/env" ] && [ ! -L "$RT/env" ] && rm -rf "$RT/env"
    ln -sfn "env-$HASH" "$RT/env.tmp"
    mv -Tf "$RT/env.tmp" "$RT/env"
    printf 'QS_COMMIT=%s\nLOCK_SHA256=%s\nBUILT=%s\n' "$QS_COMMIT" "$HASH" "$(date '+%F %T')" >"$RT/BUILD-INFO"
    rm -f "$RT/.building"
    trap - ERR

    # a running shell keeps using the old files: let its supervisor restart it on the new build
    # (not `rice restart` - processes started from this build service would die with it)
    if pkill -u "$(id -u)" -f "runtime/env/bin/quickshell -c rice"; then
        sleep 4
    fi

    echo "--- cleaning up temporary files and older builds"
    rm -rf "$WORK" "$B" "$MAMBA_ROOT_PREFIX" "$MM"
    for old in "$RT"/env-*; do
        [ "$old" = "$NEW" ] || rm -rf "$old"
    done
    du -sh "$NEW" | sed 's/^/runtime size: /'
    echo "=== $(date '+%F %T') build finished OK. Switch the desktop over with: rice enable"
    notify-send -i emblem-default "cinnamon-rice" "Ready. Run  rice enable  when it suits you." 2>/dev/null || true
    return 0
}

lock_hash() {
    cat "$DEST/build/versions.env" "$DEST/build/runtime.lock" "$DEST/build/build.lock" | sha256sum | cut -c1-12
}

if [ "${1:-}" = "--stage-build" ]; then
    DEST="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
    build_stage
    exit $?
fi

# =============================================================================== preflight
FOREGROUND=0
[ "${1:-}" = "--foreground" ] && FOREGROUND=1
[ "$(id -u)" -ne 0 ] || die "run this as your normal user, not root (it asks for sudo itself)"

say "Checking the system"
# read os-release as data, never source it: a single unquoted value with a space in it
# (seen on a real Mint install) makes `. /etc/os-release` run a word as a command
osr() {
    local f v
    for f in ${RICE_OS_RELEASE:-/etc/os-release /usr/lib/os-release}; do
        [ -r "$f" ] || continue
        v=$(grep -m1 "^$1=" "$f" | cut -d= -f2-) || v=""
        v=${v#[\"\']}; v=${v%[\"\']}
        printf '%s' "$v"
        return 0
    done
}
PRETTY_NAME=$(osr PRETTY_NAME)
UBUNTU_CODENAME=$(osr UBUNTU_CODENAME)
if [ -z "$UBUNTU_CODENAME" ] && [ -r /etc/upstream-release/lsb-release ]; then
    UBUNTU_CODENAME=$(sed -n 's/^DISTRIB_CODENAME=//p' /etc/upstream-release/lsb-release | head -1) || UBUNTU_CODENAME=""
fi
note "${PRETTY_NAME:-unknown system} (base: ${UBUNTU_CODENAME:-?})"
[ "${UBUNTU_CODENAME:-}" = "noble" ] || note "WARNING: tested on Mint 22.x (Ubuntu 24.04 'noble'); continuing anyway"
command -v cinnamon >/dev/null || die "Cinnamon is not installed"
if [ "${XDG_SESSION_TYPE:-x11}" != "x11" ]; then
    note "WARNING: this session is ${XDG_SESSION_TYPE}. The rice needs the normal Cinnamon (X11) session -"
    note "         choose it on the login screen before running 'rice enable'."
fi
[ "$(uname -m)" = "x86_64" ] || die "only x86_64 is supported"

# disk space: the build needs ~5 GB temporarily, ~0.8 GB stays
CHECK_DIR="$(dirname "$DEST")"
[ -d "$CHECK_DIR" ] || CHECK_DIR="/home"
free_kb=$(df -Pk "$CHECK_DIR" | awk 'NR==2 {print $4}')
note "free space on $(df -P "$CHECK_DIR" | awk 'NR==2 {print $6}'): $((free_kb / 1024 / 1024)) GB"
[ "$free_kb" -gt $((5 * 1024 * 1024)) ] || die "need at least 5 GB free for the build (under 1 GB stays afterwards)"

say "Installing packages (sudo)"
PKGS="git curl ca-certificates python3-xlib python3-gi gir1.2-glib-2.0 gir1.2-gtk-3.0 dconf-cli zenity pulseaudio-utils xdotool libnotify-bin fontconfig network-manager x11-utils xdg-utils libgtk-3-bin"
missing=$(for p in $PKGS; do [ "$(dpkg-query -W -f='${Status}' "$p" 2>/dev/null)" = "install ok installed" ] || echo "$p"; done | xargs)
if [ -n "$missing" ]; then
    note "installing: $missing  (apt output below; a slow mirror can take a few minutes)"
    # straight from the current package lists first; refresh them only if that fails
    # shellcheck disable=SC2086
    if ! sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q $missing; then
        note "refreshing package lists and trying again"
        sudo apt-get update -q || true
        # shellcheck disable=SC2086
        sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q $missing
    fi
else
    note "all present"
fi

say "Placing files in $DEST"
if [ ! -d "$DEST" ] && ! mkdir -p "$DEST" 2>/dev/null; then
    # /home/Userscripts is not writable for you: create only our own folder, owned by you
    sudo install -d -o "$(id -u)" -g "$(id -g)" "$DEST"
fi
[ -w "$DEST" ] || die "$DEST is not writable for $(id -un)"
if [ "$SRC" != "$DEST" ]; then
    # keep an already built runtime, replace everything else
    # GNU tar replaces existing files (unlink + create) instead of rewriting them in place, so a
    # running build or rice keeps reading its own copy
    (cd "$SRC" && tar --exclude=./runtime --exclude=./.git --exclude=./ml4w -cf - .) | (cd "$DEST" && tar -xf -)
fi
chmod +x "$DEST"/install.sh "$DEST"/uninstall.sh "$DEST"/bin/* "$DEST"/cinnamon/rice-cinnamon

say "Linking config"
mkdir -p "$HOME/.config/quickshell" "$HOME/.config/rice" "$STATE" "$HOME/.local/bin"
if [ -e "$HOME/.config/quickshell/rice" ] && [ ! -L "$HOME/.config/quickshell/rice" ]; then
    die "$HOME/.config/quickshell/rice exists and is not ours - move it away and re-run"
fi
ln -sfn "$DEST/quickshell" "$HOME/.config/quickshell/rice"
ln -sfn "$DEST/bin/rice" "$HOME/.local/bin/rice"
# icon theme for app icons in the launcher/tray = the one the rice selects (or your current one)
icon_theme=""
for t in Mint-Y-Orange Mint-Y-Sand Mint-Y; do [ -d "/usr/share/icons/$t" ] && { icon_theme=$t; break; }; done
[ -n "$icon_theme" ] || icon_theme=$(gsettings get org.cinnamon.desktop.interface icon-theme 2>/dev/null | tr -d "'")
[ -n "$icon_theme" ] && sed -i "s|^//@ pragma IconTheme .*|//@ pragma IconTheme $icon_theme|" "$DEST/quickshell/shell.qml"
if [ ! -f "$HOME/.config/rice/rice.json" ]; then
    term=x-terminal-emulator
    command -v alacritty >/dev/null && term=alacritty
    cat >"$HOME/.config/rice/rice.json" <<EOF
{
  "terminal": "$term",
  "fileManager": "nemo",
  "clock24h": true,
  "media": { "musicDir": "~/Music", "videoDir": "~/Videos" },
  "desktop": { "widgets": true },
  "trilium": { "url": "", "inboxTitle": "Desktop inbox" }
}
EOF
    note "created ~/.config/rice/rice.json (terminal: $term)"
fi
[ -f "$HOME/.config/rice/wm.json" ] || cp "$DEST/share/wm.json.example" "$HOME/.config/rice/wm.json"

say "Fonts"
if fc-list : family 2>/dev/null | grep -i "JetBrainsMono Nerd Font" >/dev/null; then
    note "JetBrainsMono Nerd Font already installed"
else
    # shellcheck disable=SC1091
    . "$DEST/build/versions.env"
    tmp=$(mktemp -d)
    curl -fsSL --retry 3 -o "$tmp/f.tar.xz" "$FONT_URL"
    echo "$FONT_SHA256  $tmp/f.tar.xz" | sha256sum -c - >/dev/null || die "font download checksum mismatch"
    mkdir -p "$HOME/.local/share/fonts/JetBrainsMonoNerd"
    tar -xJf "$tmp/f.tar.xz" -C "$HOME/.local/share/fonts/JetBrainsMonoNerd" --wildcards '*.ttf'
    touch "$HOME/.local/share/fonts/JetBrainsMonoNerd/.installed-by-cinnamon-rice"
    rm -rf "$tmp"
    fc-cache -f >/dev/null
    note "installed JetBrainsMono Nerd Font"
fi

# =============================================================================== build
. "$DEST/build/versions.env"
want=$(lock_hash)
if [ -x "$DEST/runtime/env/bin/quickshell" ] && grep -q "LOCK_SHA256=$want" "$DEST/runtime/BUILD-INFO" 2>/dev/null; then
    say "Quickshell is already built for this version - skipping the build"
    if pgrep -u "$(id -u)" -f "bin/rice-session" >/dev/null; then
        note "the rice is running - restarting it with the updated files"
        { "$DEST/bin/rice" restart || true; } | sed 's/^/    /'
    else
        note "Next: rice enable"
    fi
    exit 0
fi

if pgrep -u "$(id -u)" -f "install.sh --stage-build" >/dev/null; then
    say "A build is already running"
    note "progress:  rice log -f install"
    exit 0
fi
: >"$LOG"
if [ $FOREGROUND = 1 ]; then
    say "Building Quickshell here (log: $LOG)"
    "$DEST/install.sh" --stage-build &
    pid=$!
    tail -n +1 -f "$LOG" --pid=$pid
    wait $pid
else
    say "Building Quickshell in the background"
    systemctl --user reset-failed cinnamon-rice-build.service 2>/dev/null || true
    if systemd-run --user --quiet --collect --unit=cinnamon-rice-build \
        --setenv=DISPLAY="${DISPLAY:-:0}" --setenv=DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-}" \
        --setenv=HOME="$HOME" --setenv=XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}" \
        "$DEST/install.sh" --stage-build; then
        note "started (user service cinnamon-rice-build)"
    else
        note "systemd-run unavailable, starting with nohup"
        nohup "$DEST/install.sh" --stage-build >/dev/null 2>&1 &
    fi
    note "progress:  rice log -f install      (or: tail -f $LOG)"
    note "when done you get a notification; then run:  rice enable   (it also waits if the build is still running)"
fi
