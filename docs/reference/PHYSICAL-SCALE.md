# Physical scale

Everything on the canvas is drawn to one scale. The reference is the standard hi-fi chassis: **430 mm wide = 760 px**, so 1 mm ≈ 1.767 px and 1 px ≈ 0.566 mm.

| Item | Real size | Drawn size |
| --- | --- | --- |
| Full-width component (amp, CD, EQ, turntable) | 430 mm | 760 px |
| Half-width component (converters, small interfaces) | 215 mm | 380 px |
| 12-inch LP | 302 mm | 534 px |
| 7-inch single | 175 mm | 309 px |

`src/modules/physical-scale.js` holds the scale (`PhysicalScale.PX_PER_MM`, `px(mm)`, `mm(px)`) and `FACES`, the front of every catalog model in millimetres as drawn (width × height, including feet, handles and protruding parts).

When adding a model, choose its real dimensions first, add them to `FACES`, and size the artwork with `PhysicalScale.px()`. `tests/physical-scale.test.cjs` checks that every inventory model has an entry and that records match the stylesheet; `tests/equipment-contracts.browser.cjs` checks that each model renders within 2 px of its catalogue size.
