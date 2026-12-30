# lapisite

My PC's operating system, built from this repo. It is
[Bazzite DX for NVIDIA](https://dev.bazzite.gg) plus the additions below.
GitHub rebuilds it every Monday and Thursday, and the PC picks up the new
version at its next update and reboot.

| Already in Bazzite DX | Added here |
|---|---|
| Steam, Lutris, NVIDIA driver | Sunshine, Faugus Launcher, Google Chrome |
| Docker, Podman, Distrobox, VS Code, virt-manager | git, git-lfs, gh, uv, mosh |
| Tailscale (installed) | Tailscale (switched on), Wake-on-LAN tool |
| NVIDIA container support | OpenOCD, dfu-util, stlink, USB access for common boards |

## Install

1. Back up anything you need. **Installing erases the drive you choose.**
2. Push this repo to GitHub and wait for **Build image** to pass in Actions.
3. On GitHub, open the package's settings and make it **public**, or the PC
   can't download it. Never put passwords or keys in this repo.
4. Install stock Bazzite from [bazzite.gg](https://bazzite.gg), choosing
   desktop, a recent NVIDIA card, and KDE. If you use Secure Boot, follow its
   prompts to enroll the key.
5. Check that the desktop and a game work, then switch to this image:

   ```bash
   sudo bootc switch ghcr.io/tyevco/lapisite:latest
   ```

   ```bash
   systemctl reboot
   ```

6. Run `ujust pc-setup` and follow the list.

## Change something

| To change | Edit |
|---|---|
| System packages | `build_files/packages.txt` |
| Desktop apps | `system_files/usr/share/lapisite/flatpaks.txt` |
| `ujust pc-*` commands | `system_files/usr/share/ublue-os/just/60-custom.just` |
| Any other system file | `system_files/`, which is copied onto `/` |

Push, wait for the build, then run `ujust update` and reboot. Pull requests are
built and checked without being published. If a build fails, nothing is
published and the PC stays on its current version.

Keep project tools such as CUDA, PyTorch and ComfyUI out of the image. Use a
container (`ujust pc-ubuntu-box`) or `uv` for each project.

Claude Code (`ujust pc-claude`) and Herdr (`ujust pc-herdr`) install in your home
folder, because they update themselves and the image is read-only. Containers made with `ujust pc-ubuntu-box`
have their own home folder, so install them again inside any you want them in.

## If an update breaks something

Choose the previous version in the boot menu. To make that permanent:

```bash
sudo bootc rollback
```

Each build also has a dated tag, so you can stay on a known-good one, for
example during a Diablo season launch:

```bash
sudo bootc switch ghcr.io/tyevco/lapisite:YYYYMMDD
```

Switch back to `:latest` afterwards to get updates again.

## Good to know

- **Streaming needs a logged-in desktop.** To stream after a remote restart,
  turn on automatic login in KDE's settings.
- **Keep a monitor or dummy HDMI plug connected** for streaming at first.
  `ujust setup-sunshine virtual-monitor` is Bazzite's option for going without.
- **Fedora's desktop firewall allows ports above 1024**, so Sunshine works
  without firewall changes. Use Tailscale away from home; don't forward router
  ports to this PC.
- **SSH is off** until you run `ujust pc-ssh` or `ujust pc-moshi`, and then only
  accepts keys. Don't use `tailscale up --ssh`: it stops Moshi's key from working.
- GitHub pauses scheduled builds after 60 days without activity in a public
  repo. Re-enable them from the Actions tab.

## Optional: signed updates

This makes the PC refuse updates not signed with your key. Do it after the
basics work.

```bash
COSIGN_PASSWORD="" cosign generate-key-pair
```

```bash
gh secret set SIGNING_SECRET < cosign.key
```

Then commit `cosign.pub`. Never commit `cosign.key`, and store a copy safely:
if you lose it, you'll need to switch the PC to a stock image to recover.
