#!/bin/sh

install_fcitx5_and_mozc(){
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
}

install_firefox_for_kinoite(){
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
}

setup_swapfile_with_zswap(){
    echo "Setting up swapfile..." >> log.txt
    setup_swapfile
    if [ $? -eq 0 ]; then
        echo "Swapfile setup successfully" >> log.txt
    else
        echo "Swapfile setup failed" >> log.txt
    fi

    echo "----------------------------------------" >> log.txt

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
}

setup_swapfile() {
    # In the following awk command, we calculate the swap file size based on the above variables. After stripping the units.
    SWAPSIZE=$(LC_ALL=C awk -v sv="$SIZE_VIRTUAL_MEMORY" -v sm="$SIZE_MAIN_MEMORY" 'BEGIN{printf "%.0fM\n", (sv - 1.4 * sm)*1024}')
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

install_and_configure_bitwarden(){
    echo "Installing Bitwarden from Flatpak" >> log.txt
    flatpak install -y flathub com.bitwarden.desktop
    if [ $? -ne 0 ]; then
        echo "Failed to install Bitwarden from Flatpak" >> log.txt
        return 1
    else
        echo "Bitwarden installation completed successfully" >> log.txt
    fi

    # Use bitwarden as SSH agent
    echo export SSH_AUTH_SOCK=/home/$USER/.var/app/com.bitwarden.desktop/data/.bitwarden-ssh-agent.sock >> ~/.bashrc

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

install_vscode(){
    # Add Microsoft VS Code repository
    echo -e "[code]\nname=Visual Studio Code\nbaseurl=https://packages.microsoft.com/yumrepos/vscode\nenabled=1\nautorefresh=1\ntype=rpm-md\ngpgcheck=1\ngpgkey=https://packages.microsoft.com/keys/microsoft.asc" | sudo tee /etc/yum.repos.d/vscode.repo > /dev/null

    # Install Visual Studio Code
    if [ -e /run/ostree-booted ]; then
        echo "Environment: Fedora Atomic Desktop (ostree)"
        sudo rpm-ostree install code -y
    else
        echo "Environment: Standard Fedora (Package-based / Workstation)"
        dnf check-update -y 
        sudo dnf install -y code 
    fi
}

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

# Update Dolphin's user places and move Japanese user directory contents.
# Usage :
# modify_user_places "JapaneseDirectoryName" "EnglishDirectoryName"
#   Example:
#   modify_user_places "ドキュメント" "Documents"
#   modify_user_places "ピクチャ" "Pictures"
#   modify_user_places "ミュージック" "Music"
#   modify_user_places "ビデオ" "Videos"
#   modify_user_places "テンプレート" "Templates" true
#   The optional third argument allows migration without a Dolphin shortcut.
modify_user_places(){
    local japanese="$1"
    local english="$2"
    local bookmark_optional="$3"
    local encoded_japanese
    local source="$HOME/$japanese"
    local destination="$HOME/$english"
    local entry
    echo "Modifying user places: $japanese -> $english" >> log.txt

    encoded_japanese=$(python3 -c "import urllib.parse; print(urllib.parse.quote('$japanese'))")
    local xbel_file="$HOME/.local/share/user-places.xbel"
    if [ -f "$xbel_file" ] && grep -q "$encoded_japanese" "$xbel_file"; then
        if ! sed -i "s|$encoded_japanese|$english|g" "$xbel_file"; then
            echo "Failed to modify user places file: $xbel_file" >> log.txt
            return 1
        fi
    elif [ "$bookmark_optional" = true ]; then
        echo "No Dolphin shortcut to update for $japanese; continuing user directory migration" >> log.txt
    elif [ ! -f "$xbel_file" ]; then
        echo "User places file not found: $xbel_file" >> log.txt
        return 1
    else
        echo "Encoded Japanese string not found in user places file: $encoded_japanese" >> log.txt
        return 1
    fi

    if [ -L "$source" ]; then
        echo "Cannot migrate symlinked user directory: $source" >> log.txt
        return 1
    fi
    if [ -d "$source" ]; then
        if ! mkdir -p -- "$destination"; then
            echo "Failed to create user directory: $destination" >> log.txt
            return 1
        fi
        for entry in "$source"/* "$source"/.[!.]* "$source"/..?*; do
            [ -e "$entry" ] || [ -L "$entry" ] || continue
            if [ -e "$destination/${entry##*/}" ] || [ -L "$destination/${entry##*/}" ]; then
                echo "User directory entry already exists at destination: $entry" >> log.txt
                return 1
            fi
            if ! mv -nT -- "$entry" "$destination/${entry##*/}"; then
                echo "Failed to move user directory entry: $entry" >> log.txt
                return 1
            fi
            if [ -e "$entry" ] || [ -L "$entry" ]; then
                echo "User directory entry already exists at destination: $entry" >> log.txt
                return 1
            fi
        done
        if ! rmdir -- "$source"; then
            echo "Failed to remove user directory: $source" >> log.txt
            return 1
        fi
    fi

    return 0
}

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

extend_grub_timeout() {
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
}

install_charge_limit_service(){
    CHARGE_LIMIT=80
    CHARGE_API=/sys/class/power_supply/CMB1/charge_control_end_threshold
    SERVICE=/etc/systemd/system/battery-threshold-resume.service

    echo "Installing charge limit service..." >> log.txt
    if [ "$FUJITSU_11TH_GEN_INTEL" = true ]; then

        # Write to configuration file
        cat <<EOF | sudo tee $SERVICE > /dev/null
[Unit]
Description=Set battery charge threshold after hibernation and shutdown
After=hibernate.target suspend-then-hibernate.target basic.target

[Service]
Type=oneshot
# Set battery charge threshold to 80%
ExecStart=/usr/bin/bash -c 'if [ -f $CHARGE_API ]; then echo $CHARGE_LIMIT > $CHARGE_API; fi'

[Install]
# Triger when booted or resumed
WantedBy=multi-user.target sleep.target
EOF

        # Enabling service
        sudo systemctl enable --now battery-threshold-resume.service

    else
        echo "Skipping charge limit service installation as the system is not Fujitsu with 11th Gen Intel CPU" >> log.txt
    fi
    echo "Charge limit service installation completed" >> log.txt
    echo "----------------------------------------" >> log.txt
}

install_fingerprint() {
    # Install finger print driver only when the system is FUJITSU and 11th Gen Intel CPU
    echo "Checking for Fujitsu with 11th Gen Intel CPU..." >> log.txt
    if [ "$FUJITSU_11TH_GEN_INTEL" = true ]; then
        # Install fingerprint driver
        echo "Installing fingerprint driver for Fujitsu with 11th Gen Intel CPU" >> log.txt
        # Add the actual installation commands here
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
}

apply_acpi_patch() {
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
}
