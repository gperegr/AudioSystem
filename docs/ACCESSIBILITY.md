# Accessibility

Audio Lab aims to meet WCAG 2.2 AA for its interface: menus, catalog, settings, dialogs and the properties panel. Equipment on the canvas is a visual simulation, but every unit, control and connector still has a role, an accessible name and keyboard access.

## What is supported

- **Keyboard:** equipment, knobs, sliders and switches are focusable. Knobs and sliders follow the arrow keys, Page Up/Down, Home and End; switches and buttons use Space or Enter. `Delete` removes the selected units, `Ctrl/Cmd+Z` and `Ctrl/Cmd+Shift+Z` undo and redo, and `C` fits the selection (or everything) to the view.
- **Screen readers:** the page has a `banner`, a `main` region and a top-level heading. Units are named groups ("Toca-discos Korden KR-T2…"), knobs are sliders with their value and unit, power levers and rocker switches are switches with an on/off state, and connectors announce their format, signal and whether they are free.
- **Labels:** where a control prints a legend (`EN`, `33⅓ / 45`, `12″ / 7″`), its accessible name starts with that legend, so voice-control users can say what they see.
- **Language:** Portuguese and English, switched live. Translated text keeps its accessible names in the chosen language.
- **Motion:** with *reduce motion* enabled in the system, animated transitions, turntable movements and view animations are shortened or removed.
- **Contrast:** interface text uses the palette tokens from [UI-DESIGN-SYSTEM.md](UI-DESIGN-SYSTEM.md), which keep body text at 4.5:1 or more in every room and time palette.

## How it is checked

`node tests/accessibility.browser.cjs` runs [axe-core](https://github.com/dequelabs/axe-core) on the home menu, the studio, settings, and the canvas and properties panel for every catalog model, in both languages. It fails on any serious or critical issue. `node tests/interface-palettes.browser.cjs` checks contrast of key components across all 13 palettes.

The one documented exception: speaker grilles show the maker's badge as decorative, hidden artwork, while the grille's accessible name describes its action ("Remover grade da caixa").

Automated checks find only part of the problems. Please report anything that is hard to use with a keyboard, screen reader or voice control as an issue.
