#!/bin/bash
# Adds Gentoo's Calamares installer to a running LiveGUI USB and opens it.
# Run from the LiveGUI desktop: sudo bash start-gui-installer.sh

set -Eeuo pipefail
trap 'printf "\nSetup stopped at line %s. Nothing on your disks was changed.\n" "$LINENO" >&2' ERR

readonly CONF=/etc/calamares
readonly MIN_RAM_KB=7000000

say() { printf '\n>>> %s\n' "$*"; }
die() { printf 'Error: %s\n' "$*" >&2; exit 1; }

# Large C++ builds need about 2 GB of memory per parallel job.
safe_jobs() {
    local jobs ram_jobs
    jobs=$(nproc)
    ram_jobs=$(awk '/^MemTotal/ {print int($2 / 2000000)}' /proc/meminfo)
    ((ram_jobs >= 1)) || ram_jobs=1
    ((jobs <= ram_jobs)) || jobs=$ram_jobs
    echo "$jobs"
}

check_environment() {
    [[ $EUID -eq 0 ]] || die "run this with sudo."
    [[ -d /run/rootfsbase ]] || die "this is not the Gentoo LiveGUI USB."
    [[ -d /sys/firmware/efi ]] || die "not booted in UEFI mode. Pick the 'UEFI:' entry in the boot menu."
    (($(awk '/^MemTotal/ {print $2}' /proc/meminfo) >= MIN_RAM_KB)) ||
        die "the installer is built in memory and needs a PC with 8 GB of RAM."
    curl -fsSI --max-time 20 -o /dev/null https://distfiles.gentoo.org/ ||
        die "no internet. Connect using the network icon in the taskbar."
}

install_calamares() {
    say "Downloading Gentoo's package list"
    emerge-webrsync -q

    say "Installing Calamares (it has to be compiled, so this takes a while)"
    mkdir -p /etc/portage/package.use
    cat >/etc/portage/package.use/calamares <<'EOF'
app-admin/calamares livecd
dev-libs/libpwquality python
sys-boot/grub mount
EOF
    getuto
    MAKEOPTS="-j$(safe_jobs)" FEATURES="getbinpkg binpkg-request-signature" \
        emerge --noreplace --quiet-build=y app-misc/calamares-gentoo-livecd
}

# Runs inside the new system, before the installer adds the kernel.
# Calamares expands ${...} itself, so these commands must not use shell variables.
# The live USB allows sudo and disk tools without a password, and those settings
# get copied too.
# Only the Live CD stage has sudo at this point, so a missing sudoers file means
# another stage was picked. Going on would give a system with no desktop or sudo.
write_binary_package_step() {
    cat >"$CONF/modules/shellprocess-binpkg.conf" <<EOF
---
dontChroot: false
timeout: 300
script:
  - "if ! test -f /etc/sudoers; then echo 'Wrong stage selected. Choose Live CD (unsafe).'; exit 1; fi"
  - "sed -i 's/^MAKEOPTS=.*/MAKEOPTS=\"-j$(safe_jobs)\"/' /etc/portage/make.conf"
  - "echo 'FEATURES=\"getbinpkg binpkg-request-signature\"' >> /etc/portage/make.conf"
  - "getuto"
  - "sed -i '/^%wheel/s/NOPASSWD: //' /etc/sudoers"
  - "rm -f /etc/polkit-1/rules.d/livegui-root-tools.rules"
EOF
}

adjust_settings() {
    say "Applying settings"
    write_binary_package_step
    if ! grep -q 'shellprocess@binpkg' "$CONF/settings.conf"; then
        sed -i \
            -e 's/^sequence:$/instances:\n- id: binpkg\n  module: shellprocess\n  config: shellprocess-binpkg.conf\n\nsequence:/' \
            -e 's/^  - downloadstage3$/  - downloadstage3\n  - shellprocess@binpkg/' \
            "$CONF/settings.conf"
    fi
    [[ $(grep -c 'shellprocess@binpkg\|^- id: binpkg' "$CONF/settings.conf") -eq 2 ]] ||
        die "Gentoo changed its installer settings; this script needs an update."

    # The default check looks up example.com, which some routers do not resolve.
    if ! grep -q 'internetCheckUrl' "$CONF/modules/welcome.conf"; then
        sed -i 's|^requirements:$|&\n    internetCheckUrl: https://distfiles.gentoo.org/|' \
            "$CONF/modules/welcome.conf"
    fi

    # Members of "disk" can read and overwrite whole drives without a password.
    sed -i '/^ *- disk$/d' "$CONF/modules/users.conf"
    # The base system step has already downloaded the package list.
    sed -i 's/^update_db: true/update_db: false/' "$CONF/modules/gentoopkg.conf"
}

# In testing, "Erase disk" was missing while old swap on the target disk was in use.
# This runs after the build, which may need the swap.
disable_swap() {
    say "Turning off swap"
    swapoff -a ||
        printf 'Warning: some swap is still on. If "Erase disk" is missing, run: sudo swapoff -a\n' >&2
}

main() {
    check_environment
    install_calamares
    adjust_settings
    disable_swap
    say "Ready. Open 'Install Gentoo' from the application menu."
    cat <<'EOF'

IMPORTANT: YOU MUST CHOOSE THE LIVE CD STAGE

  1. On the "Select Stage" page, open "Select Architecture".
  2. Pick "Live CD (unsafe)", the last one in the list.
  3. Check that the page shows:
         Selected: livecd
         Status: LiveCD mode

Do not pick amd64. It downloads a basic system with no desktop and no sudo,
and the install stops with an error after your disk has been erased.

Do not name your user 'gentoo'; that account gets deleted.
EOF
}

main
