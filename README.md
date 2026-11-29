# script
My Personal Scripts

`fedora/configure-fedora.sh` loads its functions from
`fedora/lib/configure-fedora-functions.sh`; preserve this directory structure
when copying or running the Fedora configuration script.
It reads usable memory from `/proc/meminfo` in GiB. If the calculated swapfile
size is not positive, increase `SIZE_VIRTUAL_MEMORY` or disable swapfile setup.

## Overview

```
.
├── configure-github-global     : Set git user.name user.email as global for GitHub
├── fedora
│   ├── configure-fedora.sh     : Configure Fedora software and system settings
│   ├── initial-update.sh       : Update Fedora and reboot
│   └── lib
│       └── configure-fedora-functions.sh : Functions for configure-fedora.sh
├── git
│   ├── configure-github-local  : Set git user.name user.email as directory for GitHub
│   └── configure-osdn-local    : Set git user.name user.email as direcotry for OSDN
├── kerm
│   ├── kermit_stlink           : Sub-script of ./terminal
│   └── kermit_stlinkv2         : Sub-script of ./terminal
├── README.md                   : This file
└── terminal                    : ST-Link terminal application

```