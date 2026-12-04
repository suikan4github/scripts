#!/bin/sh

# Required total virtual memory (GiB)
SIZE_VIRTUAL_MEMORY=32


# Install and configure necessary software and system settings for Fujitsu with 11th Gen Intel CPU.
# - Install and configure Fcitx5, Mozc.
# - Install Firefox for Fedora Atomic Desktop (Kinoite).
# - Install bitwarden for Fujitsu with 11th Gen Intel CPU.
# - Apply ACPI patch for Fujitsu with 11th Gen Intel CPU.
# - Install fingerprint driver for Fujitsu with 11th Gen Intel CPU.
# - Setup swap file.
# - Configure zswap.
# - Disable zram.
# - Install bitwarden.
#  - Allow bitwarden to unlock by fingerprint.
#  - Allow bitwarden to communication with Mozilla.
# - Change home directory from Japanese to English.
# - Extend GRUB timeout.
# - Install charge limit service.
# - Install VS Code.
# - Install tailscale.

# Script configuration.
FCITX5_ENABLED=true
BITWARDEN_ENABLED=true
FIREFOX_ENABLED=true
VS_CODE_ENABLED=true
TAILSCALE_ENABLED=true
SWAPFILE_ENABLED=true
UPDATE_USER_DIRECTORY=true
EXTEND_GRUB_TIMEOUT=true
CHARGE_LIMIT_SERVICE_ENABLED=true
ACPI_PATCH_ENABLED=true
FINGERPRINT_DRIVER_ENABLED=true

# Obtain the main memory size in GiB from /proc/meminfo.
# MemTotal is reported in KiB; the swap calculation uses GiB.
SIZE_MAIN_MEMORY=$(LC_ALL=C awk '
    $1 == "MemTotal:" && $2 ~ /^[0-9]+$/ && $2 > 0 && $3 == "kB" {
        printf "%.6f\n", $2 / 1048576
        found = 1
        exit
    }
    END { if (!found) exit 1 }
' /proc/meminfo) || {
    echo "Failed to read MemTotal from /proc/meminfo" >&2
    exit 1
}

if [ "$SWAPFILE_ENABLED" = true ] && ! LC_ALL=C awk \
    -v sv="$SIZE_VIRTUAL_MEMORY" -v sm="$SIZE_MAIN_MEMORY" \
    'BEGIN { exit !(sprintf("%.0f", (sv - 1.4 * sm) * 1024) + 0 > 0) }'; then
    echo "Calculated swapfile size is not positive; increase SIZE_VIRTUAL_MEMORY or disable swapfile setup" >&2
    exit 1
fi

# Configure the script directory and load necessary functions
# The function file is located in the 'lib' subdirectory of the script directory.
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P) || {
    echo "Failed to locate the script directory" >&2
    exit 1
}
if [ ! -r "$SCRIPT_DIR/lib/configure-fedora-functions.sh" ]; then
    echo "Cannot read $SCRIPT_DIR/lib/configure-fedora-functions.sh" >&2
    exit 1
fi
. "$SCRIPT_DIR/lib/configure-fedora-functions.sh"

# Input sudo password for the script
sudo -v

# For every 60 seconds, refresh the sudo timestamp to keep it active
while true; do
    sudo -n true
    sleep 60
    kill -0 "$$" || exit
done 2>/dev/null &
SUDO_KEEP_PID=$!

# Ensure the loop is stopped when the script exits (normal, error, or interruption)
trap 'kill "$SUDO_KEEP_PID" 2>/dev/null' EXIT


# Clean up log file.
echo "" > log.txt

# A variable to detect Fujitsu with 11th Gen Intel CPU
# If this variable is true, the system is a Fujitsu machine with an 11th Gen Intel CPU.
FUJITSU_11TH_GEN_INTEL=$(cat /sys/devices/virtual/dmi/id/board_vendor | grep -q "FUJITSU" && lscpu | grep 'Model name' | grep -q '11th Gen Intel' )
if [ $? -eq 0 ]; then
    FUJITSU_11TH_GEN_INTEL=true
    echo "Detected Fujitsu with 11th Gen Intel CPU" >> log.txt
else
    FUJITSU_11TH_GEN_INTEL=false
    echo "Fujitsu with 11th Gen Intel CPU not detected" >> log.txt
fi

echo "Machine memory size: $SIZE_MAIN_MEMORY GiB" >> log.txt
echo "Required virtual memory: $SIZE_VIRTUAL_MEMORY GiB" >> log.txt

echo "----------------------------------------" >> log.txt
# Check whether flathub is added as source. 
# If not, add flathub as a source
echo "Checking for Flathub remote..." >> log.txt
if ! flatpak remotes | grep -q flathub; then
    echo "Flathub remote not found. Adding Flathub..." >> log.txt
    flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
    if [ $? -eq 0 ]; then
        echo "Flathub remote added successfully" >> log.txt
    else
        echo "Failed to add Flathub remote" >> log.txt
        echo "Please check your network connection and try again." >> log.txt
        echo "Aborting script." >> log.txt
        exit 1
    fi
    echo "----------------------------------------" >> log.txt
fi

# Install Fcitx5 and Mozc
if [ "$FCITX5_ENABLED" = true ]; then
    install_fcitx5_and_mozc
fi

# Install Firefox for Fedora Atomic Desktop (Kinoite)
if [ "$FIREFOX_ENABLED" = true ]; then
    install_firefox_for_kinoite
fi

# Set up swap and zswap
if [ "$SWAPFILE_ENABLED" = true ]; then
    setup_swapfile_with_zswap
fi

# Install bitwarden from flatpak.
if [ "$BITWARDEN_ENABLED" = "true" ]; then
    echo "Installing and configuring Bitwarden..." >> log.txt
    install_and_configure_bitwarden
    if [ $? -eq 0 ]; then
        echo "Bitwarden installation and configuration completed successfully" >> log.txt
    else
        echo "Bitwarden installation and configuration failed" >> log.txt
    fi

    echo "----------------------------------------" >> log.txt
fi

# Install the Visual studio code.
if [ "$VS_CODE_ENABLED" = "true" ]; then
    echo "Installing Visual Studio Code..." >> log.txt
    install_vscode
    if [ $? -eq 0 ]; then
        echo "Visual Studio Code installation completed successfully" >> log.txt
    else
        echo "Visual Studio Code installation failed" >> log.txt
    fi
    echo "----------------------------------------" >> log.txt
fi

if [ "$TAILSCALE_ENABLED" = "true" ]; then
    echo "Installing Tailscale..." >> log.txt
    install_tailscale
    if [ $? -eq 0 ]; then
        echo "Tailscale installation completed successfully" >> log.txt
    else
        echo "Tailscale installation failed" >> log.txt
    fi
    echo "----------------------------------------" >> log.txt
fi

if [ "$UPDATE_USER_DIRECTORY" = "true" ]; then
    # Update user directories
    echo "Updating user directories..." >> log.txt
    LANG=C xdg-user-dirs-update --force
    echo "User directories updated from Japanese to English" >> log.txt

    echo "Modifying Dolphin user places..." >> log.txt

    user_places_failed=false
    modify_user_places "デスクトップ" "Desktop" || user_places_failed=true
    modify_user_places "ダウンロード" "Downloads" || user_places_failed=true
    modify_user_places "ドキュメント" "Documents" || user_places_failed=true
    modify_user_places "テンプレート" "Templates" true || user_places_failed=true
    modify_user_places "プロジェクト" "Projects" true || user_places_failed=true
    modify_user_places "公開" "Public" true || user_places_failed=true
    modify_user_places "音楽" "Music" || user_places_failed=true
    modify_user_places "画像" "Pictures" || user_places_failed=true
    modify_user_places "ビデオ" "Videos" || user_places_failed=true

    if [ "$user_places_failed" = true ]; then
        echo "Some user directory migrations or Dolphin user places modifications failed" >> log.txt
    else
        echo "Dolphin user places modification completed" >> log.txt
    fi
    echo "----------------------------------------" >> log.txt
fi

if [ "$EXTEND_GRUB_TIMEOUT" = true ]; then
    extend_grub_timeout
fi

# Install charge limit service
if [ "$CHARGE_LIMIT_SERVICE_ENABLED" = true ]; then
    install_charge_limit_service
fi

if [ "$FINGERPRINT_DRIVER_ENABLED" = true ]; then
    install_fingerprint
fi

if [ "$ACPI_PATCH_ENABLED" = true ]; then
    apply_acpi_patch
fi
echo "All installation and modification steps completed" >> log.txt
echo "All installation and modification steps completed"
echo "logs can be found in log.txt" 
echo 'Do "systemctl reboot" to apply all changes'
