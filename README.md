<img src=".github/assets/Atlas.png" alt="Atlas" width="360">

---

**Access thousands of free and open-source UI icons from one central package.** Atlas bundles them into sprite sheets, applies alpha bleeding to eliminate rendering artifacts, compresses them, and makes them ready to use from a simple API:

```luau
-- Atlas.apply sets the icon on an ImageLabel or ImageButton.
Atlas.apply(button, Atlas.tabler.home, "filled")

-- Atlas.get returns Image, ImageRectOffset, and ImageRectSize without changing the UI.
local image, offset, size = Atlas.get(Atlas.solar.heart)
```

## Get Atlas

- Install `straifrblx/atlas` through [Wally](https://wally.run/package/straifrblx/atlas), [pesde](https://pesde.dev/packages/straifrblx/atlas), or [Ember](https://emberpm.dev/package/straifrblx/atlas).
- Download `Atlas.rbxm` from [GitHub Releases](https://github.com/StraiFRBLX/atlas/releases) and import it into Roblox Studio.
- To build `Atlas.rbxm` from source, run `embr install --locked` and `embr run model`.

## Available iconsets

| Iconset | Access via | Default style | Other available styles | License |
| --- | --- | --- | --- | --- |
| [Solar Icons](https://solar-icons.dev/) | `Atlas.solar` | `linear` | `bold`, `bold-duotone`, `broken`, `line-duotone`, `outline` | MIT or [CC BY 4.0](#iconset-specific-mentions), depending on the icon |
| [Tabler Icons](https://tabler.io/icons) | `Atlas.tabler` | `outline` | `filled` for select icons | MIT |
| [IconOven Icons](https://iconoven.com/) | `Atlas.iconoven` | `round` | `sharp` | MIT |
| [Lucide Icons](https://lucide.dev/) | `Atlas.lucide` (after first approved release) | `outline` | — | ISC and MIT (Feather-derived icons) |
| [Phosphor Icons](https://github.com/phosphor-icons/core) | `Atlas.phosphor` (after first approved release) | `regular` | `thin`, `light`, `bold`, `fill`, `duotone` | MIT |
| [Fluent UI System Icons](https://github.com/microsoft/fluentui-system-icons) | `Atlas.fluent` (after first approved release) | `regular` | `filled`, `light` where available | MIT |
| [MingCute Icons](https://www.mingcute.com/) | `Atlas.mingcute` (after first approved release) | `regular` | `filled` | [Apache 2.0](https://github.com/mingcute-design/mingcute-icons/blob/main/LICENSE) |
| [Hugeicons Core Free Icons](https://www.npmjs.com/package/@hugeicons/core-free-icons) | `Atlas.hugeicons` (after first approved release) | `stroke-rounded` | — | MIT |

`Atlas.apply` and `Atlas.get` use the default style when you omit the style argument.

## Licenses

Atlas's code is licensed under the [MIT license](LICENSE).

**However, each icon provided through Atlas retains its
original license, which can vary even within the same iconset.** Check the iconset's module in the `Generated` folder under the main `Atlas` script for the terms that apply to your particular chosen icons.

### Iconset-specific mentions

Solar includes icons by [480 Design](https://www.figma.com/community/file/1166831539721848736) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Atlas modifies them by converting them to white masks and packing them into sprite sheets. If you use those icons, credit 480 Design, link the license, and describe any changes.
