# Blue Sea Dragon for T3 Code

**[Download desktop setup · 2.44 MB](https://github.com/Aleph1-9012/Blue-Sea-Dragon/releases/download/v1.0.10/Blue-Sea-Dragon-Setup.zip)**

For T3 Code desktop **0.1.16 and 0.1.17** with about 170 MB of free space.

The compact download includes the real-time koi, drifting petals, ripples and orchid jellyfish. It uses the web client already on your computer and makes a separate copy in your home folder. Setup works offline without developer tools, administrator access or a background service.

## Quick start

1. **Extract the ZIP** and open **Blue Sea Dragon Setup**. Run only the file for your system.

   | Windows | macOS | Linux |
   | --- | --- | --- |
   | `Windows.cmd` | `Mac.command` | `Linux.sh` → Run in Terminal |

2. **Copy the folder path** printed by setup. In T3 Code, save your draft and open **View → Use Custom Frontend…**. Tap **Alt** on Linux or Windows if the menu is hidden.
3. **Paste the path** and choose **Trust and Use** if you trust the build. [Custom frontends](https://github.com/pingdotgg/t3code/blob/main/docs/user/custom-frontends.md) run with desktop permissions and can access your conversations and connected environments.

Keep the version folder inside **Blue Sea Dragon** in your home folder. You can now remove the ZIP and extracted setup files. In **Settings → Appearance**, select **T3 Code** or the original **Blue Sea Dragon**. Open a thread and expand the details panel for the jellyfish.

Both dark and light appearances work. The [optional JSON theme](../README.md#make-it-yours) gives you editable colors and motion controls. Other themes, including duplicates with a different theme ID, keep their own styling.

## Updates and troubleshooting

- **Already installed**. Setup leaves existing files alone. To reinstall the same version, restore the bundled frontend and move the previous version folder aside first.
- **T3 Code not found**. Pass the full desktop executable path to the setup file. For example, on Linux open a terminal in the extracted folder and run `sh Linux.sh "/path/to/T3-Code-x86_64.AppImage"`. On Windows, drag the desktop executable onto `Windows.cmd`.
- **Prefer to skip setup**. If you have the full version-specific ZIP, extract it into a permanent folder. In step 3 use the folder containing `index.html` and `INSTALL.txt`. This also works if your system blocks scripts.
- **Before updating T3 or removing the theme**, choose **View → Restore Bundled Frontend**. After updating T3 Code, select a matching desktop build in a separate folder. T3 keeps using the selected web client until you switch.
- **No animation**. Check your system’s reduced motion setting and the optional theme’s `--bsd-motion` control. WebGL 2 draws the artwork at display resolution. If a device lacks support for a layer, that layer uses CSS animation. A short window hides the jellyfish to leave room for tools.
- **Compatibility**. Tested setup on Linux with T3 Code 0.1.16 and 0.1.17. The ZIP includes setup scripts. macOS and Windows desktop installs have not been verified. For a regular web browser, use the [JSON edition](../README.md).

## Build the ZIP on Linux

Contributors need Python 3.10+, Node.js 20+, ImageMagick 7 and a supported official desktop build. Run from the repository root, choosing a new destination for each build.

```sh
python3 -B t3/live/check.py
python3 -B t3/live/test_setup.py
python3 -B t3/live/build.py "$HOME/Blue-Sea-Dragon" --compact --archive
```

Set `T3_APP=/path/to/t3code` for the integration test and add `--app /path/to/t3code` to the build command if the Electron executable is outside `~/.local/opt/t3code/`.

`--compact` creates `Blue-Sea-Dragon-Setup.zip`. Publish it alongside `blue-sea-dragon.json` on the GitHub release. Both supported clients must produce the same compact ZIP. The setup verifies theme files before copying the web client and publishing the finished folder.

`--archive` also packages the complete frontend for the installed version. Keep the full ZIP for local use or offline installation. The installed frontend includes the T3 and Blue Sea Dragon licenses and the client’s third-party notices.

## Motion sources

- `koi.mjs` ports the four profiles and fixed 48 Hz steps in
  `swim_motion.luau`, plus the spine, pigment, fin displacement, and rise
  calculations from `swimmers.luau`. Frames interpolate adjacent steps.
- `pond.mjs` ports `pond.luau` and `koi_water.luau`. Floating pieces react
  to contact and the school occasionally surfaces in open water.
- `jelly.mjs` ports the two shader passes from `jellyfish.luau`. It uses
  every 16-bit pose in the original 32-second cycle. Hidden windows stop drawing.
  The jellyfish resumes at the elapsed phase while the koi continue from their last visible position.
- `divider.mjs` draws the composer brush from `ink.luau` at display resolution.
  The editor reuses that print for the focus sweep and the fade on blur.
- `main.mjs` waits for T3 to paint its workspace. `live.mjs` loads each scene
  when it becomes visible and moves its canvas between views. `render.mjs`
  handles WebGL. Only a failed layer needs the CSS fallback.
- `build.py` combines the atlas planes and checks the decoded pixels of
  every converted WebP, including RGB under transparent edges.
