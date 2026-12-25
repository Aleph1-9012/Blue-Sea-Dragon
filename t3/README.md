# Blue Sea Dragon for T3 Code

**[Desktop setup · 2.44 MB](https://github.com/Aleph1-9012/Blue-Sea-Dragon/releases/download/v1.0.13/Blue-Sea-Dragon-Setup.zip)** · [Download JSON](https://github.com/Aleph1-9012/Blue-Sea-Dragon/releases/download/v1.0.13/blue-sea-dragon.json) · [Zeron edition](../README.md#install-in-zeron)

Choose [**desktop setup**](live/README.md) for the Zeron swimming simulation, interactive pads and ripples. Extract the ZIP, run the setup file for your computer and paste the folder it prints into **View → Use Custom Frontend**.

The **JSON theme** below works on desktop and web through the built-in theme picker. It includes both palettes and uses CSS animation. Both editions work offline without a separate background process.

![The four koi, painted sidebar and tools launcher on a new T3 thread](../media/t3/launch.webp)

## Install the JSON theme

1. Choose **Download JSON** above.
2. Open **Settings → Appearance → Add theme** in T3 Code.
3. Click **Choose files**, select `blue-sea-dragon.json` and click **Add theme**. T3 activates the theme.
4. Choose **Dark**, **Light** or **System**. Open a thread or start a new one to see the pond.

Tested in Chromium with T3 Code 0.1.16 and on Linux desktop with 0.1.16 and 0.1.17. Appearance settings are local to each browser or desktop profile. The [T3 mobile app uses its own themes](https://github.com/pingdotgg/t3code/blob/v0.1.16/docs/user/appearance.md#switch-themes-and-appearance).

To update, import the next JSON and choose **Update existing**. Choose **Keep both** to preserve your edits. To switch back, select **T3 Code** in Appearance. The theme picker shortcut is **Ctrl+Alt+A** on Linux and Windows or **⌘+Option+A** on macOS.

## Make it yours

In **Settings → Appearance**, click the pencil on **Blue Sea Dragon**. Edit the palette there, or open **Custom CSS** and change the values in the first block. Click **Save changes**. Duplicate the theme first if you want a separate personal copy.

| Setting | Default | Try this |
| --- | --- | --- |
| `--bsd-motion` | `running` | `paused` keeps the koi and jellyfish still. The theme also respects your system’s reduced motion preference. |
| `--bsd-pond-opacity` | `1` | `0.45` softens the fish and lilies. Use `0` to hide them. |
| `--bsd-panel-art` | `block` | `none` hides the crab, jellyfish and trailing branch. |
| `--bsd-brush-opacity` | `0.78` | `0.35` softens the composer brushstroke. |
| `--bsd-ink` | `light-dark(#265ace,#96bcef)` | Set a link color for each palette, light first. |

To keep the branch and worktree row below your messages, enable **Settings → Appearance → Composer context**. T3 controls the layout and actions.

![A sample conversation with the inline thread details card](../media/t3/night.webp)

![The same sample conversation on warm paper](../media/t3/day.webp)

## How the JSON theme works

The four [koi](../artwork/pond/README.md) swim along smooth loops. Each tail turns at its narrow joint and follows the body through turns. The fish and lily pads shrink to fit narrow windows and stop growing at their original Zeron sizes. The pond fades behind messages to keep text readable.

The jellyfish follows positions and headings sampled from Zeron’s 32-second swim. Its bell pulses while two groups of arms trail the turn. The build combines the six [original layers](../artwork/panel/README.md) into three moving parts. On short windows, it makes room for tools.

T3's [theme format](https://github.com/pingdotgg/t3code/blob/v0.1.16/docs/user/appearance.md#custom-css) uses CSS. The swimming paths loop, while Zeron runs a live Luau simulation. T3 keeps its own tool actions, provider setup and thread groups. The theme recognizes the built-in OpenAI, Claude and Antigravity marks. Other providers keep their own icons. The screenshots show a local demo project with sample messages.

## Build from source

Only contributors need these steps. Use Python 3.10 or later with NumPy and Pillow with WebP support, plus ImageMagick 7 with the `magick` command on your path. Run from the repository root.

```sh
python -m venv /tmp/blue-sea-dragon-build
. /tmp/blue-sea-dragon-build/bin/activate
python -m pip install numpy 'Pillow>=11.3'
python -B t3/build.py
python -B t3/test_theme.py
```

[build.py](build.py) maps the [Zeron palettes](../ds/themes/) to T3's 61 color roles and embeds the art as WebP and SVG. It checks T3's [100,000-character CSS limit](https://github.com/pingdotgg/t3code/blob/v0.1.16/packages/contracts/src/server.ts#L1019) and [256 KiB file limit](https://github.com/pingdotgg/t3code/blob/v0.1.16/apps/web/src/components/settings/ThemeImportDialog.tsx#L38).

- [pond.py](pond.py) builds the pigments, body bends, swim paths and ripple.
- [paint.py](paint.py) encodes the images and packages the SVG backgrounds.
- [panel.py](panel.py) samples the jellyfish pose track and assembles its moving layers.
- [workspace.css](workspace.css) places the pond and paints the composer using [marks](marks/) rendered from the original Luau painters.
- [sidebar.css](sidebar.css) styles thread selection, Cerata and the provider icons.
- [panel.css](panel.css) paints the launcher and thread details, including the jellyfish and crab.

When updating for a T3 release, test a new thread, a populated conversation and a wide split with both details and launcher open. Check keyboard navigation and reduced motion in both appearances. T3 publishes its [stable CSS hooks](https://github.com/pingdotgg/t3code/blob/v0.1.16/packages/shared/src/themeCss.ts#L119). Some details, including launcher buttons and provider icons, also depend on the app's markup.
