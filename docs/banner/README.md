# banner.png (module card cover)

`build_svg.py` writes `banner.svg`; `sh docs/banner/render.sh` rebuilds `/banner.png` from it
(Chromium render, 192-colour palette, Floyd-Steinberg dithering, no metadata). The module card
fetches it through the `banner=` URL in module.prop (raw GitHub, `master`), so it is not part of
the module ZIP and a change shows up on cards only after it reaches `master`.

The name and the icon keep the size and horizontal place of the first cover (1672x941; name
x 538-1218 at the same width, icon 250 px at x 1272). The icon is lowered by `DY` = 140 px. The
name keeps its bottom edge just above the update URL on the owner's card (developer lines on,
RU; measured from a screenshot, cover scale 0.824) and is 1.6x the first cover's size, right-
aligned before the icon: the owner allowed twice the height, and 2x would be twice as long and
run into the icon. The double helix is drawn brighter
and with rungs.

| | first cover | now |
|---|---|---|
| size | 1672x941 | 1672x941 |
| bytes | 318452 | 261462 |

Safe zones: KernelSU Next draws the banner behind the whole card (`ContentScale.Crop`, alpha 0.18,
fade to the bottom); the text column takes the left 80 %, the switch sits top right, buttons at the
bottom. `node docs/banner/preview.js banner.png <dir>` maps the name and icon boxes (read from
`banner.svg`) through the crop of 24 card shapes (EN/RU, widths 340/360/412 dp, font x1/x1.3,
developer lines off/on; aspect 1.20 to 2.66) and lists every overlap with card text, switch or
buttons (`STRICT=1` makes any overlap an error).

At this size the name spans about a third of the card width inside the text column, so it cannot
clear every line in every shape. Counted over the 24 shapes:

| | first place (DY 0) | DY 140 |
|---|---|---|
| icon under the switch | 24 | 8 |
| name over the author line | 20 | 12 |
| name over the card name / version line | 6 / 4 | 0 / 0 |
| icon cut by the crop | 6 | 4 (only developer lines + font x1.3 at 340-360 dp) |

`preview/PREVIEW_card_ru_360.png` is a **preview** (HTML mock of the card in Chromium: the real
0.18 opacity, then full opacity, then full opacity with developer lines and font x1.3), not a
device screenshot. Fonts and spacing on a phone differ.
