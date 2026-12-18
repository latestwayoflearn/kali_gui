#!/data/data/com.termux/files/usr/bin/bash
set -u

CHROOT="${PREFIX}/var/lib/proot-distro/installed-rootfs/kali"
MANIFEST="${PREFIX}/etc/proot-distro/kali.sh"

get_arch() {
    echo -e "\e[1;34m[*] Checking device architecture...\e[0m"
    case "$(uname -m)" in
        aarch64|arm64) SYS_ARCH="arm64" ;;
        armv7l) SYS_ARCH="armhf" ;;
        x86_64) SYS_ARCH="amd64" ;;
        i686) SYS_ARCH="i386" ;;
        *)
            echo -e "\e[1;31m[!] Unsupported architecture: $(uname -m)\e[0m"
            exit 1
            ;;
    esac
    echo -e "\e[1;32m[+] Architecture detected: ${SYS_ARCH}\e[0m"
}

set_strings() {
    IMAGE_NAME="kali-nethunter-rootfs-minimal-${SYS_ARCH}.tar.xz"
    DOWNLOAD_URL="https://kali.download/nethunter-images/current/rootfs/${IMAGE_NAME}"
}

check_existing() {
    if [ -d "${CHROOT}" ]; then
        echo -e "\e[1;33m[!] Kali directory already exists at ${CHROOT}\e[0m"
        read -rp "Delete existing Kali rootfs and reinstall? (y/n): " ans
        if [[ "$ans" == "y" || "$ans" == "Y" ]]; then
            echo -e "\e[1;34m[*] Removing old Kali installation...\e[0m"
            rm -rf "${CHROOT}"
        else
            echo -e "\e[1;31m[!] Installation cancelled.\e[0m"
            exit 0
        fi
    fi
}

check_dependencies() {
    echo -e "\e[1;34m[*] Updating Termux and installing required packages...\e[0m"
    pkg update -y && pkg upgrade -y || exit 1
    pkg install -y x11-repo || exit 1
    pkg install -y proot-distro proot wget tar xz-utils xfce4-terminal pcmanfm mousepad icewm || exit 1

    # Install termux-x11 (prefer termux-x11, fallback to termux-x11-nightly if needed)
    if pkg install -y termux-x11 2>/dev/null; then
        :
    else
        pkg install -y termux-x11-nightly || exit 1
    fi
}

download_rootfs() {
    echo -e "\e[1;34m[*] Downloading Kali RootFS (${IMAGE_NAME})...\e[0m"
    if [ -f "${IMAGE_NAME}" ]; then
        if ! xz -t "${IMAGE_NAME}" 2>/dev/null; then
            echo -e "\e[1;33m[!] Existing archive is incomplete/corrupted. Re-downloading...\e[0m"
            rm -f "${IMAGE_NAME}"
        fi
    fi

    if [ ! -f "${IMAGE_NAME}" ]; then
        wget -c "${DOWNLOAD_URL}" -O "${IMAGE_NAME}" || {
            echo -e "\e[1;31m[!] Download failed. Check Internet connection.\e[0m"
            exit 1
        }
    else
        echo -e "\e[1;32m[+] Valid RootFS archive found. Reusing ${IMAGE_NAME}.\e[0m"
    fi

    if ! xz -t "${IMAGE_NAME}"; then
        echo -e "\e[1;31m[!] Downloaded archive failed integrity check.\e[0m"
        exit 1
    fi
}

extract_rootfs() {
    echo -e "\e[1;34m[*] Extracting Kali RootFS (this may take a few minutes)...\e[0m"
    mkdir -p "${CHROOT}"

    proot --link2symlink tar --exclude='dev/*' -xJf "${IMAGE_NAME}" -C "${CHROOT}" || {
        echo -e "\e[1;31m[!] Extraction failed.\e[0m"
        exit 1
    }

    local top_dir
    top_dir="$(tar -tJf "${IMAGE_NAME}" 2>/dev/null | head -n 1 | cut -d'/' -f1)"
    if [ -n "${top_dir}" ] && [ "${top_dir}" != "." ] && [ -d "${CHROOT}/${top_dir}" ]; then
        shopt -s dotglob nullglob
        mv "${CHROOT}/${top_dir}"/* "${CHROOT}/"
        shopt -u dotglob nullglob
        rmdir "${CHROOT}/${top_dir}" 2>/dev/null || rm -rf "${CHROOT}/${top_dir}"
    fi
}

create_manifest() {
    echo -e "\e[1;34m[*] Creating proot-distro manifest...\e[0m"
    mkdir -p "$(dirname "${MANIFEST}")"
    cat > "${MANIFEST}" <<EOF
DISTRO_NAME="Kali Linux"
DISTRO_COMMENT="Kali Linux NetHunter (${SYS_ARCH})"

distro_setup() {
    :
}
EOF
}

configure_kali() {
    echo -e "\e[1;34m[*] Configuring Kali inside proot-distro...\e[0m"
    mkdir -p "${CHROOT}/etc" "${CHROOT}/etc/sudoers.d"

    if [ ! -f "${CHROOT}/etc/os-release" ]; then
        cat > "${CHROOT}/etc/os-release" <<-'OSR'
PRETTY_NAME="Kali GNU/Linux Rolling"
NAME="Kali GNU/Linux"
ID=kali
ID_LIKE=debian
CODENAME=kali-rolling
OSR
    fi

    echo "nameserver 1.1.1.1" > "${CHROOT}/etc/resolv.conf"
    echo "nameserver 8.8.8.8" >> "${CHROOT}/etc/resolv.conf"

    if [ -f "${CHROOT}/usr/bin/sudo" ]; then
        chmod +s "${CHROOT}/usr/bin/sudo" 2>/dev/null || true
    fi
    echo "kali    ALL=(ALL:ALL) ALL" > "${CHROOT}/etc/sudoers.d/kali"
    chmod 440 "${CHROOT}/etc/sudoers.d/kali"
    echo "Set disable_coredump false" > "${CHROOT}/etc/sudo.conf"
}

create_shortcut() {
    echo -e "\e[1;34m[*] Creating 'kali' desktop shortcut...\e[0m"
    cat > "${PREFIX}/bin/kali" <<'EOF'
#!/data/data/com.termux/files/usr/bin/bash
pkill -f "termux-x11" 2>/dev/null || true
export DISPLAY=:0
export XDG_RUNTIME_DIR="${TMPDIR}"
termux-x11 :0 >/dev/null 2>&1 &
sleep 2
am start --user 0 -n com.termux.x11/com.termux.x11.MainActivity >/dev/null 2>&1 || true
exec proot-distro login kali --shared-tmp -- env DISPLAY=:0 XDG_RUNTIME_DIR=/tmp dbus-launch --exit-with-session icewm-session &
EOF
    chmod +x "${PREFIX}/bin/kali"
}

update_bashrc() {
    local marker="# kali-termux-helper-info"
    if ! grep -qF "$marker" "${HOME}/.bashrc" 2>/dev/null; then
        cat >> "${HOME}/.bashrc" <<'EOF'

# kali-termux-helper-info
echo -e "\n\e[1;32m[=] For any help, contact me on Telegram: @latestwayoflearn\e[0m"
echo -e "\n\e[1;32m[+] To open in Termux CLI: proot-distro login kali --shared-tmp\e[0m"
echo -e "\e[1;32m[+] To open Desktop GUI: kali\e[0m"
EOF
    fi
}

clear
get_arch
set_strings
check_existing
check_dependencies
download_rootfs
extract_rootfs
create_manifest
configure_kali
create_shortcut
update_bashrc

echo -e "\n\e[1;32m[=] Kali Linux setup complete.\e[0m"
echo -e "\n\e[1;32m[=] For any help, contact me on Telegram: @latestwayoflearn\e[0m"
echo -e "\e[1;32m[+] CLI: proot-distro login kali --shared-tmp\e[0m"
echo -e "\e[1;32m[+] GUI: kali\e[0m"
