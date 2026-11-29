#!/bin/sh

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
ACPI_PATCH_ENABLED=true
FINGERPRINT_DRIVER_ENABLED=true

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

# Declare the machine memory size spec(GB)
SIZE_MAIN_MEMORY=8
# Required total virtual memory (GB)
SIZE_VIRTUAL_MEMORY=32

FUJITSU_11TH_GEN_INTEL=$(cat /sys/devices/virtual/dmi/id/board_vendor | grep -q "FUJITSU" && lscpu | grep 'Model name' | grep -q '11th Gen Intel' )
if [ $? -eq 0 ]; then
    FUJITSU_11TH_GEN_INTEL=true
    echo "Detected Fujitsu with 11th Gen Intel CPU" >> log.txt
else
    FUJITSU_11TH_GEN_INTEL=false
    echo "Fujitsu with 11th Gen Intel CPU not detected" >> log.txt
fi

echo "Machine memory size: $SIZE_MAIN_MEMORY GB" >> log.txt
echo "Required virtual memory: $SIZE_VIRTUAL_MEMORY GB" >> log.txt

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
    echo "Installing Fcitx5 and Mozc..." >> log.txt
    flatpak install -y flathub org.fcitx.Fcitx5 org.fcitx.Fcitx5.Addon.Mozc
    if [ $? -eq 0 ]; then
        echo "Fcitx5 and Mozc installed successfully" >> log.txt
    else
        echo "Failed to install Fcitx5 and Mozc" >> log.txt
    fi
    echo "----------------------------------------" >> log.txt
fi

# Install Firefox for Fedora Atomic Desktop (Kinoite)
if [ "$FIREFOX_ENABLED" = true ]; then
    echo "Installing Firefox for Fedora Atomic Desktop (Kinoite)..." >> log.txt
    if [ -e /run/ostree-booted ]; then
        flatpak install -y flathub org.mozilla.firefox
        if [ $? -eq 0 ]; then
            echo "Firefox installed successfully" >> log.txt
        else
            echo "Failed to install Firefox" >> log.txt
        fi
    else
        echo "Skipping Firefox installation as the system is not Fedora Atomic Desktop (Kinoite)" >> log.txt
    fi
    echo "----------------------------------------" >> log.txt
fi

# Define a function to set up the swapfile
if [ "$SWAPFILE_ENABLED" = true ]; then
    setup_swapfile() {
        # In the following awk command, we calculate the swap file size based on the above variables. After stripping the units.
        SWAPSIZE=$(awk -v sv="$SIZE_VIRTUAL_MEMORY" -v sm="$SIZE_MAIN_MEMORY" 'BEGIN{printf "%.0fM\n", (sv - 1.4 * sm)*1024}')
        echo SWAPSIZE is $SWAPSIZE >> log.txt

        # SWAPSIZE definition check
        if [ -z "${SWAPSIZE}" ]; then
            echo "Error: SWAPSIZE is not defined. (ex: SWAPSIZE=8G )" >&2
            return 1
        fi

        # Create swapfile and set attributes
        sudo btrfs subvolume create /var/swap
        if [ $? -eq 0 ]; then
            echo "Btrfs subvolume for swap created successfully" >> log.txt
        else
            echo "Failed to create Btrfs subvolume for swap" >> log.txt
            return 1
        fi
        sudo chattr +C /var/swap
        if [ $? -eq 0 ]; then
            echo "Attributes set for /var/swap successfully" >> log.txt
        else
            echo "Failed to set attributes for /var/swap" >> log.txt
            return 1
        fi
        sudo restorecon /var/swap
        if [ $? -eq 0 ]; then
            echo "Restorecon applied successfully" >> log.txt
        else
            echo "Failed to apply restorecon" >> log.txt
            return 1
        fi
        sudo mkswap --file -L SWAPFILE --size "$SWAPSIZE" /var/swap/swapfile
        if [ $? -eq 0 ]; then
            echo "Swapfile created successfully" >> log.txt
        else
            echo "Failed to create swapfile" >> log.txt
            return 1
        fi
        sudo bash -c 'echo /var/swap/swapfile none swap defaults,discard=once 0 0 >>/etc/fstab'
        if [ $? -eq 0 ]; then
            echo "Fstab updated successfully" >> log.txt
        else
            echo "Failed to update fstab" >> log.txt
            return 1
        fi
        sudo swapon -av
        if [ $? -eq 0 ]; then
            echo "Swap activated successfully" >> log.txt
        else
            echo "Failed to activate swap" >> log.txt
            return 1
        fi

    }
    # Call the function to set up the swapfile
    echo "Setting up swapfile..." >> log.txt
    setup_swapfile
    if [ $? -eq 0 ]; then
        echo "Swapfile setup successfully" >> log.txt
    else
        echo "Swapfile setup failed" >> log.txt
    fi

    echo "----------------------------------------" >> log.txt
    disable_zram() {
        # Disable the swap on zram0
        sudo swapoff /dev/zram0
        if [ $? -eq 0 ]; then
            echo "Swap off for zram0 successful" >> log.txt
        else
            echo "Failed to swap off zram0" >> log.txt
            return 1
        fi
        # Unload the zram module to free up resources
        sudo modprobe -r zram
        if [ $? -eq 0 ]; then
            echo "Zram module unloaded successfully" >> log.txt
        else
            echo "Failed to unload zram module" >> log.txt
            return 1
        fi
        # Prevent zram to enable automatical at boot.
        sudo systemctl mask dev-zram0.swap
        if [ $? -eq 0 ]; then
            echo "Zram swap masked successfully" >> log.txt
        else
            echo "Failed to mask zram swap" >> log.txt
            return 1
        fi
    }

    echo "Disabling zram..." >> log.txt
    disable_zram
    if [ $? -eq 0 ]; then
        echo "Zram disabled successfully" >> log.txt
    else
        echo "Failed to disable zram" >> log.txt
    fi

    echo "----------------------------------------" >> log.txt



    # Enable the zswap permanently
    echo "Enabling zswap permanently..." >> log.txt
    cat << EOF | sudo tee /etc/tmpfiles.d/zswap.conf > /dev/null
# type  path                                   mode   user   group   age   argument
w       /sys/module/zswap/parameters/enabled   -      -      -       -     Y
EOF

    echo "Zswap enabled permanently" >> log.txt

    echo "----------------------------------------" >> log.txt
fi

# Install bitwarden from flatpak.
if [ "$BITWARDEN_ENABLED" = "true" ]; then
    install_and_configure_bitwarden(){
        echo "Installing Bitwarden from Flatpak" >> log.txt
        flatpak install -y flathub com.bitwarden.desktop
        if [ $? -ne 0 ]; then
            echo "Failed to install Bitwarden from Flatpak" >> log.txt
            return 1
        else
            echo "Bitwarden installation completed successfully" >> log.txt
        fi

        # Allow bitwarden to unlock system. 
        sudo mkdir -p /etc/polkit-1/actions
        sudo wget -O /etc/polkit-1/actions/com.bitwarden.Bitwarden.policy https://raw.githubusercontent.com/bitwarden/clients/main/apps/desktop/resources/com.bitwarden.desktop.policy
        if [ $? -ne 0 ]; then
            echo "Failed to download Bitwarden policy" >> log.txt
            return 1
        fi
        sudo chown root:root /etc/polkit-1/actions/com.bitwarden.Bitwarden.policy
        sudo chcon system_u:object_r:usr_t:s0 /etc/polkit-1/actions/com.bitwarden.Bitwarden.policy

        # Create channel for Mozilla as workaround for Bitwarden integration
        mkdir -p ~/.mozilla 


    }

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
if [ "$VSCODE_ENABLED" = "true" ]; then
    install_vscode(){
        # Add Microsoft VS Code repository
        echo -e "[code]\nname=Visual Studio Code\nbaseurl=https://packages.microsoft.com/yumrepos/vscode\nenabled=1\nautorefresh=1\ntype=rpm-md\ngpgcheck=1\ngpgkey=https://packages.microsoft.com/keys/microsoft.asc" | sudo tee /etc/yum.repos.d/vscode.repo > /dev/null

        # Install Visual Studio Code
        if [ -e /run/ostree-booted ]; then
            echo "Environment: Fedora Atomic Desktop (ostree)"
            sudo rpm-ostree install code -y
        else
            echo "Environment: Standard Fedora (Package-based / Workstation)"
            dnf check-update -y && sudo dnf install -y code 
        fi
    }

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
    install_tailscale(){
        if [ -e /run/ostree-booted ]; then
            echo "Environment: Fedora Atomic Desktop (ostree)"
            # Download the Tailscale repository configuration file and install Tailscale
            sudo curl -fsSL https://pkgs.tailscale.com/stable/fedora/tailscale.repo -o /etc/yum.repos.d/tailscale.repo
            # To save the `systemctl enalbe --now tailscaled.service` after restart,
            # we create a symbolic link here. 
            sudo mkdir -p /etc/systemd/system/multi-user.target.wants
            sudo ln -sf /usr/lib/systemd/system/tailscaled.service /etc/systemd/system/multi-user.target.wants/tailscaled.service
            # Install Tailscale using rpm-ostree
            sudo rpm-ostree install -y tailscale
        else
            echo "Environment: Standard Fedora (Package-based / Workstation)"
            # Official command to install Tailscale on Fedora
            curl -fsSL https://tailscale.com/install.sh | sh
        fi

    }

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

    # ~/.local/share/user-places.xbel
    # %E3%83%87%E3%82%B9%E3%82%AF%E3%83%88%E3%83%83%E3%83%97
    # デスクトップ

    # 関数 modify_user_places( japanese, english) 関数。
    # 引数:
    #   japanese: 日本語のディレクトリ名
    #   english: 英語のディレクトリ名
    # 例: modify_user_places "デスクトップ" "Desktop"
    # 戻り値:
    #   0: 成功
    #   1: 失敗 (指定された日本語文字列が存在しない場合など)
    # この関数は、~/.local/share/user-places.xbelを編集して、日本語ディレクトリ名を英語ディレクトリ名に変更します。
    # 実際のディレクトリ名は変更されず、Dolphinアプリケーション上の表示名がさすディレクトリ名だけが変更される。
    # 具体的には、`japanese`引数で与えられた日本語をまず、URIエンコードし、その後、~/.local/share/user-places.xbel内の対応するエントリを検索して、`english`引数で与えられた英語に置換する処理を行う。

    modify_user_places(){
        local japanese="$1"
        local english="$2"
        local encoded_japanese
        echo "Modifying user places: $japanese -> $english" >> log.txt
        encoded_japanese=$(python3 -c "import urllib.parse; print(urllib.parse.quote('$japanese'))")
        local xbel_file="$HOME/.local/share/user-places.xbel"
        if [ ! -f "$xbel_file" ]; then
            echo "User places file not found: $xbel_file" >> log.txt
            return 1
        fi
        if ! grep -q "$encoded_japanese" "$xbel_file"; then
            echo "Encoded Japanese string not found in user places file: $encoded_japanese" >> log.txt
            return 1
        fi
        sed -i "s|$encoded_japanese|$english|g" "$xbel_file"
        return 0
    }

    echo "Modifying Dolphin user places..." >> log.txt

    modify_user_places "デスクトップ" "Desktop"
    modify_user_places "ダウンロード" "Downloads"
    modify_user_places "ドキュメント" "Documents"
    modify_user_places "音楽" "Music"
    modify_user_places "画像" "Pictures"
    modify_user_places "ビデオ" "Videos"


    echo "Dolphin user places modification completed" >> log.txt
    echo "----------------------------------------" >> log.txt
fi

if [ "$EXTEND_GRUB_TIMEOUT" = true ]; then
    echo "Extending GRUB timeout..." >> log.txt
    # From Fedora At    omic Desktop (ostree) 45, the /boot/grub2 is mounted as read-only, 
    # so we need to remount /boot as read-write tentatively.
    REMOUNT_REQUIRED=false
    if [ -e /run/ostree-booted ]; then
        . /etc/os-release
        if [ "$VERSION_ID" -ge 45 ]; then
            REMOUNT_REQUIRED=true
        fi
    fi
    # Check if we need to remount /boot as read-write for Fedora Atomic Desktop (ostree) 45 or later.
    if [ "$REMOUNT_REQUIRED" = true ]; then
        sudo mount -o remount,rw /boot
    fi
    # Set the GRUB timeout using user.cfg
    echo set timeout=5 | sudo tee /boot/grub2/user.cfg > /dev/null
    # Remount /boot as read-only if it was remounted as read-write earlier.
    if [ "$REMOUNT_REQUIRED" = true ]; then
        sudo mount -o remount,ro /boot
    fi
    echo "GRUB timeout extension completed" >> log.txt
    echo "----------------------------------------" >> log.txt
fi

if [ "$FINGERPRINT_DRIVER_ENABLED" = true ]; then
    # Install finger print driver only when the system is FUJITSU and 11th Gen Intel CPU
    echo "Checking for Fujitsu with 11th Gen Intel CPU..." >> log.txt
    if [ "$FUJITSU_11TH_GEN_INTEL" = true ]; then
        # Install fingerprint driver
        echo "Installing fingerprint driver for Fujitsu with 11th Gen Intel CPU" >> log.txt
        # Add the actual installation commands here
        install_fingerprint_driver(){
            # Go to the user's download directory
            cd $(xdg-user-dir DOWNLOAD) || \
                { echo "Failed to change directory to the user's download directory"; exit 1;}

            # If the file doesn't exist, download the custom libfprint RPM for NB-2033-U support.
            if [ ! -e ./libfprint-1.94.100-1.99.nb2033u.fc44.x86_64.rpm ]; then
                wget -P /tmp https://github.com/suikan4github/nb2033u-libfprint-fedora/releases/download/1.94.100-1.99.nb2033u/libfprint-1.94.100-1.99.nb2033u.fc44.x86_64.rpm
                if [ $? -ne 0 ]; then
                    echo "Failed to download libfprint RPM" >> log.txt
                    exit 1
                fi
            fi

            if [ -e /run/ostree-booted ]; then
                echo "Environment: Fedora Atomic Desktop (ostree)"
                # Override libfprint with the local package.
                sudo rpm-ostree override replace /tmp/libfprint-1.94.100-1.99.nb2033u.fc44.x86_64.rpm
                if [ $? -ne 0 ]; then
                    echo "Failed to override libfprint RPM" >> log.txt
                    exit 1
                fi
            else
                echo "Environment: Standard Fedora (Package-based / Workstation)"
                # Replace libfprint with the local package.
                sudo dnf upgrade /tmp/libfprint-1.94.100-1.99.nb2033u.fc44.x86_64.rpm
                if [ $? -ne 0 ]; then
                    echo "Failed to upgrade libfprint RPM" >> log.txt
                    exit 1
                fi
            fi
        }
        install_fingerprint_driver
        echo "Fingerprint driver installation completed" >> log.txt
    else
        echo "Skipping fingerprint driver installation as the system is not Fujitsu with 11th Gen Intel CPU" >> log.txt
    fi

    # Enable fingerprint authentication feature
    sudo authselect enable-feature with-fingerprint
    if [ $? -ne 0 ]; then
        echo "Failed to enable fingerprint authentication feature" >> log.txt
    else
        echo "Fingerprint authentication feature enabled successfully" >> log.txt
    fi
    echo "----------------------------------------" >> log.txt
fi

if [ "$ACPI_PATCH_ENABLED" = true ]; then
    # Apply ACPI patch only when the manufacture is Fujitsu and the CPU is 11th gen Tiger Lake
    echo "Checking for Fujitsu with 11th Gen Intel CPU..." >> log.txt
    if [ "$FUJITSU_11TH_GEN_INTEL" = true ]; then
        # Apply ACPI patch for U9311
        git clone https://github.com/suikan4github/u9311-acpi-patch-fedora.git
        cd u9311-acpi-patch-fedora
        if ./build-and-install.sh; then
            echo "ACPI patch applied successfully" >> log.txt
        else
            echo "Failed to apply ACPI patch" >> log.txt
        fi
        cd .. && rm -rf u9311-acpi-patch-fedora 
    else
        echo "Skipping ACPI patch as the system is not Fujitsu with 11th Gen Intel CPU" >> log.txt
    fi

    echo "----------------------------------------" >> log.txt
fi

echo "All installation and modification steps completed" >> log.txt
echo "All installation and modification steps completed"
echo "logs can be found in log.txt" 
echo 'Do "systemctl reboot" to apply all changes'
