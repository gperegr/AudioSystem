# ADR 0002: User-designed equipment re-arranges a real base unit

- **Status:** Accepted
- **Date:** 2026-12-15
- **Scope:** Equipment designer, device creation, project files

## Context

Users can create their own equipment by choosing its type, size, finish, controls, screens and connections from a bounded set of options. Every unit in Audio Lab has an audio graph, signal rules for its ports, inspector panels, meters and saved settings. Reimplementing those for each combination of options would duplicate the most delicate code in the application and could drift from the production units.

## Decision

A design names one of seven **base units** (CD player, display preamplifier, integrated amplifier, stereo power amplifier, headphone amplifier, compact active speaker, wooden passive speaker). `createDevice` builds that base unit as usual, and `applyEquipmentDesign` then:

- moves the chosen real controls, sockets and power switch into a generated front (`.designed-face`), so they keep their bindings;
- sets their knob and key models through the existing `Hardware` overrides;
- hides everything else of the base front (`.designed-original`);
- sizes the chassis from the design's millimetres at the catalog scale (430 mm = 760 px).

Generic VU and LED screens read the base unit's existing level meters. The design object is stored on the device, saved in each project device record (`design`), and added to the personal library when a project that carries it is opened. The library lives in `localStorage` under `audio-lab-equipment-designs-v1`.

`src/modules/equipment-designer.js` is the only place that defines the options. `normalize` forces every stored or imported value back into range, and required parts (for example, a preamplifier's volume, first line input and pre output) are always fitted. Every part is a block with a known footprint (power switch, nameplate, screen, each control group and each connector group). `layout` flows blocks into compact centred rows on the 8 px grid until the user moves something; from then on `freeze` stores the cell of every block, so moving one part never rearranges the others. `moveBlock` (also used for keyboard moves and alignment) clamps the requested cell into `cellLimits`, the usable area for that block, and pushes any part it lands on to the nearest free cell; it returns the parts it displaced, or an error (`blocked`, `tooLarge`) when there is no room. `resizeBlock` grows a part around its centre with the same pushing, and `freeCells` lists the cells where a part fits without pushing anything. When no spot is left the design does not fit and the front size is unavailable. A control with several elements (input keys, L/R gain) is one block per element, keyed `c:<control>.<element>`. User positions are stored as grid cells in `design.layout`, free sizes of knobs, keys, the power switch and the screen as percentages (70–150 %) in `design.sizes`, and a part's own knob or button style in `design.styles`, all keyed by block. Older designs that sized a whole control by its name are read as that size for each of its elements. Cells are stored in 1/8 steps so that a part snapped to an alignment guide (`snapGuides`: the usable area's edges and centre and other parts' edges and centres, within a few pixels) keeps its exact pixel; between guides parts follow the grid. Renamed legends of keys, knobs and sockets are kept in `design.captions` (up to 12 characters) and change the part's footprint like a style does (`relabelBlock`). Decoration (`design.decor`: recessed panels, grooves, printed lines and free text, at most 12 items) is drawn behind the parts, takes no part in the collision layout and is clamped to the front in pixels. `design.logo` chooses the brand's typeface and finish (printed, engraved, embossed or a metal plate), which widens the nameplate block. Colours come from curated palettes in `design.colors` (paint, printing ink and knob ring; empty keeps the finish's own). `design.lighting` holds the meter backlight, the knobs with an LED ring (at most six) and per-part LED colours; `design.hardware` holds the feet, rack handles and visible screws. Wood sides (a material's `sides`) and rack handles narrow the usable area. Amplifier bases have a `character` specification (`CHARACTERS`: valve, transistor, class D); `character(design)` gives the voicing the simulation's saturation model uses in place of the base unit's, and whether the output warms up like the valve power amplifier. `suggestedLook` returns a finish for the character and, on a front still arranged automatically, the lowest height that keeps the rows tidy. A valve design may fit a `tubes` window block.

Specifications (`design.specs`) are chosen from bounded lists per base (`SPEC_FIELDS`). The simulation reads them through `ampSpec`, `phonesSpec`, `passiveSpec`, `activeSpec` and `voicing`; the audio model's lookups (`ampSpecOf`, `headphoneOutputSpec`, the listening profile) prefer them over the base type's fixed values, so power limits, load protection, headphone output and speaker voicing follow the design. The device renders each block at exactly the position and size the module computed, so the editor's drop preview and the studio agree.

## Consequences

- Designed units behave, sound and validate exactly like their base type; signal rules, cable compatibility and damage protection need no new code.
- Hidden base parts still exist in the DOM and audio graph. Their sockets cannot be reached for cabling, and the inspector's connection list skips them. Settings such as the source selector still offer every source of the base.
- Projects remain at format version 2: the `design` field is optional, and an older release opens such a project with the plain base unit.
- Adding a base type means adding its selectors and port groups to `BASES` and checking its rendered front.
- Parts with their own drawing (the equaliser's fader bank, the turntable's LINE/PHONO switch and pitch slider) are declared with `box: [width, height]`: they move whole and scale with the part size. A base with a mechanism (tape reels and head, the turntable's platter, arm and lid) declares a `deck`; `layout` reserves the deck at the top and the parts use the panel under it. A base may limit its sizes (`widths`, `heights`) and fix its drivers (`drivers`).
