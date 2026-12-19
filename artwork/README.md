# Blue Sea Dragon artwork

Open a collection, then click a painting to get the transparent image at its original size. Each collection also links to the packed images and Luau code that Zeron uses.

| [Koi pond](pond/README.md) | [Provider icons](providers/README.md) |
| :---: | :---: |
| [<img src="pond/koi/cobalt-dark.png" alt="Cobalt koi" width="190"> <img src="pond/plants/pad-lily-dark.png" alt="Flowering lily pad" width="70">](pond/README.md) | [<img src="providers/icons/openai.png" alt="OpenAI" width="56"> <img src="providers/icons/claude.png" alt="Claude" width="56"> <img src="providers/icons/antigravity.png" alt="Antigravity" width="56"> <img src="providers/icons/factory.png" alt="Factory Droid" width="56">](providers/README.md) |
| Four koi, lily pads, petals and ripples | Activity, composer, tab and Working variants |
| **[Sidebar](sidebar/README.md)** | **[Right panel](panel/README.md)** |
| [<img src="sidebar/activity/dark/fan1-open.png" alt="Open Cerata fan" width="125"> <img src="sidebar/activity/dark/fan3.png" alt="Smaller Cerata fan" width="125">](sidebar/README.md) | [<img src="panel/crab/resting.png" alt="Crab" width="150"> <img src="../assets/blue-dragon/moon-jelly/graphite.webp" alt="Moon jelly" width="98">](panel/README.md) |
| Activity fans, waterline, rims and action marks | Crab, change counts, colony, dock icons and moon jelly |

See the artwork in Zeron’s [dark mode](../media/dark.webp), [light mode](../media/light.webp) and [New Chat](../media/new-chat.webp), or [watch the T3 Code showcase](../README.md#blue-sea-dragon).

## Artwork drawn in code

These controls respond to input, progress or motion. Open the drawing function to change their shape or color.

| On screen | Drawing code | Where it appears |
| --- | --- | --- |
| Send and Stop | [Dragon controls](../ds/blue_dragon/dragon.luau) and [ink blots](../ds/blue_dragon/ink.luau) | [Composer](../ds/composer.luau) and [layout](../ds/composer_layout.luau) |
| Dictation wave and listening shell | [Wave](../ds/blue_dragon/voice.luau), [shell](../ds/blue_dragon/ink.luau) and [dark and light brushes](../assets/blue-dragon/voice/) | [Composer](../ds/composer.luau) |
| Microphone, access sting, plan feelers and project sail | [Sea marks](../ds/blue_dragon/sea.luau#L198) | [Dictation](../screens/chat/dictation.luau) and [composer](../ds/composer.luau) |
| Favorite model, fast mode and reasoning track | [Porpita](../ds/blue_dragon/sea.luau#L393), [wind](../ds/blue_dragon/sea.luau#L356) and [track](../ds/blue_dragon/sea.luau#L452) | [Model picker](../ds/model_picker.luau) and [effort slider](../ds/effort_slider.luau) |
| Weekly and session limits, context bubble | [Egg string](../ds/blue_dragon/sea.luau#L592) and [usage gauges](../ds/blue_dragon/usage.luau) | [Composer](../ds/composer.luau) and [context usage](../ds/context_usage.luau) |
| Working indicator | [Dashed ring shader](../ds/blue_dragon/status_ring.luau) | [Status](../ds/status.luau) |
| Tool activity, panel tabs and the selected tab stroke | [Panel marks and tool rail](../ds/blue_dragon/panel_marks.luau) | [Activity](../ds/activity.luau) and [panel tabs](../screens/panel/init.luau) |
| Chat selection wash and branches | [Selection shader](../ds/blue_dragon/harness_art.luau#L326) and [branches](../ds/blue_dragon/harness_art.luau#L391) | [Sidebar](../ds/sidebar.luau) and [session tabs](../screens/shell/session_tabs.luau) |

## How the template loads the art

[Screen overrides](../screens/) place the paintings alongside Zeron's controls. [Art.paint](../ds/blue_dragon/art.luau) gives a painting its own component state and lets clicks reach the controls below it. `Art.paper()` selects the light palette, including high-contrast light. The [dark](../ds/themes/zeron-dark.json) and [light](../ds/themes/zeron-light.json) themes share [tokens](../ds/tokens.luau) and [surface settings](../ds/material.luau).

An atlas packs several paintings into one image. [Pond maps](../ds/blue_dragon/swimmer_grids/) and [interface maps](../ds/blue_dragon/harness_paint/) describe where the pieces sit. [The bitmap loader](../ds/blue_dragon/paint_bitmap.luau) caches each sheet, and [the shader helper](../ds/blue_dragon/atlas_shader.luau) reads its color and transparency together. Fin, wash and pose maps hold data for the shaders.

The [shared clock](../ds/blue_dragon/layer_clock.luau) keeps the jellyfish, colony and Working trails in sync across chat switches. The [pond](../ds/blue_dragon/swimmers.luau#L228) keeps its own school state so the next chat can resume the fish at their last positions.

## Refresh the gallery

Run `python3 artwork/export.py` from the repository root with ImageMagick 7 (`magick`) on your path. The [exporter](export.py) reads the local sheets and embedded dock icons, then writes the PNGs under `artwork/`. Edits to those PNGs are overwritten on the next run.

For a theme change, edit the relevant painter or its packed source, then export a signed template through Zeron. If a sheet changes layout, check the koi grid, jellyfish bounds and dock order in the exporter as well as the corresponding Luau code.
