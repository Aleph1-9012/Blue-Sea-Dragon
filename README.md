# Blue Sea Dragon

An ink-painted theme for **Zeron** and **T3 Code**. Four koi swim beneath your chats. A crab and an orchid jellyfish share the tools panel. Both editions include light and dark palettes.

| App | Download | Installation |
| --- | --- | --- |
| T3 Code · desktop 0.1.16–0.1.17 | **[Desktop setup · 2.44 MB](https://github.com/Aleph1-9012/Blue-Sea-Dragon/releases/download/v1.0.10/Blue-Sea-Dragon-Setup.zip)** | Extract, run setup, then **View → Use Custom Frontend** · [Quick start](t3/live/README.md) |
| T3 Code · web and desktop | [Blue Sea Dragon JSON](https://github.com/Aleph1-9012/Blue-Sea-Dragon/releases/download/v1.0.10/blue-sea-dragon.json) | **Settings → Appearance → Add theme** · [Guide and previews](t3/README.md) |
| Zeron 0.3.33 | [Signed template](https://github.com/Aleph1-9012/Blue-Sea-Dragon/releases/download/v1.0.10/blue-sea-dragon.zeron-template) | **Templates → Install** · [Guide](#install-in-zeron) |

https://github.com/user-attachments/assets/03359e5f-8c67-4bbd-aef2-173fef72dbf7

[Download the full-quality T3 Code showcase](https://github.com/Aleph1-9012/Blue-Sea-Dragon/raw/refs/tags/v1.0.10/media/demo.mp4) · 23 seconds · 1080p at 60 FPS

[Browse the artwork](artwork/README.md) · [Koi pond](artwork/pond/README.md) · [Provider icons](artwork/providers/README.md) · [Sidebar](artwork/sidebar/README.md) · [Crab and jellyfish](artwork/panel/README.md)

## T3 Code

For Zeron’s real-time koi and jellyfish, the [desktop setup](t3/live/README.md) uses the web client already installed with T3 Code and builds a separate frontend in your home folder.

[Download the JSON](https://github.com/Aleph1-9012/Blue-Sea-Dragon/releases/download/v1.0.10/blue-sea-dragon.json) and import it with **Settings → Appearance → Add theme → Choose files → Add theme**. [Adjust the artwork and motion](t3/README.md#make-it-yours) in the theme editor.

![Blue Sea Dragon in T3 Code with the tools panel open](media/t3/launch.webp)

## Install in Zeron

1. In Zeron, open **Templates** and click **Install**.
2. Paste this repo's link and click **Install**.
3. Zeron shows who made it. Click **Install** again.
4. Click **Use** on Blue Sea Dragon. If a bar asks, click **Keep**.

To try the voice wave in Zeron 0.3.33, enable dictation and hold the microphone in the composer. The ink follows your voice and settles when you pause. Release the microphone to transcribe into your draft.

To go back to Zeron's own look, click **Use** on Zeron in **Templates**.

### New chat
![Blue Sea Dragon in dark mode](media/dark.webp)

![A new chat in Blue Sea Dragon](media/new-chat.webp)

### Light mode

![Blue Sea Dragon in light mode](media/light.webp)

## What's in this repo

Zeron installs the signed [blue-sea-dragon.zeron-template](blue-sea-dragon.zeron-template). The [manifest](zeron-template.json) identifies the theme and the Zeron version it targets.

| Folder | What it does |
| --- | --- |
| [t3](t3/) | Contains the importable T3 Code theme, its source and offline tests. |
| [screens](screens/) | Places the pond behind chats, connects the tools panel and paints the session tabs. |
| [ds](ds/) | Overrides Zeron's controls, layout, colors and materials. |
| [ds/blue_dragon](ds/blue_dragon/) | Draws the artwork and runs the animation. The [artwork guide](artwork/README.md) maps each feature to its Luau source. |
| [assets](assets/blue-dragon/) | Holds the packed textures, motion data and still images used by the template. |
| [artwork](artwork/README.md) | Organizes the individual paintings as transparent PNGs you can browse and reuse. |
| [media](media/) | Contains the screenshots and the original [T3 Code showcase](media/demo.mp4). |

The files under `ds/`, `screens/` and `assets/` match the signed package. The gallery and demo are separate from the template download.

## License

MIT, see [LICENSE](LICENSE). Parts are adapted from Zeron's interface (MIT, Copyright (c) 2026 Wing).
