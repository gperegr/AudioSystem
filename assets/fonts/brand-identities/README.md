# Wordmark source fonts

The supplied reference images name ITC Benguiat, Microgramma, Avant Garde, New
Zelek, Verona, Star Avenue, Mirage, Garamond Condensed and Newstar. Those names
identify the visual references, not bundled fonts: the commercial typefaces are
not distributed or loaded. The ten fictional identities use outlined lettering
built from the closest SIL OFL fonts below, with each reference's composition
(rules, tracks, parallel lines, stripes, steps, shadows, frame, echoes) drawn
in `src/modules/equipment-brands.js`.

| Reference | Outlined source (instance) | Manufacturer |
| --- | --- | --- |
| ITC Benguiat | Fraunces 700, WONK 1, opsz 144, 86 % width | Aurenne |
| Microgramma | Michroma, stroke-thickened | Veltron, Linholt |
| Avant Garde | Urbanist 700 | Nexora |
| New Zelek | Black Ops One | Korden |
| Verona | Fraunces 900, SOFT 100, opsz 72 | Bravora |
| Star Avenue | Comfortaa 700, stroke-thickened | Soryn |
| Mirage | Fraunces 700, SOFT 100, opsz 24 | Terevon |
| Garamond Condensed | EB Garamond 700, 78 % width | Axiomer |
| Newstar | Lilita One | Dovara |

Sources: https://github.com/google/fonts/tree/main/ofl (directories fraunces,
michroma, urbanist, blackopsone, comfortaa, ebgaramond, lilitaone). Each
original license is included beside the TTF. The fonts are only build inputs:
they are left out of `dist/`, and the application renders local SVG paths with
no font request for these identities.

Regenerate the outlined lettering with `python3 tools/build-brand-lettering.py`
(requires fonttools and uharfbuzz), then `node tools/build-brand-assets.cjs`.
