#!/bin/bash

set -euo pipefail

# Exit if no /etc/os-release file
if [[ ! -f /etc/os-release ]]; then
	echo "No /etc/os-release - can't determine OS" >&2
	exit 1
fi

# Find the matching Docker repository before changing anything on the system
# shellcheck disable=SC1091
OS_ID=$(. /etc/os-release && echo "${ID:-}")
# shellcheck disable=SC1091
CODENAME=$(. /etc/os-release && echo "${VERSION_CODENAME:-}")

case "$OS_ID" in
ubuntu | debian)
	DOCKER_DISTRO="$OS_ID"
	;;
kali)
	# Docker has no Kali repository, use the one for Debian stable
	DOCKER_DISTRO="debian"
	CODENAME="trixie"
	;;
*)
	echo "Unsupported OS: ${OS_ID:-unknown}. Nothing has been changed." >&2
	exit 1
	;;
esac

if [[ -z "$CODENAME" ]]; then
	echo "No VERSION_CODENAME in /etc/os-release. Nothing has been changed." >&2
	exit 1
fi

# Add the invoking user to the docker group so docker can be used without sudo
add_user_to_docker_group() {
	local target_user="${SUDO_USER:-${USER:-}}"
	if [[ -z "$target_user" || "$target_user" == "root" ]]; then
		echo "Not adding root to the docker group."
		return
	fi
	sudo groupadd -f docker
	sudo usermod -aG docker "$target_user"
	echo "Added $target_user to the docker group. Log out and back in (or run 'newgrp docker') for it to take effect."
}

# Remove conflicting packages. Only the installed ones, since apt-get fails on
# package names it doesn't know.
for pkg in docker.io docker-doc docker-compose podman-docker containerd runc; do
	if dpkg-query -W -f='${db:Status-Abbrev}' "$pkg" 2>/dev/null | grep -q '^ii'; then
		sudo apt-get remove -y "$pkg"
	fi
done

# From https://docs.docker.com/engine/install/ubuntu/ and
# https://docs.docker.com/engine/install/debian/
# Add Docker's official GPG key:
sudo apt-get update
sudo apt-get install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL "https://download.docker.com/linux/$DOCKER_DISTRO/gpg" -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc

# Add the repository to Apt sources:
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/$DOCKER_DISTRO $CODENAME stable" |
	sudo tee /etc/apt/sources.list.d/docker.list >/dev/null
sudo apt-get update

# Install Docker and related tools
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

add_user_to_docker_group
