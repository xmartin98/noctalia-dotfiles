# 🌙 Noctalia Dotfiles

New PC, same night shift. My Noctalia setup for CachyOS and Hyprland, with hover panels, a compact launcher, and a theme carousel for when one wallpaper is clearly insufficient.

![Noctalia Control Center in pink over a castle wallpaper](screenshots/castle-control-center.png)

| Ocean theme | Tiled desktop |
| --- | --- |
| [![Blue Control Center over a seaside wallpaper](screenshots/ocean-control-center.png)](screenshots/ocean-control-center.png) | [![Hyprland desktop with a music player, terminal, and system monitor](screenshots/tiled-desktop.png)](screenshots/tiled-desktop.png) |

## What's inside

- A floating dock, a compact launcher, and a bar with hover panels for the calendar, weather, notifications, and audio.
- A dark theme, a custom lock screen, and a wallpaper carousel with 24 themes and previews.
- Three local plugins, a Hyprland module for the shortcuts, and an optional greeter theme.

## Make yourself at home

This setup was tested with **Noctalia 5.8.0** and **Hyprland 0.57.2** on CachyOS. You'll need Python 3 and Git. Install Adwaita Sans for the same typography and `swash` for the clipboard image action. The dock pins Brave, Nautilus, and Kitty.

Run `hyprctl monitors` inside Hyprland to find your connector names. Then close Noctalia and install the profile with your regular user account.

```bash
git clone https://github.com/xmartin98/noctalia-dotfiles.git
cd noctalia-dotfiles

# Laptop with a single built-in display
python3 install.py --primary eDP-1

# Desktop with two displays
python3 install.py --primary DP-2 --secondary HDMI-A-1
```

Add `--dry-run` to preview changes. Running the installer without monitor flags uses the original `DP-1` and `HDMI-A-1` layout. The full bar and lock-screen clock go on the primary display, and the secondary bar starts disabled.

The installer prints a backup path if it replaces files. To undo a replacement, copy the saved file back to its original location. Preferences already saved through the Noctalia UI can take precedence over the installed profile. Set your weather location and reconnect calendars in Settings after starting Noctalia. [Noctalia configuration guide](https://docs.noctalia.dev/noctalia/configuration/?section=where-should-i-edit)

## Give it some keys

Add `require("config.noctalia")` to your `hyprland.lua` to load the installed [Hyprland module](files/hypr/noctalia.lua). Keep one binding per key combination if your setup already defines shortcuts. If your session needs an autostart entry, add `hl.exec_cmd("noctalia")` to your Hyprland startup callback or use your distribution's autostart configuration.

| Shortcut | Action |
| --- | --- |
| `Super + Shift + T` | Open the theme carousel |
| `←` / `→`, `Enter`, `Esc` | Browse, apply, or close the carousel |
| `Super + A` | Open the app launcher |
| `Super + X` | Toggle Control Center |
| `Super + Shift + Tab` | Open Overview |

For the Overview shortcut, install and enable `omerfuyar/overview` from Noctalia's Plugin Store. [Noctalia plugin guide](https://docs.noctalia.dev/noctalia/v5.7.0/plugins/)

## Give the login screen the night shift, too

If you use Noctalia Greeter, merge the relevant sections from [the greeter preset](greeter/appearance.toml) into `/var/lib/noctalia-greeter/greeter.toml`, keeping the machine's existing settings. Copy [pink-clouds.jpg](files/pictures/Wallpapers/walls-catppuccin-mocha-master/walls-catppuccin-mocha-master/pink-clouds.jpg) to the path in the preset and make sure the greeter can read it.

## Wallpaper credits

The bundle is about 52 MiB. Twenty wallpapers come from the [orangci/walls-catppuccin-mocha collection](https://github.com/orangci/walls-catppuccin-mocha), and four are from my local collection. The bundle is for personal use.
