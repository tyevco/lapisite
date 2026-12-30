#!/usr/bin/env bash
# Fail the build, rather than your PC, if something important is missing.
set -euo pipefail

fail() { echo "VERIFY FAILED: $*" >&2; exit 1; }

for cmd in steam sunshine faugus-launcher tailscale distrobox podman docker nvidia-smi nvidia-ctk git gh uv mosh-server tmux openocd; do
    command -v "${cmd}" >/dev/null || fail "missing command: ${cmd}"
done

# Sunshine needs this capability to capture the screen directly.
caps="$(getcap "$(readlink -f "$(command -v sunshine)")")"
[[ "${caps}" == *cap_sys_admin* ]] || fail "sunshine has lost its capture capability"
[[ -f /usr/lib/systemd/user/app-dev.lizardbyte.app.Sunshine.service ]] \
    || fail "the Sunshine service was renamed; update 60-custom.just"

# Chrome lives in /usr and is linked into /opt at boot.
[[ -x /usr/lib/google/chrome/google-chrome ]] || fail "Chrome is missing from /usr/lib/google"
/usr/lib/google/chrome/chrome --version || fail "Chrome does not start"
[[ -f /usr/lib/tmpfiles.d/google-chrome.conf ]] || fail "the Chrome /opt link is missing"

# The NVIDIA module must match the kernel that will boot.
kernel="$(rpm -q --qf '%{evr}.%{arch}' kernel)"
modinfo -k "${kernel}" nvidia >/dev/null || fail "no NVIDIA module for kernel ${kernel}"

# Third-party repos must not stay enabled.
if dnf5 repo list --enabled | grep -iE 'lizardbyte|terra|google'; then
    fail "a third-party repo is still enabled"
fi

# A typo in our recipes would break every ujust command.
recipes="$(just --justfile /usr/share/ublue-os/justfile --summary)"
[[ " ${recipes} " == *" pc-setup "* ]] || fail "the ujust recipes did not load"

ssh-keygen -q -t ed25519 -N '' -f /tmp/hostkey
ssh_settings="$(sshd -T -h /tmp/hostkey)"
grep -qix 'passwordauthentication no' <<<"${ssh_settings}" || fail "SSH password login is still allowed"

echo "All image checks passed."
