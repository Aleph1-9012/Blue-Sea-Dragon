[All artwork](../README.md)

# Koi pond

[New Chat](../../screens/chat/home.luau#L17) and [open chats](../../screens/chat/session.luau#L182) both mount `Swimmers.Pond`. Click a fish to open its 640 × 384 PNG.

| Koi | Dark | Light |
| --- | :---: | :---: |
| Cobalt | [<img src="koi/cobalt-dark.png" alt="Cobalt on dark" width="235">](koi/cobalt-dark.png) | [<img src="koi/cobalt-light.png" alt="Cobalt on light" width="235">](koi/cobalt-light.png) |
| Vermilion | [<img src="koi/vermilion-dark.png" alt="Vermilion on dark" width="235">](koi/vermilion-dark.png) | [<img src="koi/vermilion-light.png" alt="Vermilion on light" width="235">](koi/vermilion-light.png) |
| Dragon Fruit | [<img src="koi/dragon-fruit-dark.png" alt="Dragon Fruit on dark" width="235">](koi/dragon-fruit-dark.png) | [<img src="koi/dragon-fruit-light.png" alt="Dragon Fruit on light" width="235">](koi/dragon-fruit-light.png) |
| Reef | [<img src="koi/reef-dark.png" alt="Reef on dark" width="235">](koi/reef-dark.png) | [<img src="koi/reef-light.png" alt="Reef on light" width="235">](koi/reef-light.png) |

These are the base paintings. The [koi shader](../../ds/blue_dragon/swimmers.luau#L69) adds cobalt, pearl, red and gold to the first two fish at draw time. [Swim motion](../../ds/blue_dragon/swim_motion.luau) sets their paths and stroke timing. The shader bends the bodies and fins to match each stroke.

## Lily pads and petals

| Piece | Dark | Light |
| --- | :---: | :---: |
| Large flowering pad | [<img src="plants/pad-lily-big-dark.png" alt="Large flowering pad on dark" width="88">](plants/pad-lily-big-dark.png) | [<img src="plants/pad-lily-big-light.png" alt="Large flowering pad on light" width="88">](plants/pad-lily-big-light.png) |
| Flowering pad | [<img src="plants/pad-lily-dark.png" alt="Flowering pad on dark" width="74">](plants/pad-lily-dark.png) | [<img src="plants/pad-lily-light.png" alt="Flowering pad on light" width="74">](plants/pad-lily-light.png) |
| Large pad | [<img src="plants/pad-big-dark.png" alt="Large pad on dark" width="88">](plants/pad-big-dark.png) | [<img src="plants/pad-big-light.png" alt="Large pad on light" width="88">](plants/pad-big-light.png) |
| Medium pad | [<img src="plants/pad-mid-dark.png" alt="Medium pad on dark" width="72">](plants/pad-mid-dark.png) | [<img src="plants/pad-mid-light.png" alt="Medium pad on light" width="72">](plants/pad-mid-light.png) |
| Mottled pad | [<img src="plants/pad-mottled-dark.png" alt="Mottled pad on dark" width="60">](plants/pad-mottled-dark.png) | [<img src="plants/pad-mottled-light.png" alt="Mottled pad on light" width="60">](plants/pad-mottled-light.png) |
| Small pad | [<img src="plants/pad-small-dark.png" alt="Small pad on dark" width="54">](plants/pad-small-dark.png) | [<img src="plants/pad-small-light.png" alt="Small pad on light" width="54">](plants/pad-small-light.png) |
| Petal | [<img src="plants/petal-dark.png" alt="Petal on dark" width="42">](plants/petal-dark.png) | [<img src="plants/petal-light.png" alt="Petal on light" width="42">](plants/petal-light.png) |
| Small petal | [<img src="plants/petal-small-dark.png" alt="Small petal on dark" width="35">](plants/petal-small-dark.png) | [<img src="plants/petal-small-light.png" alt="Small petal on light" width="35">](plants/petal-small-light.png) |

The [pond](../../ds/blue_dragon/pond.luau) places the pads in the chat margins, moves the petals and checks for contact with a fish. [Water ripples](../../ds/blue_dragon/koi_water.luau) are drawn at the point of contact or where a koi surfaces.

## Packed sources

| Paint map | Image sheets | Shader data |
| --- | --- | --- |
| [Fish grid](../../ds/blue_dragon/swimmer_grids/painted.luau) | [Color](../../assets/blue-dragon/atlases/painted-0-471dac88a7714a23.webp) · [Alpha](../../assets/blue-dragon/atlases/painted-0-692679983597531b-alpha.webp) | [Fin displacement](../../assets/blue-dragon/atlases/painted-1-ac9f60e027bdc9e3.webp) · [Color wash](../../assets/blue-dragon/atlases/painted-2-4888c94c4a4c99f6.webp) |
| [Pad and petal bounds](../../ds/blue_dragon/swimmer_grids/pond.luau) | [Color](../../assets/blue-dragon/atlases/pond-0-6a421fb734467b93.webp) · [Alpha](../../assets/blue-dragon/atlases/pond-0-2ff6ac6a50460f53-alpha.webp) | [Layout and contact](../../ds/blue_dragon/pond.luau) |
