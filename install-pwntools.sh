#!/bin/bash

set -euo pipefail

sudo apt-get update
sudo apt-get install -y curl python3 python3-pip python3-dev python3-venv git libssl-dev libffi-dev build-essential

# The uv installer puts uv here, which may not be in PATH yet
export PATH="$HOME/.local/bin:$PATH"

# Ugly curl | sh install but this is for CTF VMs
command -v uv || curl -LsSf https://astral.sh/uv/install.sh | sh

uv tool install pwntools
