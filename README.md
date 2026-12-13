# Blue Sea Dragon

An ink-painted look for Zeron. Koi swim under your chats, and sea creatures paint the sidebar, the composer and the side panel. It works in light and dark mode.

https://github.com/user-attachments/assets/3e0aa5b3-4b4b-482d-bc27-1270e54389b4

[Browse the artwork](artwork/README.md) · [Koi pond](artwork/pond/README.md) · [Provider icons](artwork/providers/README.md) · [Sidebar](artwork/sidebar/README.md) · [Crab and jellyfish](artwork/panel/README.md)

## Install

1. In Zeron, open **Templates** and click **Install**.
2. Paste this repo's link and click **Install**.
3. Zeron shows who made it. Click **Install** again.
4. Click **Use** on Blue Sea Dragon. If a bar asks, click **Keep**.

Made for Zeron 0.3.31.

To go back to Zeron's own look, click **Use** on Zeron in **Templates**.

## New chat
![Blue Sea Dragon in dark mode](media/dark.webp)

![A new chat in Blue Sea Dragon](media/new-chat.webp)

## Light mode

![Blue Sea Dragon in light mode](media/light.webp)

## What's in this repo

Zeron installs the signed [blue-sea-dragon.zeron-template](blue-sea-dragon.zeron-template). The [manifest](zeron-template.json) identifies the theme and the Zeron version it targets.

| Folder | What it does |
| --- | --- |
| [screens](screens/) | Places the pond behind chats, connects the tools panel and paints the session tabs. |
| [ds](ds/) | Overrides Zeron's controls, layout, colors and materials. |
| [ds/blue_dragon](ds/blue_dragon/) | Draws the artwork and runs the animation. The [artwork guide](artwork/README.md) maps each feature to its Luau source. |
| [assets](assets/blue-dragon/) | Holds the packed textures, motion data and still images used by the template. |
| [artwork](artwork/README.md) | Organizes the individual paintings as transparent PNGs you can browse and reuse. |
| [media](media/) | Contains the screenshots and [demo video](media/demo.mp4). |

The files under `ds/`, `screens/` and `assets/` match the signed package. The gallery and demo are separate from the template download.

## License

MIT, see [LICENSE](LICENSE). Parts are adapted from Zeron's interface (MIT, Copyright (c) 2026 Wing).
