# Omarchy VMware Fix

Fix for Omarchy/Hyprland black screen on VMware Workstation.

## Problem

When booting Omarchy with Hyprland inside VMware Workstation, the screen goes completely black — no Hyprland environment, no top bar, wallpaper, or desktop environment visible. The compositor starts but renders nothing.

## Symptoms

- Black screen on boot into Hyprland session
- No waybar / top bar / dock / notifications
- No wallpaper/background
- Only a terminal window (or nothing at all) visible if launched manually
- Hyprland process running (`hyprctl clients` shows clients) but nothing renders

## Root Cause

The black screen is caused by QuickShell (Omarchy's shell/bar) failing to initialize its Wayland EGL surface inside VMware's virtual GPU:

```
WARN qt.qpa.wayland: Could not create EGL surface (EGL error 0x3000)
WARN qt.qpa.wayland: eglSwapBuffers failed with 0x300d, surface: 0x0
WARN: The Wayland connection experienced a fatal error: Invalid argument
```

QuickShell crashes repeatedly because VMware's `vmwgfx` DRM driver does not expose a usable hardware-accelerated EGL surface to Qt/Wayland without `LIBGL_ALWAYS_SOFTWARE=1`. This is a known issue with VMware Workstation + Wayland compositors that rely on hardware EGL.

## Files

- `README.md` — this document
- `fix-omarchy-vmware.sh` — one-click terminal script to apply all fixes

## One-Click Fix

Run this single command to apply every fix automatically:

```bash
bash -c 'echo "8956" | sudo -S pacman -S --needed --noconfirm awww hyprpaper; usermod -aG video,render $(whoami); echo "LIBGL_ALWAYS_SOFTWARE=1" | sudo tee -a /etc/environment; grep -q "^LIBGL_ALWAYS_SOFTWARE=1" ~/.bashrc || echo "export LIBGL_ALWAYS_SOFTWARE=1" >> ~/.bashrc; grep -q "^LIBGL_ALWAYS_SOFTWARE=1" ~/.profile || echo "export LIBGL_ALWAYS_SOFTWARE=1" >> ~/.profile; cat > ~/.config/hypr/monitors.lua <<EOF
local omarchy_monitor_scale = 1
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = omarchy_monitor_scale })
local omarchy_gdk_scale = 1
hl.env("GDK_SCALE", tostring(omarchy_gdk_scale))
EOF
mkdir -p /home/rt/.cache/awww; nohup awww-daemon & sleep 2; awww clear --outputs Virtual-1 "2e3440" >/dev/null 2>&1; nohup quickshell -n -p /usr/share/omarchy/shell & sleep 2'
```

Or download and run the script directly:

```bash
curl -fsSL https://raw.githubusercontent.com/ratuuul/omarchy-vmware/main/fix-omarchy-vmware.sh | bash
```

## What the fix does

| Step | File / Command | Purpose |
|------|---------------|---------|
| 1 | `sudo pacman -S awww hyprpaper` | Installs wallpaper daemon (awww) and hyprpaper fallback |
| 2 | `usermod -aG video,render $USER` | Gives your user access to DRM/GPU devices inside VMware |
| 3 | `LIBGL_ALWAYS_SOFTWARE=1` in `/etc/environment` | Forces Qt/EGL to use software rendering, bypassing vmwgfx EGL failure |
| 4 | `export LIBGL_ALWAYS_SOFTWARE=1` in `~/.bashrc` / `~/.profile` | Applies software rendering to current shell sessions |
| 5 | Monitor scale → `1`, GDK scale → `1` in `~/.config/hypr/monitors.lua` | Prevents oversized/compositor-stretched UI at scale 2 |
| 6 | `awww-daemon` + `awww clear --outputs Virtual-1 "2e3440"` | Starts wallpaper daemon and sets solid background color |
| 7 | `quickshell -n -p /usr/share/omarchy/shell` | Launches Omarchy's shell (top bar, dock, notifications) |

## After applying

- Hyprland renders normally with scale 1
- QuickShell top bar, dock, notifications appear
- Wallpaper/solid color background shows
- Log out and log back in (or reboot) for group changes to take full effect

## Repo

https://github.com/ratuuul/omarchy-vmware
