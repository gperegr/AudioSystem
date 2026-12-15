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

`src/modules/equipment-designer.js` is the only place that defines the options. `normalize` forces every stored or imported value back into range, and required parts (for example, a preamplifier's volume, first line input and pre output) are always fitted. A layout estimate disables front sizes that cannot hold the chosen parts. The editor also measures the rendered preview before saving.

## Consequences

- Designed units behave, sound and validate exactly like their base type; signal rules, cable compatibility and damage protection need no new code.
- Hidden base parts still exist in the DOM and audio graph. Their sockets cannot be reached for cabling, and the inspector's connection list skips them. Settings such as the source selector still offer every source of the base.
- Projects remain at format version 2: the `design` field is optional, and an older release opens such a project with the plain base unit.
- Adding a base type means adding its selectors and port groups to `BASES` and checking its rendered front.
