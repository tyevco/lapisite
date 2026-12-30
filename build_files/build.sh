#!/usr/bin/env bash
set -euxo pipefail

cp -a /ctx/system_files/. /

# Fedora packages
mapfile -t packages < <(sed 's/#.*//; s/[[:space:]]//g; /^$/d' /ctx/build_files/packages.txt)
dnf5 install -y "${packages[@]}"

# Faugus Launcher, from Terra. The repo stays disabled on the finished system.
dnf5 install -y --enable-repo=terra faugus-launcher

# Sunshine, from its developers' own COPR, which is also left disabled.
dnf5 copr enable -y lizardbyte/stable
dnf5 install -y Sunshine
dnf5 copr disable -y lizardbyte/stable

# Google Chrome, from Google's repo. Image builds provide the updates, so the
# repo and Chrome's own updater job are removed again.
cat >/etc/yum.repos.d/google-chrome.repo <<'EOF'
[google-chrome]
name=google-chrome
baseurl=https://dl.google.com/linux/chrome/rpm/stable/x86_64/
enabled=1
gpgcheck=1
gpgkey=https://dl.google.com/linux/linux_signing_key.pub
EOF
mkdir -p /var/opt
dnf5 install -y google-chrome-stable
rm -f /etc/yum.repos.d/google-chrome*.repo /etc/cron.daily/google-chrome

# Chrome installs to /opt, which is really /var/opt, and image updates don't
# manage /var. Keep it in /usr and link it back at boot.
mv /var/opt/google /usr/lib/google
echo 'L+ /var/opt/google - - - - ../../usr/lib/google' \
    >/usr/lib/tmpfiles.d/google-chrome.conf

# Tailscale does nothing until you run "sudo tailscale up".
systemctl enable tailscaled.service

# Once cosign.pub is in the repo, only accept updates signed with that key.
if [[ -f /ctx/cosign.pub && -n "${IMAGE_REF}" ]]; then
    bash /ctx/build_files/require-signature.sh "${IMAGE_REF}" /ctx/cosign.pub
fi

bash /ctx/build_files/verify.sh

dnf5 clean all
rm -rf /var/lib/dnf
