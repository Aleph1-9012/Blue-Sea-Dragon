# Blue Sea Dragon for T3 Code

[Download blue-sea-dragon.json](https://github.com/Aleph1-9012/Blue-Sea-Dragon/releases/download/t3-v1.0.0/blue-sea-dragon.json) · [Release notes](https://github.com/Aleph1-9012/Blue-Sea-Dragon/releases/tag/t3-v1.0.0) · [Zeron edition](../README.md#install-in-zeron)

One file includes both palettes, the artwork and the motion. T3 loads it through its built-in theme picker. You can use it offline without a plugin, a patched app or a running script.

![The four koi, painted sidebar and tools launcher on a new T3 thread](../media/t3/launch.webp)

## Install

1. Download the **JSON** file above.
2. Open **Settings → Appearance → Add theme** in T3 Code.
3. Click **Choose files**, select `blue-sea-dragon.json` and click **Add theme**. T3 activates the theme.
4. Choose **Dark**, **Light** or **System**. Open a thread or start a new one to see the pond.

Tested with T3 Code 0.1.16 in Chromium and the Linux desktop app. Appearance settings are local to each browser or desktop profile. The [T3 mobile app uses its own themes](https://github.com/pingdotgg/t3code/blob/v0.1.16/docs/user/appearance.md#switch-themes-and-appearance).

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

## How it works

The original [koi](../artwork/pond/README.md) follow four curved paths. Each fish bends in five sections, with the tail trailing the turn. The pond fades behind messages to keep text readable. The jellyfish uses six layers of the [original painting](../artwork/panel/README.md). On short windows, it makes room for tools.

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
- [workspace.css](workspace.css) places the pond and paints the composer using [marks](marks/) rendered from the original Luau painters.
- [sidebar.css](sidebar.css) styles thread selection, Cerata and the provider icons.
- [panel.css](panel.css) paints the launcher and thread details, including the jellyfish and crab.

When updating for a T3 release, test a new thread, a populated conversation and a wide split with both details and launcher open. Check keyboard navigation and reduced motion in both appearances. T3 publishes its [stable CSS hooks](https://github.com/pingdotgg/t3code/blob/v0.1.16/packages/shared/src/themeCss.ts#L119). Some details, including launcher buttons and provider icons, also depend on the app's markup.
