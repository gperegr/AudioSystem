# Changelog

All notable changes to Audio Lab are listed here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and versions follow [Semantic Versioning](https://semver.org/): a **major** version changes the saved project format in a way older releases cannot open, a **minor** version adds equipment or features, and a **patch** fixes behaviour without adding features. See [docs/RELEASING.md](docs/RELEASING.md) for the release steps.

## [Unreleased]

### Added
- Equipment designer: build your own unit from seven types (CD source, preamplifier, integrated, power and headphone amplifiers, active and passive speakers). In four steps with a live preview, choose its size from real front widths and heights, the finish, which controls and screens it has and how they look (knobs, keys, power switch, needle VU, LED bars or display in five colours; drivers and grille for speakers), and which inputs and outputs it fits. Options that would not fit the front are unavailable. Designs keep the signal rules of their type, are kept in **My equipment** in the catalog for every project, and travel inside exported project files.
- Equipment designer: a full-screen workbench in three phases (**Base**, **Montar a frente**, **Acabamento**). The parts list on the left adds, removes or drags parts onto the front; the canvas has zoom, undo and redo (Ctrl+Z, Ctrl+Shift+Z), **Auto-organizar** and a Planta/Acabamento view switch; the inspector on the right sizes (70–150 %), aligns or removes the selected part. Finishes, knob, key and switch styles and screen colours are chosen from visual samples. The front is drawn as a blueprint with its measurements until the finish phase.
- Equipment designer: while a part is dragged, the usable area is outlined and a ghost shows the drop before it happens: green **Solte aqui** for a free spot, amber **Empurra N peças** with dashed outlines where the pushed parts will go, red **Sem espaço aqui** when there is no room. The part never leaves the usable area. Arrow keys move the selected part with the same pushing (Shift moves further) and Delete removes it.
- Equipment designer: saving a model that is already placed in the project offers to update those units; connections that still exist are kept. Closing with unsaved changes asks first, and **Duplicar** starts a copy of a saved model.
- Equipment designer: a **Especificações** phase sets the values the simulation uses: power per channel and minimum load for amplifiers (with the power at each load), headphone output voltage and impedance, nominal impedance and power handling for passive speakers, the built-in amplifier for active speakers, and a voicing (bass, mids, treble and bass extension) with its response curve.
- Equipment designer: input keys and L/R gain knobs are individual parts, each placed, sized and styled on its own. The power switch and screens can be resized too.
- Equipment designer: more looks: six new knob styles, five new button styles (round, chrome dome, soft rubber, key with LED, lever), four new power switches (metal toggle, ring push button, key with LED, slide switch) and three new meters (single VU with two needles, vertical bars, LED dots). In **Acabamento** a selected part can take its own style instead of the general one.
- Equipment designer: smart alignment guides. While a part is dragged, magenta lines show when it lines up with the centre or edges of the usable area or with another part's edges or centre, and it snaps there to the exact pixel. Hold Alt to drop without guides.
- Equipment designer: editable legends. Rename any key, knob or socket (for example **Linha 1** to **TUNER**, **CD** or **TAPE**); a key that shows its own legend shows the new one.
- Equipment designer: decoration on the front: recessed panels, grooves, printed lines and free text (such as INPUT, STEREO or MADE IN…) in three sizes, behind the parts and placed anywhere by the pixel with the same alignment guides.
- Equipment designer: brand logo in five typefaces (modern, serif, script, technical, extended), printed, engraved, embossed or on a metal plate.
- Equipment designer: colours inside curated palettes: paint over the finish (keeping its texture), printing colour and the knobs' ring.
- Equipment designer: more finishes: silver, black or champagne fronts with oak, cherry or rosewood sides, smoked and white acrylic, blue, red and olive anodized aluminium; cherry, rosewood and ebony cabinets for speakers.
- Equipment designer: lighting: needle meters with or without backlight, LED rings around chosen knobs that follow their position, and an LED colour per part (keys with LEDs, power switch, rings).
- Equipment designer: small hardware: four styles of feet (also used by the stacking supports in the studio), rack handles at the sides of the front and visible screws.
- Equipment designer: four new types. A **graphic equaliser** (7-band fader bank and output level), a **reel-to-reel tape deck** (reels, transport keys, counter and level), a **turntable** (platter, arm and lid, start/stop, LINE/PHONO switch and pitch) and an **active subwoofer** (one woofer, power from 10 to 300 W and a crossover from 80 to 150 Hz). The mechanism stays above the panel and the rest of the front is built freely.
- Equipment designer: amplifier character (valve, transistor or class D) in **Especificações**. It changes the sound in the simulation (saturation and even harmonics, with the same model as the catalogue's amplifiers), valve units warm up for a few seconds when switched on, and **Aplicar visual sugerido** gives the front a matching look. Valve amplifiers can fit a window of four glowing valves.
- Equipment designer: a generated **Ficha técnica**: a catalogue card with a picture of the unit, its specifications, controls, connections and finish, ready to print. Open it from the designer's top bar or from the inspector of a placed unit.
- MIT License.
- Showcase setup: a valve amplifier, CD player and floor speakers in a tall rack, lit for the evening and already playing. Open it with **Ver vitrine** on the home menu or from the setup examples.
- Visual quality setting (Settings → Atmosphere): **High** keeps today's look; **Low** removes material textures, the dynamic light and shadow layers, display glow, record reflections and the room's depth blur, for slower computers.
- Cables are tinted by signal: line (blue), phono (green), headphone (violet), speaker (brown), mismatched (red).
- A connector shows a short ring when a plug seats, and shakes in red when a connection is refused.
- Valve amplifiers warm up over about five seconds: the filaments glow first, then the tubes' orange light builds.
- Lit displays glow softly onto the panel and spill onto the surface below, most visibly at night; LEDs bloom more in a dark room.
- A Spotify record on the platter shows its album art on the label, and a light glint sweeps records while they turn.
- Equipment rests on a soft contact shadow and settles with a little weight when placed from the catalog.
- The home menu shows the room behind it, drifting slowly, or the saved setup live when there is one.

### Changed
- Equipment designer: the automatic arrangement tightens the gaps between parts on a crowded front before leaving the tidy rows.
- Equipment designer: parts are laid out as measured blocks instead of rows, so no combination of size, controls and connections can make them overlap. Once a part is moved, every part keeps its place; dropping onto other parts pushes them aside instead of refusing the move.
- Changing the time of day cross-fades the light over about two seconds instead of switching at once.
- Zoom, fit, undo and the other canvas tools float in a pill over the canvas, leaving the top bar to the brand and project actions.
- Analogue meter needles fall back more slowly (fast attack, slow release).
### Fixed
- Equipment designer: input selector keys now match the fitted inputs instead of always showing four, and the rotary input selector steps only through the fitted inputs.
- Model and brand names typed in the designer are no longer translated when the interface is in English.
- Ctrl+Z inside the designer no longer also undoes a move on the studio canvas.
- Equipment designer: parts can be moved and resized in the **Acabamento** phase too; the handles and drop preview now sit above the finished unit.
- Equipment designer: the power switch styles other than the rocker now show; the hardware rocker had been drawn over them.
- Equipment designer: keys that show their own legend no longer repeat it in a caption.

## [1.1.0] - 2026-12-14

### Added
- Offline use: a service worker keeps the studio available after the first visit.
- Projects export as `.audiolab` files; older `.json` exports still open.
- Project format version 2 with automatic upgrades from version 1. Turntables saved before the 760 px standard width are moved clear of neighbouring equipment.
- Short, dismissible notices for unexpected errors instead of silent failures.
- Physical scale catalogue (`src/modules/physical-scale.js`): every model's front in millimetres at 430 mm = 760 px.
- English translations for port, meter, generator, receiver and control labels that were still in Portuguese.
- Development tooling: pinned `package.json`, `npm test`, ESLint, a production build with content-hashed files, GitHub Actions CI, and accessibility, robustness and physical-scale test suites.

### Changed
- All turntables use the standard 760 px chassis and records are drawn at real size (12-inch LP 534 px, 7-inch single 309 px).
- Smoother canvas: the visual loop rests when nothing changes, and pan, zoom and drag avoid forced style and layout work. Tailwind is precompiled.
- Catalog cards can also be dragged onto the canvas and released, in addition to click-to-place.
- Catalog previews of the Aurenne units and bench meters match the placed equipment.

### Fixed
- The properties panel follows its unit after animated or programmatic view changes.
- The catalog dock stays reachable above the guided tutorial bar.
- Active speakers and subwoofers publish their electrical ratings.
- Accessibility: switch-type power controls report their state with `aria-checked`; connectors, equipment and lamps have roles for their names; language buttons, the home button and several equipment keys start their accessible name with the printed label; the page has `banner` and `main` landmarks and a top-level heading.

### Removed
- 428 CSS declarations that were always overridden by the same selector later in the same file.

## [1.0.0] - 2026-12-07

The first versioned release: the studio canvas, catalog, signal and electrical model, Spotify album collection, guided access and example setups as they stood before the 1.1.0 work.

[Unreleased]: https://github.com/gperegr/AudioSystem/compare/v1.1.0...HEAD
[1.1.0]: https://github.com/gperegr/AudioSystem/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/gperegr/AudioSystem/releases/tag/v1.0.0
