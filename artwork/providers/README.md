[All artwork](../README.md)

# Provider icons

The [Activity list](../../ds/sidebar.luau#L1440) and [composer](../../ds/model_picker.luau#L915) share each provider's icon. The [active tab](../../screens/shell/session_tabs.luau#L298) uses a smaller painting for three providers. In the [Working section](../../ds/blue_dragon/harness_art.luau#L113), chats from the same provider share one animated trail with a bud for each additional chat.

| Provider | Icon | Tab | Working |
| --- | :---: | :---: | :---: |
| OpenAI / Codex | [<img src="icons/openai.png" alt="OpenAI / Codex" width="64">](icons/openai.png) | [<img src="tabs/openai.png" alt="OpenAI / Codex tab" width="44">](tabs/openai.png) | [<img src="working/openai.png" alt="OpenAI / Codex with trail" width="50">](working/openai.png) |
| Claude | [<img src="icons/claude.png" alt="Claude" width="64">](icons/claude.png) | [<img src="tabs/claude.png" alt="Claude tab" width="44">](tabs/claude.png) | [<img src="working/claude.png" alt="Claude with trail" width="50">](working/claude.png) |
| Antigravity | [<img src="icons/antigravity.png" alt="Antigravity" width="64">](icons/antigravity.png) | [<img src="tabs/antigravity.png" alt="Antigravity tab" width="44">](tabs/antigravity.png) | [<img src="working/antigravity.png" alt="Antigravity with trail" width="50">](working/antigravity.png) |
| Other agents | [<img src="icons/others.png" alt="Other agents" width="64">](icons/others.png) | Uses the icon | [<img src="working/others.png" alt="Other agents with trail" width="50">](working/others.png) |

## Individual agents

These agents use their individual icons in tabs and share the [Other agents trail](working/others.png) while working.

| Agent | Icon | Agent | Icon |
| --- | :---: | --- | :---: |
| Cursor | [<img src="icons/cursor.png" alt="Cursor" width="64">](icons/cursor.png) | Devin | [<img src="icons/devin.png" alt="Devin" width="64">](icons/devin.png) |
| Factory Droid | [<img src="icons/factory.png" alt="Factory Droid" width="64">](icons/factory.png) | Grok | [<img src="icons/grok.png" alt="Grok" width="64">](icons/grok.png) |
| Hermes | [<img src="icons/hermes.png" alt="Hermes" width="64">](icons/hermes.png) | Muse | [<img src="icons/muse.png" alt="Muse" width="64">](icons/muse.png) |
| OpenCode | [<img src="icons/opencode.png" alt="OpenCode" width="64">](icons/opencode.png) | Pi | [<img src="icons/pi.png" alt="Pi" width="64">](icons/pi.png) |

[HarnessArt](../../ds/blue_dragon/harness_art.luau#L782) resolves aliases like `codex`, `factory-droid` and `opencode-v2`. The [paper shader](../../ds/blue_dragon/harness_art.luau#L52) darkens the OpenAI knot for light backgrounds.

## Packed sources

| Paint map | Image sheets |
| --- | --- |
| [Icons and tabs](../../ds/blue_dragon/harness_paint/atlas.luau) | [Color](../../assets/blue-dragon/atlases/atlas-0-515a2a384ca2823c.webp) · [Alpha](../../assets/blue-dragon/atlases/atlas-0-c075b809e1e2f609-alpha.webp) |
| [Working trails](../../ds/blue_dragon/harness_paint/ink.luau) | [Color](../../assets/blue-dragon/atlases/ink-0-62a7eb7e1ae8b7bd.webp) · [Alpha](../../assets/blue-dragon/atlases/ink-0-e0b7a45b89f3c77b-alpha.webp) |
