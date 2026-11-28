#!/bin/bash

# Update Fedora Workstation / Fedora Atomic Desktop right after installation.
# This script also adds the Flathub remote for Flatpak if it doesn't exist.
# After update, reboot automatically.
set -e

flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo

if [ -e /run/ostree-booted ]; then
    echo "Environment: Fedora Atomic Desktop (ostree)"
    rpm-ostree upgrade && flatpak update -y
else
    echo "Environment: Standard Fedora (Package-based / Workstation)"
    sudo dnf upgrade --refresh -y && flatpak update -y
fi

systemctl reboot
