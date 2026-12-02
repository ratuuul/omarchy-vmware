#!/bin/bash

# Omarchy/Hyprland VMware Black Screen Fix
# Fixes: QuickShell (Omarchy shell/bar) failing to initialize EGL surface in VMware
# Issue: QuickShell crashes with "Could not create EGL surface" in VMware Workstation
# Fix: Force software OpenGL rendering, add DRM groups, fix monitor scale, set wallpaper

set -e

echo "=============================================="
echo "  Omarchy VMware Black Screen Fix"
echo "  Fixing: EGL surface error in QuickShell"
echo "=============================================="
echo ""

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Prompt for sudo upfront so all sudo commands later work without extra prompts
if [ "$EUID" -ne 0 ]; then
    echo -e "${YELLOW}This script needs sudo for some operations.${NC}"
    sudo -v || {
        echo -e "${RED}Failed to authenticate with sudo. Please run again with valid credentials.${NC}"
        exit 1
    }
    echo -e "${GREEN}Sudo authentication successful.${NC}"
    echo ""
fi

# Step 1: Install wallpaper daemon (awww) and hyprpaper
echo -e "${GREEN}[1/7]${NC} Installing wallpaper tools (awww, hyprpaper)..."
if command -v pacman &>/dev/null; then
    sudo pacman -S --needed --noconfirm awww hyprpaper 2>/dev/null || {
        echo -e "${YELLOW}awww already installed or not available${NC}"
    }
else
    echo -e "${YELLOW}pacman not found. Please install awww and hyprpaper manually.${NC}"
fi
echo ""

# Step 2: Add user to DRM groups (video, render) for hardware access
echo -e "${GREEN}[2/7]${NC} Adding user to video and render groups..."
CURRENT_USER=$(whoami)
sudo usermod -aG video,render "$CURRENT_USER" 2>/dev/null || {
    echo -e "${YELLOW}User is already in video/render groups or usermod failed${NC}"
}
echo "  Added: video, render (may need logout to take effect)"
echo ""

# Step 3: Set LIBGL_ALWAYS_SOFTWARE=1 in /etc/environment (permanent fix)
echo -e "${GREEN}[3/7]${NC} Setting LIBGL_ALWAYS_SOFTWARE=1 in /etc/environment..."
if ! grep -q "^LIBGL_ALWAYS_SOFTWARE=1" /etc/environment 2>/dev/null; then
    echo "LIBGL_ALWAYS_SOFTWARE=1" | sudo tee -a /etc/environment > /dev/null
    echo -e "  ${GREEN}Added to /etc/environment${NC}"
else
    echo -e "  ${YELLOW}Already set in /etc/environment${NC}"
fi
echo ""

# Step 4: Also set for current shell sessions (bashrc, profile)
echo -e "${GREEN}[4/7]${NC} Setting software rendering for current shell..."
if ! grep -q "LIBGL_ALWAYS_SOFTWARE=1" ~/.bashrc 2>/dev/null; then
    echo 'export LIBGL_ALWAYS_SOFTWARE=1' >> ~/.bashrc
    echo -e "  ${GREEN}Added to ~/.bashrc${NC}"
else
    echo -e "  ${YELLOW}Already set in ~/.bashrc${NC}"
fi

if ! grep -q "LIBGL_ALWAYS_SOFTWARE=1" ~/.profile 2>/dev/null; then
    echo 'export LIBGL_ALWAYS_SOFTWARE=1' >> ~/.profile
    echo -e "  ${GREEN}Added to ~/.profile${NC}"
else
    echo -e "  ${YELLOW}Already set in ~/.profile${NC}"
fi
echo ""

# Step 5: Fix monitor scale (change from auto/2 to 1) and GDK scale
echo -e "${GREEN}[5/7]${NC} Fixing monitor scale (scale=1, gdk_scale=1)..."
mkdir -p ~/.config/hypr
cat > ~/.config/hypr/monitors.lua << 'EOF'
-- See https://wiki.hypr.land/Configuring/Basics/Monitors/
-- List current monitors and supported resolutions with: hyprctl monitors all

-- Monitor scale is Hyprland's scale for the output. It sizes everything
-- Wayland-native, accepts fractions (1.6, 1.75), and applies immediately.
-- "auto" lets Hyprland pick per display.
local omarchy_monitor_scale = 1
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = omarchy_monitor_scale })

-- Configure a specific monitor.
-- hl.monitor({ output = "DP-2", mode = "2560x1440@144", position = "0x0", scale = 1 })

-- Portrait/rotated secondary monitor (transform: 1 = 90°, 3 = 270°).
-- hl.monitor({ output = "DP-2", mode = "preferred", position = "auto", scale = 1, transform = 1 })

-- GDK scale is GDK_SCALE, the factor GTK draws its own UI at. It's what
-- sizes X11/XWayland windows, which Omarchy leaves unscaled so they stay
-- crisp instead of being stretched by the compositor. GTK only honors whole
-- numbers, so use the nearest integer to the monitor scale, and restart an
-- app for a change to reach it.
local omarchy_gdk_scale = 1
hl.env("GDK_SCALE", tostring(omarchy_gdk_scale))
EOF
echo -e "  ${GREEN}Updated ~/.config/hypr/monitors.lua${NC}"
echo ""

# Step 6: Configure hyprpaper (fallback wallpaper config)
echo -e "${GREEN}[6/7]${NC} Configuring hyprpaper wallpaper..."
mkdir -p ~/.config/hypr
cat > ~/.config/hypr/hyprpaper.conf << 'EOF'
# Hyprpaper configuration
# Set a solid color background
preload = /usr/share/backgrounds/archlinux/archlogo.png
wallpaper = *,solid #2e3440
EOF
echo -e "  ${GREEN}Created ~/.config/hypr/hyprpaper.conf${NC}"
echo ""

# Step 7: Start wallpaper daemon (awww) and QuickShell
echo -e "${GREEN}[7/7]${NC} Starting wallpaper daemon and QuickShell..."
mkdir -p ~/.cache/awww

# Start awww daemon if not already running
if ! pgrep -x awww-daemon > /dev/null; then
    echo "  Starting awww-daemon..."
    nohup awww-daemon > /tmp/awww-daemon.log 2>&1 &
    sleep 2
    echo -e "  ${GREEN}awww-daemon started${NC}"
else
    echo -e "  ${YELLOW}awww-daemon already running${NC}"
fi

# Set wallpaper color
echo "  Setting wallpaper color to #2e3440..."
awww clear --outputs Virtual-1 "2e3440" 2>/dev/null || {
    echo -e "  ${YELLOW}Could not set wallpaper color (may need to login again)${NC}"
}

# Start QuickShell if not already running
if ! pgrep -x quickshell > /dev/null; then
    echo "  Starting QuickShell with software rendering..."
    export LIBGL_ALWAYS_SOFTWARE=1
    nohup quickshell -n -p /usr/share/omarchy/shell > /tmp/quickshell.log 2>&1 &
    sleep 3
    echo -e "  ${GREEN}QuickShell started${NC}"
else
    echo -e "  ${YELLOW}QuickShell already running${NC}"
fi
echo ""

# Final summary
echo "=============================================="
echo "  Fix Applied Successfully!"
echo "=============================================="
echo ""
echo "What was done:"
echo "  1. Installed awww and hyprpaper wallpaper tools"
echo "  2. Added user to video/render groups (DRM access)"
echo "  3. Set LIBGL_ALWAYS_SOFTWARE=1 (software rendering)"
echo "  4. Fixed monitor scale to 1 (prevents oversized UI)"
echo "  5. Configured hyprpaper with solid color wallpaper"
echo "  6. Started awww-daemon with wallpaper color #2e3440"
echo "  7. Started QuickShell (bar, dock, notifications)"
echo ""
echo -e "${YELLOW}IMPORTANT:${NC} For full effect, log out and log back in!"
echo "  (Group changes and /etc/environment need a new session)"
echo ""
echo "To verify fix worked:"
echo "  pgrep quickshell  # Should show a running process"
echo "  hyprctl layers   # Should show omarchy-bar, omarchy-dock layers"
echo "  awww query       # Should show wallpaper color"
echo ""
echo "If screen is still black after login:"
echo "  Log out and back in, or reboot the VM"
echo ""