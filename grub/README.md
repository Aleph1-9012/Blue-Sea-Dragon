# Blue Sea Dragon for GRUB

The Blue Sea Dragon pond as your boot menu. Koi swim under the glass, a moon jelly drifts and petals float by while GRUB waits for you.

![The Blue Sea Dragon boot menu](media/pond.webp)

The koi, jelly, lily pads and ink come from the template's own paintings in `assets/`.

## Install

On a Linux computer that boots with GRUB:

```sh
git clone https://github.com/Aleph1-9012/Blue-Sea-Dragon.git
cd Blue-Sea-Dragon
sudo ./grub/install.sh
```

It asks which profile fits your screen. You can also name one:

| Profile | For screens |
| --- | --- |
| `720p` | 1280×720 and small laptops |
| `1080p` | 1920×1080 |
| `1440p` | 2560×1440 and larger |

```sh
sudo ./grub/install.sh 1440p
```

Run it again to switch profiles. You see the theme at the next boot.

If your GRUB menu is hidden, as it is on most Ubuntu installs, the installer shows it for 5 seconds so you can see the pond. Pick another wait with `--timeout`:

```sh
sudo ./grub/install.sh 1080p --timeout 10
```

## Live or still

The pond moves when your GRUB can load it:

- **GRUB 2.12 and 2.14 on Debian, Ubuntu and their family** get the live pond. Both BIOS and UEFI work.
- **Secure Boot on:** GRUB loads only signed modules, so you see the still pond. Everything else looks the same.
- **Other GRUB versions:** the still pond.
- **Other distributions:** the still pond. Add `--live` to try the moving one.

Hold **Shift** while GRUB starts to skip the pond for that boot.

For the still pond everywhere:

```sh
sudo ./grub/install.sh 1080p --still
```

## Remove it

```sh
sudo ./grub/install.sh --uninstall
```

Your previous GRUB look returns at the next boot.

## What the installer changes

- It copies one profile to `/boot/grub/themes/blue-sea-dragon` (`/boot/grub2` on some systems).
- It writes its settings to `/etc/default/grub.d/99-blue-sea-dragon.cfg`. If your system has no `grub.d` folder, it adds a marked block to `/etc/default/grub`.
- It adds `/etc/grub.d/99_blue-sea-dragon`, which turns the pond on.
- It runs `grub-mkconfig` and checks the result with `grub-script-check` before it replaces `grub.cfg`. If anything fails, it puts everything back.

It never runs `grub-install`. It never changes your boot entries, kernel options, disks or EFI settings.

It keeps a serial console if you use one.

## What's here

- `themes/` has the three profiles: theme, art and fonts.
- `live/` has the pond module: its C source, `SHA256SUMS` and a build for each GRUB version and platform.
- `tools/build.py` paints the theme art from `assets/`.
- `install.sh` is the installer.

## Rebuilding

You don't need to rebuild anything to install. These are for changing the theme.

The art needs Python 3 with Pillow and NumPy, plus `grub-mkfont`, Inter and DejaVu Sans Mono:

```sh
python3 grub/tools/build.py
```

The module needs the GNU GRUB 2.12 and 2.14 source releases, and the tools to build GRUB:

```sh
bash grub/live/build.sh path/to/grub-2.12 path/to/grub-2.14 /tmp/bsd-build
```

It builds `bsd_live.mod` for each version, for BIOS (`i386-pc`) and UEFI (`x86_64-efi`), and writes `SHA256SUMS`.

## License

- The pond module (`live/bsd_live.c` and the built `bsd_live.mod` files) is GPL-3.0-or-later, like GRUB, which it runs inside. See [live/COPYING](live/COPYING).
- The menu fonts come from Inter, under the SIL Open Font License 1.1. See [licenses/Inter-OFL.txt](licenses/Inter-OFL.txt).
- The console font comes from DejaVu Sans Mono. See [licenses/DejaVu.txt](licenses/DejaVu.txt).
- Everything else is MIT, like the rest of this repo. See [LICENSE](../LICENSE).
