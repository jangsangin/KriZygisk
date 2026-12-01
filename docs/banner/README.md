# banner.png (module card cover)

`banner.svg` is the source; `sh docs/banner/render.sh` rebuilds `/banner.png` (Chromium render,
192-colour palette, Floyd-Steinberg dithering, no metadata). The module card fetches it through the
`banner=` URL in module.prop (raw GitHub, `master`), so it is not part of the module ZIP and a
change shows up on cards only after it reaches `master`.

| | before | after |
|---|---|---|
| size | 1672x941 | 1200x800 |
| bytes | 318452 | 177732 |

Safe zones: KernelSU Next draws the banner behind the whole card (`ContentScale.Crop`, alpha 0.18,
fade to the bottom); the text column takes the left 80 %, the switch sits top right, buttons at the
bottom. `node docs/banner/preview.js banner.png <dir>` maps the name and icon boxes through the crop
of 24 card shapes (EN/RU, widths 340/360/412 dp, font x1/x1.3, developer lines off/on; aspect 1.20
to 2.66) and fails on any crop or overlap with card text, switch or buttons. The current placement
(name 509,210 238x65; icon with halo 792,180 144x144) is clear in all 24.

`preview/PREVIEW_card_ru_360.png` is a **preview** (HTML mock of the card in Chromium: banner at
full opacity, at full opacity with developer lines and font x1.3, and at the real 0.18), not a
device screenshot. Fonts and spacing on a phone differ.
