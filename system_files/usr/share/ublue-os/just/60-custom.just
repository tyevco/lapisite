# vim: set ft=make :

# Show the first-time setup steps in order
[group("my-pc")]
pc-setup:
    #!/usr/bin/env bash
    cat <<'EOF'
    Run these one at a time, checking each works before the next:

      1. ujust pc-check       check the GPU, on the host and in a container
      2. Open Steam, sign in, and test one game
      3. Install Battle.net in Faugus Launcher and test Diablo IV
      4. ujust pc-streaming   set up Sunshine for the Steam Deck
      5. sudo tailscale up    only if you want to stream away from home
      6. ujust pc-ssh GITHUB_USER
                              remote login, also your way in if graphics break
      7. ujust pc-wol         let the Deck wake this PC
      8. ujust pc-apps        Blender, Godot, KiCad, FreeCAD, OBS
      9. ujust pc-ubuntu-box  an Ubuntu container with GPU access for dev tools
     10. ujust pc-claude      Claude Code, in your home folder
     11. ujust pc-herdr       Herdr app and herdr-core, for running coding agents
     12. ujust pc-moshi       control this PC's terminals and agents from your phone
     13. ujust pc-minecraft   Minecraft Bedrock, or update it (needs 'gh auth login')
    EOF

# Check the GPU works on the host and inside containers
[group("my-pc")]
pc-check:
    #!/usr/bin/env bash
    set -euo pipefail
    echo "== Host"
    nvidia-smi --query-gpu=name,driver_version,memory.total --format=csv
    echo "== Container"
    podman run --rm --device nvidia.com/gpu=all --security-opt=label=disable \
        docker.io/library/ubuntu:24.04 nvidia-smi -L
    echo "== Current image"
    sudo bootc status

# Set a Sunshine login, then start it now and at every login
[group("my-pc")]
pc-streaming:
    #!/usr/bin/env bash
    set -euo pipefail
    service=app-dev.lizardbyte.app.Sunshine.service
    # Set the login before starting, so nobody else on the network can claim it.
    read -rp "Choose a Sunshine username: " user
    read -rsp "Choose a Sunshine password: " pass
    echo
    [[ -n "${user}" && -n "${pass}" ]] || { echo "Both are required." >&2; exit 1; }
    sunshine --creds "${user}" "${pass}"
    systemctl --user enable "${service}"
    systemctl --user restart "${service}"
    echo "Open https://localhost:47990 to pair the Steam Deck."
    echo "Your browser will warn about the certificate; that is expected."

# Allow SSH login with the public keys from a GitHub account
[group("my-pc")]
pc-ssh GITHUB_USER:
    #!/usr/bin/env bash
    set -euo pipefail
    user={{ quote(GITHUB_USER) }}
    keys="$(curl -fsSL "https://github.com/${user}.keys")"
    [[ -n "${keys}" ]] || { echo "${user} has no SSH keys on GitHub." >&2; exit 1; }
    echo "Anyone holding these keys will be able to log in as ${USER}:"
    echo "${keys}"
    read -rp "Continue? (y/N) " reply
    [[ "${reply,,}" == y* ]] || exit 1
    mkdir -p ~/.ssh
    chmod 700 ~/.ssh
    touch ~/.ssh/authorized_keys
    chmod 600 ~/.ssh/authorized_keys
    while IFS= read -r key; do
        grep -qxF -- "${key}" ~/.ssh/authorized_keys || printf '%s\n' "${key}" >>~/.ssh/authorized_keys
    done <<<"${keys}"
    sudo systemctl enable --now sshd.service
    echo "SSH is on. Password login is disabled."

# Turn on Wake-on-LAN for the wired connection
[group("my-pc")]
pc-wol:
    #!/usr/bin/env bash
    set -euo pipefail
    connection="$(nmcli -t -f UUID,TYPE connection show --active | awk -F: '$2 == "802-3-ethernet" {print $1; exit}')"
    [[ -n "${connection}" ]] || { echo "No active wired connection found." >&2; exit 1; }
    nmcli connection modify "${connection}" 802-3-ethernet.wake-on-lan magic
    nmcli connection up "${connection}"
    echo "Done. Wake-on-LAN must also be enabled in the BIOS."

# Install the desktop apps listed in /usr/share/lapisite/flatpaks.txt
[group("my-pc")]
pc-apps:
    #!/usr/bin/env bash
    set -euo pipefail
    flatpak remote-add --if-not-exists --user flathub https://dl.flathub.org/repo/flathub.flatpakrepo
    mapfile -t apps < <(sed 's/#.*//; s/[[:space:]]//g; /^$/d' /usr/share/lapisite/flatpaks.txt)
    flatpak install --user -y flathub "${apps[@]}"

# Install or update BedrockOnLinux, which runs Minecraft Bedrock for Windows
[group("my-pc")]
pc-minecraft:
    #!/usr/bin/env bash
    set -euo pipefail
    repo=Wyze3306/BedrockOnLinux
    app=io.github.wyze3306.BedrockOnLinux
    gh auth status >/dev/null 2>&1 || { echo "Run 'gh auth login' first. It is needed to verify the download." >&2; exit 1; }
    tag="$(gh release view --repo "${repo}" --json tagName --jq .tagName)"
    installed="$(flatpak info --user "${app}" 2>/dev/null | sed -n 's/^ *Version: //p' || true)"
    if [[ "${installed}" == "${tag#v}" ]]; then
        echo "BedrockOnLinux ${installed} is already the latest version."
        exit 0
    fi
    if grep -qxF "${app}" <<<"$(flatpak ps --columns=application)"; then
        echo "Close Minecraft and BedrockOnLinux first." >&2
        exit 1
    fi
    dir="$(mktemp -d)"
    trap 'rm -rf "${dir}"' EXIT
    file="${dir}/BedrockOnLinux-${tag#v}-x86_64.flatpak"
    echo "Downloading BedrockOnLinux ${tag#v}..."
    gh release download "${tag}" --repo "${repo}" --pattern "${file##*/}" --dir "${dir}"
    # Only accept a file built on GitHub by the project's own release workflow.
    gh attestation verify "${file}" --repo "${repo}" \
        --signer-workflow "${repo}/.github/workflows/build-app.yml" --deny-self-hosted-runners
    flatpak remote-add --if-not-exists --user flathub https://dl.flathub.org/repo/flathub.flatpakrepo
    flatpak install --user -y --or-update "${file}"
    echo "Open BedrockOnLinux and sign in with the Microsoft account that owns Minecraft."
    echo "'flatpak update' does not update it; run this again instead."

# Create an Ubuntu container with GPU access; enter it with "distrobox enter NAME"
[group("my-pc")]
pc-ubuntu-box NAME="ubuntu":
    distrobox create --nvidia --image docker.io/library/ubuntu:24.04 --name {{ quote(NAME) }} --home "$HOME/boxes/"{{ quote(NAME) }}

# Install Claude Code in your home folder, where it can update itself
[group("my-pc")]
pc-claude:
    #!/usr/bin/env bash
    set -euo pipefail
    installer="$(mktemp)"
    trap 'rm -f "${installer}"' EXIT
    curl -fsSL https://claude.ai/install.sh -o "${installer}"
    bash "${installer}"
    echo "Open a new terminal, go to a project folder and run: claude"

# Install the Herdr app and herdr-core in your home folder
[group("my-pc")]
pc-herdr:
    #!/usr/bin/env bash
    set -euo pipefail
    installer="$(mktemp)"
    trap 'rm -f "${installer}"' EXIT
    # Core first: the app's installer carries on if core fails to install.
    for part in core app; do
        curl -fsSL "https://releases.herdr.dev/${part}/install.sh" -o "${installer}"
        sh "${installer}"
    done
    echo "Open Herdr from your apps, or use 'hc' in a new terminal."

# Set up the Moshi phone app: SSH, moshi-hook, pairing and agent hooks
[group("my-pc")]
pc-moshi:
    #!/usr/bin/env bash
    set -euo pipefail
    command -v mosh-server >/dev/null || { echo "mosh is missing. Run 'ujust update' and reboot first." >&2; exit 1; }
    installer="$(mktemp)"
    trap 'rm -f "${installer}"' EXIT
    curl -fsSL https://getmoshi.app/install.sh -o "${installer}"
    sh "${installer}"
    hook="${HOME}/.local/bin/moshi-hook"

    # Pairing adds the phone's key here. Password login stays disabled.
    mkdir -p ~/.ssh
    chmod 700 ~/.ssh
    echo "Turning on SSH (keys only), and keeping your services running while logged out."
    sudo systemctl enable --now sshd.service
    sudo loginctl enable-linger "${USER}"

    echo
    echo "In Moshi, tap Easy Pair and scan this code. Don't share it: it grants access to this PC."
    "${hook}" host setup

    echo
    echo "For approvals and notifications, find your pairing token in Moshi under Settings > Setup Guide."
    read -rsp "Paste the token, or press Enter to skip: " token
    echo
    if [[ -n "${token}" ]]; then
        "${hook}" pair --token "${token}"
        "${hook}" install
    fi
    "${hook}" doctor
