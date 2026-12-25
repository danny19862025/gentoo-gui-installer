#!/bin/bash
# Guided Gentoo installer: 64-bit UEFI PC, whole disk, OpenRC, KDE Plasma, prebuilt packages.
# Run as root from the official Gentoo live USB: bash gentoo-install.sh
#
# WARNING: this ERASES the disk you choose, and it has NOT been tested.

set -Eeuo pipefail

readonly MIRROR=https://distfiles.gentoo.org/releases/amd64/autobuilds
readonly KEYRING=/usr/share/openpgp-keys/gentoo-release.asc
readonly TARGET=/mnt/gentoo
readonly STATE=/var/lib/gentoo-install
readonly MIN_DISK_GB=40
readonly SWAP_SIZE=8G

CURRENT_STEP=startup

say() { printf '\n>>> %s\n' "$*"; }
warn() { printf 'Warning: %s\n' "$*" >&2; }
die() { printf 'Error: %s\n' "$*" >&2; exit 1; }

on_error() {
    local status=$?
    printf '\nThe install stopped during "%s" (line %s).\n' "$CURRENT_STEP" "$1" >&2
    printf 'Fix the problem shown above, then run this script again.\n' >&2
    exit "$status"
}
trap 'on_error $LINENO' ERR

# Steps are called as plain commands because bash ignores "set -e" inside
# functions used in a condition or before || and &&.
run_step() {
    local step=$1 marker=$2/done-$1
    if [[ -e $marker ]]; then
        say "Already done: $step"
        return
    fi
    CURRENT_STEP=$step
    say "Step: $step"
    "$step"
    touch "$marker"
}

check_environment() {
    [[ $EUID -eq 0 ]] || die "run this as root."
    [[ $(uname -m) == x86_64 ]] || die "this script only supports 64-bit Intel/AMD PCs."
    [[ -r $KEYRING ]] || die "Gentoo's release keys are missing. Boot the official Gentoo live USB."
    [[ $(cat /sys/firmware/efi/fw_platform_size 2>/dev/null) == 64 ]] ||
        die "not booted in 64-bit UEFI mode. Pick the entry starting with 'UEFI:' in the boot menu."

    local secure_boot=/sys/firmware/efi/efivars/SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c
    if [[ -r $secure_boot && $(od -An -tu1 -j4 -N1 "$secure_boot" | tr -d ' ') == 1 ]]; then
        die "Secure Boot is on. Turn it off in the firmware settings, or the new system will not start."
    fi

    curl -fsSI --max-time 20 -o /dev/null "$MIRROR/" ||
        die "cannot reach distfiles.gentoo.org. Connect first (for Wi-Fi, run 'nmtui') and check the date with 'date'."

    if command -v chronyd >/dev/null && ! timeout 30 chronyd -q 'pool pool.ntp.org iburst' &>/dev/null; then
        warn "could not sync the clock. Current time: $(date)"
    fi
}

partition() {
    if [[ $1 == *[0-9] ]]; then echo "$1p$2"; else echo "$1$2"; fi
}

mount_target() {
    mkdir -p "$TARGET"
    mount "$(partition "$DISK" 2)" "$TARGET"
    mkdir -p "$TARGET/efi"
    mount "$(partition "$DISK" 1)" "$TARGET/efi"
}

unmount_target() {
    if [[ -e $TARGET/swapfile ]] && grep -q "^$TARGET/swapfile " /proc/swaps; then
        swapoff "$TARGET/swapfile"
    fi
    if mountpoint -q "$TARGET"; then
        sync
        # Lazy, because gpg-agent processes started in the chroot can hold it open.
        umount -Rl "$TARGET"
    fi
}

# Looks for a half-finished install and loads its answers if the user resumes it.
resume_previous() {
    local root reply found
    mkdir -p "$TARGET"
    for root in $(lsblk -rno PATH,PARTLABEL | awk '$2 == "gentoo-root" {print $1}'); do
        mount "$root" "$TARGET" 2>/dev/null || continue
        found=no
        [[ -f $TARGET$STATE/answers ]] && found=yes
        if [[ $found == yes ]]; then
            read -rp "Unfinished install found on $root. Continue it? [Y/n] " reply
            if [[ ! $reply =~ ^[Nn] ]]; then
                # shellcheck source=/dev/null
                source "$TARGET$STATE/answers"
                DISK=/dev/$(lsblk -no PKNAME "$root")
                umount "$TARGET"
                return 0
            fi
        fi
        umount "$TARGET"
    done
    return 1
}

list_disks() {
    local disk size
    while read -r disk size; do
        ((size >= MIN_DISK_GB * 1000 ** 3)) || continue
        # A mounted partition or an ISO image means this is the live USB or in use.
        lsblk -nro MOUNTPOINT,FSTYPE "$disk" | grep -qE '/|SWAP|iso9660' && continue
        echo "$disk"
    done < <(lsblk -bdnro PATH,SIZE,TYPE,RO | awk '$3 == "disk" && $4 == 0 {print $1, $2}')
}

ask_disk() {
    local disks
    mapfile -t disks < <(list_disks)
    ((${#disks[@]})) || die "no unused disk of at least $MIN_DISK_GB GB found."

    say "Disks you can install to"
    lsblk -dno NAME,SIZE,TRAN,MODEL "${disks[@]}"
    PS3="Install to which disk? (number) "
    select DISK in "${disks[@]}"; do
        [[ -n $DISK ]] && break
    done
    [[ -n ${DISK:-} ]] || die "no disk chosen."
}

# ask VARIABLE "question" "default" "regex the answer must match"
ask() {
    local reply
    while true; do
        read -rp "$2${3:+ [$3]}: " reply
        reply=${reply:-$3}
        [[ $reply =~ $4 ]] && break
        echo "That is not valid, try again."
    done
    printf -v "$1" '%s' "$reply"
}

ask_password() {
    local first second
    while true; do
        read -rsp "Password for $2: " first; echo
        read -rsp "Same password again: " second; echo
        [[ -n $first && $first == "$second" ]] && break
        echo "Empty or not matching, try again."
    done
    printf -v "$1" '%s' "$(openssl passwd -6 -stdin <<<"$first")"
}

ask_questions() {
    ask_disk
    ask HOSTNAME_NEW "Computer name" gentoo '^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$'
    while true; do
        ask USERNAME "Your username (lowercase)" "" '^[a-z][a-z0-9_-]{0,30}$'
        # System account names would clash with accounts Gentoo already ships.
        getent passwd "$USERNAME" >/dev/null || break
        echo "That name is reserved, pick another."
    done
    ask_password USER_HASH "$USERNAME"
    ask_password ROOT_HASH "root (the administrator account)"
    ask TIMEZONE "Timezone, like Europe/London" UTC '^[A-Za-z0-9_+-]+(/[A-Za-z0-9_+-]+)*$'
}

confirm_wipe() {
    local reply name=${DISK#/dev/}
    say "Everything on this disk will be permanently erased"
    lsblk -o NAME,SIZE,FSTYPE,LABEL,MODEL "$DISK"
    echo
    read -rp "Type $name to erase it and start, or anything else to quit: " reply
    [[ $reply == "$name" ]] || die "cancelled. Nothing was changed."
}

prepare_disk() {
    CURRENT_STEP=prepare_disk
    local esp root part
    esp=$(partition "$DISK" 1)
    root=$(partition "$DISK" 2)

    for part in $(lsblk -nrpo NAME,TYPE "$DISK" | awk '$2 == "part" {print $1}'); do
        wipefs -aq "$part"
    done
    wipefs -aq "$DISK"
    sfdisk --quiet "$DISK" <<'EOF'
label: gpt
size=1GiB, type=U, name="gentoo-esp"
type=L, name="gentoo-root"
EOF
    udevadm settle
    mkfs.vfat -F 32 -n EFI "$esp"
    mkfs.ext4 -Fq -L gentoo "$root"

    mount_target
    install -d -m 700 "$TARGET$STATE"
    local var
    for var in HOSTNAME_NEW USERNAME USER_HASH ROOT_HASH TIMEZONE; do
        printf '%s=%q\n' "$var" "${!var}"
    done >"$TARGET$STATE/answers"
}

install_base_system() {
    local work=$TARGET$STATE/stage3 path
    rm -rf "$work"
    install -d -m 700 "$work" "$work/gnupg"

    # This keyring holds only Gentoo's release keys, so any valid signature is theirs.
    gpg --homedir "$work/gnupg" --quiet --import "$KEYRING"
    curl -fsSL --retry 5 -o "$work/latest.txt" "$MIRROR/latest-stage3-amd64-desktop-openrc.txt"
    gpg --homedir "$work/gnupg" --output "$work/latest" --decrypt "$work/latest.txt"
    path=$(awk '$1 ~ /\.tar\.xz$/ {print $1; exit}' "$work/latest")
    [[ -n $path ]] || die "could not find the base system in Gentoo's download list."

    curl -fL --retry 5 -o "$work/stage3.tar.xz" "$MIRROR/$path"
    curl -fsSL --retry 5 -o "$work/stage3.tar.xz.asc" "$MIRROR/$path.asc"
    gpg --homedir "$work/gnupg" --verify "$work/stage3.tar.xz.asc" "$work/stage3.tar.xz"

    echo "Unpacking the base system..."
    tar xpf "$work/stage3.tar.xz" --xattrs-include='*.*' --numeric-owner -C "$TARGET"
    gpgconf --homedir "$work/gnupg" --kill all
    rm -rf "$work"
}

write_fstab() {
    local esp_uuid root_uuid
    esp_uuid=$(blkid -s UUID -o value "$(partition "$DISK" 1)")
    root_uuid=$(blkid -s UUID -o value "$(partition "$DISK" 2)")
    cat >"$TARGET/etc/fstab" <<EOF
UUID=$root_uuid  /      ext4  noatime     0 1
UUID=$esp_uuid  /efi   vfat  umask=0077  0 2
/swapfile  none   swap  sw          0 0
EOF
    rm -f "$TARGET/swapfile"
    fallocate -l "$SWAP_SIZE" "$TARGET/swapfile"
    chmod 600 "$TARGET/swapfile"
    mkswap "$TARGET/swapfile"
}

enter_new_system() {
    CURRENT_STEP=enter_new_system
    swapon "$TARGET/swapfile"
    rm -f "$TARGET/etc/resolv.conf"
    cp --dereference /etc/resolv.conf "$TARGET/etc/resolv.conf"
    mount --types proc /proc "$TARGET/proc"
    local dir
    for dir in sys dev run; do
        mount --rbind "/$dir" "$TARGET/$dir"
        mount --make-rslave "$TARGET/$dir"
    done
    install -m 700 "$0" "$TARGET$STATE/install.sh"
    # The chroot run reports its own errors.
    chroot "$TARGET" /bin/bash "$STATE/install.sh" --inside-chroot || exit 1
}

install_packages() {
    emerge --noreplace --quiet-build=y --autounmask-continue=y \
        --autounmask-keep-keywords=y --autounmask-keep-masks=y "$@"
}

download_package_list() {
    emerge-webrsync
}

configure_portage() {
    local jobs ram_jobs
    eselect profile set default/linux/amd64/23.0/desktop/plasma

    # Large C++ builds need about 2 GB of memory per parallel job.
    jobs=$(nproc)
    ram_jobs=$(awk '/^MemTotal/ {print int($2 / 2000000)}' /proc/meminfo)
    ((ram_jobs >= 1)) || ram_jobs=1
    ((jobs <= ram_jobs)) || jobs=$ram_jobs

    mkdir -p /etc/portage/package.use
    echo 'sys-kernel/installkernel dracut grub' >/etc/portage/package.use/installkernel
    # Matches the settings of Gentoo's prebuilt packages, so these are not compiled.
    printf '%s gstreamer\n' media-video/pipewire sys-apps/xdg-desktop-portal >/etc/portage/package.use/prebuilt
    getuto
    cat >>/etc/portage/make.conf <<EOF

MAKEOPTS="-j$jobs"
FEATURES="\${FEATURES} getbinpkg binpkg-request-signature"
ACCEPT_LICENSE="-* @FREE @BINARY-REDISTRIBUTABLE"
EOF
}

update_base_system() {
    emerge --update --deep --newuse --quiet-build=y @world
}

configure_locale() {
    # The live USB has no timezone list, so a typo can only be caught here.
    if [[ ! -f /usr/share/zoneinfo/$TIMEZONE ]]; then
        warn "unknown timezone '$TIMEZONE', using UTC. You can change it in KDE's settings later."
        TIMEZONE=UTC
    fi
    ln -sfn "../usr/share/zoneinfo/$TIMEZONE" /etc/localtime
    echo 'en_US.UTF-8 UTF-8' >/etc/locale.gen
    locale-gen
    eselect locale set en_US.utf8
    echo "$HOSTNAME_NEW" >/etc/hostname
}

install_bootloader() {
    install_packages sys-boot/grub
    # The removable path also boots on firmware that ignores or loses boot entries.
    grub-install --target=x86_64-efi --efi-directory=/efi --removable
    grub-install --target=x86_64-efi --efi-directory=/efi --bootloader-id=Gentoo ||
        warn "could not add a firmware boot entry; the disk's default boot path will be used."
}

install_kernel() {
    local packages=(sys-kernel/linux-firmware sys-kernel/gentoo-kernel-bin)
    if grep -q GenuineIntel /proc/cpuinfo; then
        packages=(sys-firmware/intel-microcode "${packages[@]}")
    fi
    install_packages "${packages[@]}"
    grub-mkconfig -o /boot/grub/grub.cfg
    grep -q 'vmlinuz\|kernel-' /boot/grub/grub.cfg || die "no kernel ended up in the boot menu."
}

install_system_tools() {
    install_packages net-misc/networkmanager net-misc/chrony app-admin/sudo sys-fs/dosfstools
    rc-update add NetworkManager default
    rc-update add chronyd default
}

install_desktop() {
    install_packages kde-plasma/plasma-meta kde-apps/konsole kde-apps/dolphin sys-firmware/sof-firmware
    echo 'DISPLAYMANAGER="sddm"' >/etc/conf.d/display-manager
    dbus-uuidgen --ensure=/etc/machine-id
    rc-update add dbus default
    rc-update add elogind boot
    rc-update add bluetooth default
    rc-update add display-manager default
}

create_user() {
    id "$USERNAME" &>/dev/null || useradd -m -G wheel,plugdev -s /bin/bash "$USERNAME"
    printf '%s:%s\n' "$USERNAME" "$USER_HASH" root "$ROOT_HASH" | chpasswd -e
    install -d -m 750 /etc/sudoers.d
    echo '%wheel ALL=(ALL:ALL) ALL' >/etc/sudoers.d/wheel
    chmod 440 /etc/sudoers.d/wheel
}

run_inside_chroot() {
    # Gentoo's profile scripts read unset variables.
    set +u
    # shellcheck source=/dev/null
    source /etc/profile
    set -u
    export LC_ALL=C.UTF-8
    # shellcheck source=/dev/null
    source "$STATE/answers"

    local step
    for step in download_package_list configure_portage update_base_system configure_locale \
        install_bootloader install_kernel install_system_tools install_desktop create_user; do
        run_step "$step" "$STATE"
    done
}

main() {
    if [[ ${1:-} == --inside-chroot ]]; then
        run_inside_chroot
        return
    fi

    check_environment
    unmount_target
    if resume_previous; then
        mount_target
    else
        ask_questions
        confirm_wipe
        prepare_disk
    fi
    run_step install_base_system "$TARGET$STATE"
    run_step write_fstab "$TARGET$STATE"
    enter_new_system

    rm -rf "${TARGET:?}$STATE"
    unmount_target
    say "Gentoo is installed. Type 'reboot' and unplug the USB stick when the screen goes dark."
}

main "$@"
