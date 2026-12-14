# Changelog

All notable changes to Audio Lab are listed here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and versions follow [Semantic Versioning](https://semver.org/): a **major** version changes the saved project format in a way older releases cannot open, a **minor** version adds equipment or features, and a **patch** fixes behaviour without adding features. See [docs/RELEASING.md](docs/RELEASING.md) for the release steps.

## [Unreleased]

### Added
- MIT License.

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
