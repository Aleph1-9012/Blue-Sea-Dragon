# Blue Sea Dragon

An ink-painted theme for **Zeron**, **T3 Code** and **Google Antigravity**. Four koi swim among lily pads, joined by a crimson crab and an orchid jellyfish. All three editions include light and dark palettes.

**New in Zeron** · [Choose Standard, Fast or Ultrafast for GPT-6.2 Sol](#ultrafast-in-zeron)

| App | Download | Installation |
| --- | --- | --- |
| Google Antigravity · desktop 2.42.0+ | **[Theme plugin · 1.27 MB](https://github.com/Aleph1-9012/Blue-Sea-Dragon/releases/download/v1.0.14/Blue-Sea-Dragon-Antigravity.zip)** | [Install in Antigravity](#install-in-antigravity) |
| Antigravity CLI 1.6.1+ | [Dark](https://github.com/Aleph1-9012/Blue-Sea-Dragon/releases/download/v1.0.14/blue-sea-dragon-dark.json) · [Light](https://github.com/Aleph1-9012/Blue-Sea-Dragon/releases/download/v1.0.14/blue-sea-dragon-light.json) | [Import a color scheme](antigravity/README.md#antigravity-cli) with `/theme import` |
| T3 Code · desktop 0.1.16–0.1.17 | **[Desktop setup · 2.44 MB](https://github.com/Aleph1-9012/Blue-Sea-Dragon/releases/download/v1.0.14/Blue-Sea-Dragon-Setup.zip)** | Extract, run setup, then **View → Use Custom Frontend** · [Quick start](t3/live/README.md) |
| T3 Code · web and desktop | [Blue Sea Dragon JSON](https://github.com/Aleph1-9012/Blue-Sea-Dragon/releases/download/v1.0.14/blue-sea-dragon.json) | **Settings → Appearance → Add theme** · [Guide and previews](t3/README.md) |
| Zeron 0.3.39 | [Signed template](https://github.com/Aleph1-9012/Blue-Sea-Dragon/releases/download/v1.0.14/blue-sea-dragon.zeron-template) | **Templates → Install** · [Guide](#install-in-zeron) |

[Browse the artwork](artwork/README.md) · [Koi pond](artwork/pond/README.md) · [Provider icons](artwork/providers/README.md) · [Sidebar](artwork/sidebar/README.md) · [Crab and jellyfish](artwork/panel/README.md)

## Install in Antigravity

1. [Download the plugin ZIP](https://github.com/Aleph1-9012/Blue-Sea-Dragon/releases/download/v1.0.14/Blue-Sea-Dragon-Antigravity.zip) and extract it.
2. Copy the `blue-sea-dragon` folder into `~/.gemini/config/plugins/` on macOS or Linux, or `%USERPROFILE%\.gemini\config\plugins\` on Windows.
3. In Antigravity, enable **Blue Sea Dragon** under **Plugins**. Open **Settings → Appearance** and select it for both **Dark Theme Preset** and **Light Theme Preset**.

Open **New Conversation** to see the pond. The koi replay swims sampled from Zeron, with each fish turning and gliding on its own loop. The artwork pauses when you turn on reduced motion. The plugin runs on stock Antigravity and keeps its native controls.

![Preview of the dark Antigravity Chat wallpaper with a sample conversation](media/antigravity/dark-chat.webp)

[Light preview and installation guide](antigravity/README.md) · [CLI colors](antigravity/README.md#antigravity-cli)

## T3 Code

https://github.com/user-attachments/assets/03359e5f-8c67-4bbd-aef2-173fef72dbf7

[Download the full-quality T3 Code showcase](https://github.com/Aleph1-9012/Blue-Sea-Dragon/raw/refs/tags/v1.0.14/media/demo.mp4) · 23 seconds · 1080p at 60 FPS

For Zeron’s real-time koi and jellyfish, the [desktop setup](t3/live/README.md) uses the web client already installed with T3 Code and builds a separate frontend in your home folder.

[Download the JSON](https://github.com/Aleph1-9012/Blue-Sea-Dragon/releases/download/v1.0.14/blue-sea-dragon.json) and import it with **Settings → Appearance → Add theme → Choose files → Add theme**. [Adjust the artwork and motion](t3/README.md#make-it-yours) in the theme editor.

![Blue Sea Dragon in T3 Code with the tools panel open](media/t3/launch.webp)

## Install in Zeron

1. In Zeron, open **Settings → Templates → Install**.
2. Paste `https://github.com/Aleph1-9012/Blue-Sea-Dragon` or choose the [signed template file](https://github.com/Aleph1-9012/Blue-Sea-Dragon/releases/download/v1.0.14/blue-sea-dragon.zeron-template).
3. Review the author, confirm **Install**, and click **Use** on Blue Sea Dragon.
4. If the preview looks right, click **Keep** and confirm in Zeron.

If Zeron opened its default interface after an update, select **Use** on Blue Sea Dragon again in **Settings → Templates**. On Linux and Windows you can also press **Ctrl+K** and choose **Use template: Blue Sea Dragon**.

To try the voice wave, enable dictation and hold the microphone in the composer. The ink follows your voice and settles when you pause. Release the microphone to transcribe into your draft.

To go back to Zeron's own look, click **Use** on Zeron in **Templates**.

### Ultrafast in Zeron

Open the model picker in the composer and select **Codex → GPT-6.2 Sol**. Choose **Standard**, **Fast** or **Ultrafast** above **Reasoning**. You can change speed mid-chat without changing your reasoning effort.

Fast and Ultrafast both show the painted waves beside the model name. At full width, the composer also shows **Ultrafast** next to your reasoning level.

<picture>
  <source media="(prefers-color-scheme: light)" srcset="media/sol-ultrafast-light.png">
  <img src="media/sol-ultrafast.png" width="400" alt="GPT-6.2 Sol in the Zeron composer with Ultrafast selected and reasoning set to High">
</picture>

Blue Sea Dragon sends your selection through Zeron’s built-in Codex integration. Availability depends on your plan and workspace settings. Faster modes can use more of your allowance. See [OpenAI’s Codex speed guide](https://developers.openai.com/codex/speed/).

### New chat
![Blue Sea Dragon in dark mode](media/dark.webp)

![A new chat in Blue Sea Dragon](media/new-chat.webp)

### Light mode

![Blue Sea Dragon in light mode](media/light.webp)

## What's in this repo

Zeron installs the signed [blue-sea-dragon.zeron-template](blue-sea-dragon.zeron-template). The [manifest](zeron-template.json) identifies the theme and the Zeron version it targets.

| Folder | What it does |
| --- | --- |
| [antigravity](antigravity/) | Contains the desktop theme plugin, animated wallpapers, CLI palettes and offline preview. |
| [t3](t3/) | Contains the importable T3 Code theme, its source and offline tests. |
| [screens](screens/) | Places the pond behind chats, connects the tools panel and paints the session tabs. |
| [ds](ds/) | Overrides Zeron's controls, layout, colors and materials. |
| [ds/blue_dragon](ds/blue_dragon/) | Draws the artwork and runs the animation. The [artwork guide](artwork/README.md) maps each feature to its Luau source. |
| [assets](assets/blue-dragon/) | Holds the packed textures, motion data and still images used by the template. |
| [artwork](artwork/README.md) | Organizes the individual paintings as transparent PNGs you can browse and reuse. |
| [media](media/) | Contains the screenshots and the original [T3 Code showcase](media/demo.mp4). |

The files under `ds/`, `screens/` and `assets/` match the signed package. The gallery and demo are separate from the template download.

## Check Zeron compatibility

With Python 3 and the ZGX CLI installed, run `python3 tests/check_zeron.py` from the repo root. It tests startup, Voice settings, the composer mic and GPT-6.2 Sol speed selection in a temporary copy of Zeron’s UI. Use `--ui /path/to/ui` for a different Zeron build or `--zgx /path/to/zgx` for a local CLI build.

## License

MIT, see [LICENSE](LICENSE). Parts are adapted from Zeron's interface (MIT, Copyright (c) 2026 Wing).
