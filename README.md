# script
My Personal Scripts

`fedora/configure-fedora.sh` loads its functions from
`fedora/lib/configure-fedora-functions.sh`; preserve this directory structure
when copying or running the Fedora configuration script.

## Overview

```
.
├── configure-github-global     : Set git user.name user.email as global for GitHub
├── git
│   ├── configure-github-local  : Set git user.name user.email as directory for GitHub
│   └── configure-osdn-local    : Set git user.name user.email as direcotry for OSDN
├── kerm
│   ├── kermit_stlink           : Sub-script of ./terminal
│   └── kermit_stlinkv2         : Sub-script of ./terminal
├── README.md                   : This file
└── terminal                    : ST-Link terminal application

```