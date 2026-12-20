# Blue Sea Dragon for Antigravity

[Download the desktop plugin](https://github.com/Aleph1-9012/Blue-Sea-Dragon/releases/download/v1.0.11/Blue-Sea-Dragon-Antigravity.zip) · [CLI palettes](#antigravity-cli) · [Google’s theme guide](https://antigravity.google/docs/themes/)

Four painted koi swim between water lilies on Home and Chat. On Home, the lower pair swim on either side of the greeting. A crab rests on driftwood above an orchid jellyfish. Antigravity fades the pond toward the bottom of Home and the theme softens it behind the reading column in Chat.

![Dark Chat wallpaper in an illustrative conversation](../media/antigravity/dark-chat.webp)

## Antigravity App

Use the [desktop app](https://antigravity.google/releases/?tab=hub) **2.42.0 or later**. Antigravity Web and the separate IDE do not load this App theme.

1. Extract `Blue-Sea-Dragon-Antigravity.zip`. Find the `blue-sea-dragon` folder containing `plugin.json`.
2. Copy that folder to `~/.gemini/config/plugins/` (on Windows, `%USERPROFILE%\.gemini\config\plugins\`). If you use the CLI, you can instead run the command below from the folder containing `blue-sea-dragon`.
3. Enable **Blue Sea Dragon** in Plugins if needed. In **Settings → Appearance**, choose **Blue Sea Dragon** for **Dark Theme Preset** and **Light Theme Preset**. Switch to **Default** at any time to return to the stock palette.

```sh
agy plugin install ./blue-sea-dragon
```

The final path should be `~/.gemini/config/plugins/blue-sea-dragon/plugin.json`. From a checkout of this repository, you can skip extraction and run `agy plugin install ./antigravity/blue-sea-dragon` from the repo root.

Antigravity applies the sidebar and card colors to its own controls. The brushstroke borders and Cerata fans sit on the pond side of the panel edges. The App theme API keeps the native sidebar, tools and agent-bar layouts and icons.

The plugin uses native color and syntax tokens plus self-contained SVG wallpapers. It has no scripts, services, network requests or app patches. The koi replay short swims from Blue Sea Dragon’s school simulation. The head leads the turn, the fins paddle through glides and the tail follows the body’s bend. The jellyfish follows a 32-second track. The wallpapers loop independently of the conversation. Each view starts its own playback and the fish cannot react to live obstacles.

Turn on reduced motion in your operating system to pause the artwork. Antigravity’s **Strong contrast** setting further dims the wallpaper behind chat text.

![Light Home wallpaper in an illustrative composer](../media/antigravity/light-home.webp)

The images above use the local preview layout. Open [preview.html](preview.html) in a browser from a local checkout to see the animated wallpapers, switch views and compare palettes. Antigravity supplies the final controls and typography.

## Antigravity CLI

For [CLI 1.6.1 or later](https://antigravity.google/docs/themes/?tab=cli), save the [dark JSON](https://github.com/Aleph1-9012/Blue-Sea-Dragon/releases/download/v1.0.11/blue-sea-dragon-dark.json) or [light JSON](https://github.com/Aleph1-9012/Blue-Sea-Dragon/releases/download/v1.0.11/blue-sea-dragon-light.json). The following command imports the dark file from your Downloads folder in the CLI.

```text
/theme import ~/Downloads/blue-sea-dragon-dark.json
```

The CLI themes set text, tool, diff and syntax colors. They leave the terminal background alone. Set `paintScreen` to `true` in your copy to let the CLI paint the background too. The animated artwork belongs to the desktop app.

## Build and verify

The downloads are ready to use. To regenerate them from the original art, install Python 3.10+, Pillow, NumPy, ImageMagick 7 and Node.js 20+. Only the build and tests need these tools. Run these commands from the repository root.

```sh
python3 -B antigravity/build.py
python3 -B antigravity/test_plugin.py
python3 -B antigravity/test_motion.py
agy plugin validate --strict ./antigravity/blue-sea-dragon
agy plugin validate --strict ./antigravity/Blue-Sea-Dragon-Antigravity.zip
```

[build.py](build.py) maps Zeron’s [dark](../ds/themes/zeron-dark.json) and [light](../ds/themes/zeron-light.json) tokens to Antigravity presets. [water.py](water.py) arranges the [koi and plants](../artwork/pond/) and [panel paintings](../artwork/panel/) using the same [pigment](../t3/pond.py) and [jellyfish](../t3/panel.py) helpers as T3. Each SVG embeds its own brush textures and stays within Antigravity’s 512 KiB limit.

Edit the generator to keep changes across builds. The plugin manifest is maintained in [plugin.json](blue-sea-dragon/plugin.json).

### Motion

[sample.mjs](sample.mjs) runs the [JavaScript port](../t3/live/koi.mjs) of [Zeron’s swim model](../ds/blue_dragon/swim_motion.luau) at 48 steps per second. Each clip starts in a glide and ends near the same position and heading. [swim.py](swim.py) samples every third step, fits the body and fin movements to the painted layers, and blends the overlapping glides. Chromium interpolates the resulting tracks at display refresh. The plugin contains only the generated artwork and JSON files.

The Home and Chat banks use different camera positions and starting points to keep the greeting and text clear. The SVG joints approximate the continuous bends of Zeron’s shader. To retune a route, change the selected recording in the sampler and verify that the loop still closes before moving the bank in [water.py](water.py).
