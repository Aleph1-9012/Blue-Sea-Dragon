[All artwork](../README.md)

# Sidebar

## Activity fans

The [Cerata timeline](../../ds/blue_dragon/activity_cerata.luau#L98) uses wider fans for recent chats. A selected row switches to an open fan, then the shader stretches its tips toward the chat. The [tail](activity/tail.png) finishes the strand below the last row.

| Fan | Dark | Dark, selected | Light | Light, selected |
| --- | :---: | :---: | :---: | :---: |
| 1 | [<img src="activity/dark/fan1.png" alt="dark fan 1" width="100">](activity/dark/fan1.png) | [<img src="activity/dark/fan1-open.png" alt="dark fan 1 selected" width="100">](activity/dark/fan1-open.png) | [<img src="activity/light/fan1.png" alt="light fan 1" width="100">](activity/light/fan1.png) | [<img src="activity/light/fan1-open.png" alt="light fan 1 selected" width="100">](activity/light/fan1-open.png) |
| 2 | [<img src="activity/dark/fan2.png" alt="dark fan 2" width="100">](activity/dark/fan2.png) | [<img src="activity/dark/fan2-open.png" alt="dark fan 2 selected" width="100">](activity/dark/fan2-open.png) | [<img src="activity/light/fan2.png" alt="light fan 2" width="100">](activity/light/fan2.png) | [<img src="activity/light/fan2-open.png" alt="light fan 2 selected" width="100">](activity/light/fan2-open.png) |
| 3 | [<img src="activity/dark/fan3.png" alt="dark fan 3" width="100">](activity/dark/fan3.png) | [<img src="activity/dark/fan3-open.png" alt="dark fan 3 selected" width="100">](activity/dark/fan3-open.png) | [<img src="activity/light/fan3.png" alt="light fan 3" width="100">](activity/light/fan3.png) | [<img src="activity/light/fan3-open.png" alt="light fan 3 selected" width="100">](activity/light/fan3-open.png) |
| 4 | [<img src="activity/dark/fan4.png" alt="dark fan 4" width="100">](activity/dark/fan4.png) | [<img src="activity/dark/fan4-open.png" alt="dark fan 4 selected" width="100">](activity/dark/fan4-open.png) | [<img src="activity/light/fan4.png" alt="light fan 4" width="100">](activity/light/fan4.png) | [<img src="activity/light/fan4-open.png" alt="light fan 4 selected" width="100">](activity/light/fan4-open.png) |

For the icon at the other end of a chat row, see [provider icons](../providers/README.md).

## Actions and status

| New chat | Search | Branch | Working | Needs attention | Waterline |
| :---: | :---: | :---: | :---: | :---: | :---: |
| [<img src="marks/plus.png" alt="New chat" width="24">](marks/plus.png) | [<img src="marks/lens.png" alt="Search" width="25">](marks/lens.png) | [<img src="marks/branch.png" alt="Branch" width="23">](marks/branch.png) | [<img src="marks/bead.png" alt="Working bead" width="13">](marks/bead.png) | [<img src="marks/drop.png" alt="Attention drop" width="23">](marks/drop.png) | [<img src="marks/water.png" alt="Waterline" width="12">](marks/water.png) |

The [waterline](../../ds/blue_dragon/harness_art.luau#L793) repeats down the sidebar and mirrors on the right panel. The [row painter](../../ds/blue_dragon/harness_art.luau#L641) adds the selection wash and draws the branches around it.

## Rims and trails

[<img src="rims/354.png" alt="Top rim for a 354-point sidebar" width="413">](rims/354.png)

[HarnessArt](../../ds/blue_dragon/harness_art.luau#L518) picks the nearest rim by width in points. It stretches the straight section to fit and keeps the corner intact. Choose a trail by the number of actions in the sidebar.

| [Rims](rims/) | Width in points |
| --- | --- |
| Narrow | [226](rims/226.png) · [234](rims/234.png) · [242](rims/242.png) · [250](rims/250.png) · [258](rims/258.png) · [266](rims/266.png) · [274](rims/274.png) |
| Medium | [282](rims/282.png) · [290](rims/290.png) · [298](rims/298.png) · [306](rims/306.png) · [314](rims/314.png) · [322](rims/322.png) · [330](rims/330.png) |
| Wide | [338](rims/338.png) · [346](rims/346.png) · [354](rims/354.png) · [362](rims/362.png) · [370](rims/370.png) · [378](rims/378.png) · [386](rims/386.png) |

| [Trails](trails/) | [2 actions](trails/2.png) | [3 actions](trails/3.png) | [4 actions](trails/4.png) | [5 actions](trails/5.png) | [6 actions](trails/6.png) |
| --- | :---: | :---: | :---: | :---: | :---: |
| Stroke | [<img src="trails/2.png" alt="2 actions" width="20">](trails/2.png) | [<img src="trails/3.png" alt="3 actions" width="20">](trails/3.png) | [<img src="trails/4.png" alt="4 actions" width="20">](trails/4.png) | [<img src="trails/5.png" alt="5 actions" width="20">](trails/5.png) | [<img src="trails/6.png" alt="6 actions" width="20">](trails/6.png) |

## Packed sources

| Paint map | Image sheets |
| --- | --- |
| [Fans and tail](../../ds/blue_dragon/harness_paint/activity_cerata.luau) | [Color](../../assets/blue-dragon/atlases/activity_cerata-0-783af889de8d96ed.webp) · [Alpha](../../assets/blue-dragon/atlases/activity_cerata-0-cbe166abe49554ac-alpha.webp) |
| [Actions, status, rims and trails](../../ds/blue_dragon/harness_paint/atlas.luau) | [Color](../../assets/blue-dragon/atlases/atlas-0-515a2a384ca2823c.webp) · [Alpha](../../assets/blue-dragon/atlases/atlas-0-c075b809e1e2f609-alpha.webp) |
