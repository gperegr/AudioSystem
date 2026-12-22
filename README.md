# Audio Lab

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/brand/audio-lab-logo-inverse.svg">
  <img src="assets/brand/audio-lab-logo.svg" alt="Audio Lab — an A integrated with a sound wave" width="360">
</picture>

Build a virtual audio system, connect its components, and listen in your browser. Explore sources, amplifiers, equalizers, speakers, and headphones in vintage, studio, and modern styles.

The audio equipment library includes 95 models from ten fictional manufacturers, with original logos and naming conventions: **Aurenne, Veltron, Nexora, Korden and Linholt** for electronics; **Bravora, Soryn, Terevon, Axiomer and Dovara** for speakers and headphones. Search by maker, model or function. Headphones and connector adapters display functional names without visible manufacturer markings. [Visual brand book](assets/brands/index.html) · [Complete manufacturer and model reference](docs/EQUIPMENT-BRANDS.md).

![Audio Lab with its permanent catalog and a connected stereo system: CD player, integrated amplifier, and speakers](docs/images/visao-geral.png)

The symbol and light and dark wordmarks are editable SVGs in [`assets/brand`](assets/brand/README.md).

**[Complete wiki and guides](https://github.com/gperegr/AudioSystem/wiki)** · **[Setup examples](https://github.com/gperegr/AudioSystem/wiki/Exemplos-de-montagem)** · **[Troubleshooting](https://github.com/gperegr/AudioSystem/wiki/Problemas-frequentes)**

## Open Audio Lab and listen

1. Download the repository with **Code → Download ZIP**, then extract the complete archive.
2. Open **index.html** in an up-to-date browser such as Chrome or Edge. Keep the extracted folders together.
3. Keep an internet connection available for the externally hosted interface fonts.
4. Click or tap the app to enable audio. Start with your computer's volume turned down.

An optional first-run guide recommends headphones and offers listening examples for loudness, subtle detail, left/right channels, bass, treble, and interface sounds. The loudness, detail, bass, and treble examples repeat briefly after you press **Play**; you can continue without choosing an answer. In **Subtle detail**, each answer plays one preview when repetition is stopped. Loudness and detail answers adjust the app volume. The bass and treble sliders adjust listening output from −6 to +6 dB; the **Interaction sounds** slider plays a preview as you move it. Return to a previous step, skip, repeat the guide in **Settings → Calibrate headphone volume**, or edit the levels in **Settings → Listening levels**. The browser does not measure the actual headphone volume. Start with your device volume low and keep listening at a comfortable level.

If you have the published app URL, open it directly. You do not need Node.js to use Audio Lab.

## Build your first system

Add a **CD Player**, an **Integrated · Blue Meters**, and two **Vintage Passive Speakers**. Drag items from the catalog, or tap an item name to add it on touch screens.

```mermaid
flowchart LR
    CD["CD player"] -->|"RCA L/R · line"| INT["Integrated amp · Line 1 input"]
    INT -->|"SPEAKERS L · amplified"| L["Left passive speaker"]
    INT -->|"SPEAKERS R · amplified"| R["Right passive speaker"]
```

1. Connect the CD player's RCA OUT L/R to the integrated amp's **Line 1 L/R** input.
2. Connect one speaker to **SPEAKERS L** and the other to **SPEAKERS R**.
3. Turn on the equipment, select **Line 1**, and start playback on the CD player.
4. Raise the integrated amp's volume gradually.

Music sources provide a demo when no personal audio is loaded. To play a local file, select a source and choose **My music → LOAD AUDIO**. MP3 and WAV are common options; support depends on the browser. The Integrated Streamer also reads available MP3/FLAC metadata and cover art.

**Nexora NX-T60 · Automatic turntable** is a black belt-drive deck with a smoked cover, independent 33⅓/45 rpm and 7″/12″ selectors, START, STOP and tonearm lift. START lifts, positions and lowers the arm; STOP and the end of a track lift it, return it to the support, then lower it before stopping the motor. START/STOP are momentary keys. Repeated STOP commands leave the return in progress; cueing during automatic travel holds the needle up when it reaches the record. Raising the arm pauses audio while the platter keeps spinning. The properties panel also supports cue position and LINE/PHONO output through a single stereo 3.5 mm jack. There is no physical power key or pitch control. Local audio, the demo and Spotify record placement use the existing source system; saved projects reopen paused.

**Aurenne P-220 and R-220** are separate 760 × 240 canvas units inspired by the Sansui G-22000. Connect the P-220's RCA PRE OUT to the R-220's POWER IN to drive passive speakers. The P-220 has AM/FM tuning with one local station file assignable to either band, two MM phono inputs, independent tape monitoring and fixed-level tape outputs, tone controls and two headphone jacks. The R-220 models **220 W RMS per channel into 8 Ω**. Its A and B banks operate in parallel when both are active, and the simulator protects each channel if the resulting load falls below 8 Ω. Both chassis use the canvas's automatic stacking feet. [Reference service manual](https://audiocircuit.dk/downloads/sansui/Sansui-G22000-rec-sm.pdf)

**Bravora B-70 · Top passive radiator** is a compact two-way passive speaker, rated at **70 W RMS / 6 Ω** in the simulation. It has pale wood, a silver baffle and metal woofer, a top passive radiator, and a removable front grille. Click the grille to remove it, use the small grille icon to replace it, or switch it in Properties. Its bass-forward response is an approximation rather than a measurement of the reference speaker; the same curve drives playback and the sound-signature graph.

**Nexora NX-I20 · Class D integrated amp** uses the standard **760 × 120 px low, full-width chassis**, with a rear Bluetooth antenna, an on/off metal lever, black alloy treble/bass/volume knobs, and front RCA L/R inputs and amplified L/R binding-post outputs. Pair it with the virtual Bluetooth transmitter using the Bluetooth buttons on both units. Bluetooth takes priority over RCA; disconnecting or switching off the sender returns to AUX. The LED is red for AUX, blue for Bluetooth and dark when the amplifier is off. The simulation uses conservative per-channel ratings of **30 W into 8 Ω / 50 W into 4 Ω**. It preserves controls, pairing and power in saved projects, with sources paused. Its controls and input priority follow the [BT20A reference manual](https://fosiaudio.com/pages/user-instruction-bt20a); the reference's advertised maximum power is not used as a continuous rating.

USB audio interfaces can select a computer input, adjust its level, and route the unprocessed signal to connected line and headphone outputs. Some share their output control; others adjust line and headphones separately. Select an interface, choose **Start capture**, and grant browser permission. Capture requires HTTPS or localhost and does not resume automatically when a project is opened.

## Inputs, outputs, and levels

| Signal | Source | Destination |
| --- | --- | --- |
| Line / LINE | CD player, streamer, preamp, or processor | Amplifier, processor, or active-speaker LINE input |
| PHONO | Turntable set to PHONO | PHONO input or PHONO-to-LINE converter |
| PHONES | Amplifier or headphone output | Compatible headphones |
| Amplified / SPEAKERS | Power amp, integrated amp, or receiver | Passive speaker or subwoofer |
| SUB / LFE | Line-level bass output | Active subwoofer |

Keep **L and R** matched. Stereo 3.5 mm/6.35 mm plugs may carry both channels, but some inputs are mono, such as the 6.35 mm input on the **Precision Active Speaker**. Check the labels: plug shape alone does not determine the signal. Passive adapters change connector or channel routing; converters change signal level or processing.

Warnings explain incompatible levels, loads, and simulated damage. Turning off connection guidance in Settings does not allow mismatched plug shapes to connect. See [Signals and connections](https://github.com/gperegr/AudioSystem/wiki/Sinais-e-conexoes).

## Navigation and controls

| Task | How it works |
| --- | --- |
| Adjust a device | Select one item to open its floating properties panel, confined to the canvas. Deselect it to close the panel. |
| Browse the catalog | The left catalog stays visible; on phones it becomes a single column. |
| Find equipment | Search by name, function, connector, or signal. |
| Adjust knobs and faders | Drag them. Supported controls also work with the keyboard and show their value while changing. |
| Select several devices | Use **Shift + click/drag**. **Ctrl/Cmd + A** selects all when the assembly has focus. Multi-selection keeps the properties panel closed. |
| Navigate the assembly | Use zoom and **Fit selection** (**C**): frames selected devices, or all devices when none are selected. |
| Undo/redo movement | Use the toolbar arrows or **Ctrl/Cmd + Z** / **Ctrl/Cmd + Shift + Z**. This history tracks positions. |
| Organize cables | Select a cable to set its label, color, visibility, and slack. Hiding a cable does not break the connection. |
| Right-angle cables | Enable **Settings → Right-angle cables** for short horizontal/vertical routes. Cables pass in front of furniture and detour around intervening equipment; parallel spacing does not force routes toward the floor. |

Adjustment controls use discrete steps; input selectors and tuning have their own scales. **Restore Settings** appears on devices with restorable adjustments. Power amplifiers start at gain **5/10**; projects with saved gains preserve those values. This control position does not mean half of the rated wattage.

### Home menu

The app opens with a menu after restoring the local project. Choose **Continue setup** (or **Enter the studio** for an empty project), **New setup**, **Open project**, **Settings**, or **How it works**. The home menu uses a solid sepia background and mutes rain audio. Settings opens its own page with a Back button. Select a room before entering, or switch between Portuguese and English. Click the Audio Lab brand in the toolbar to return to the menu. New setups require confirmation when a project has content. Calibration and the tutorial invitation follow entry into the studio.

The menu has a quiet original 38-second blues loop. Use **Music** and its volume slider in the footer. Playback starts only after interaction, fades out on entering the studio, and stops while the tab is hidden. Mute and volume are saved locally. The MP3 is downloaded and decoded once per page; it uses one native looping source rather than live synthesis.

The recording and original composition are dedicated under **CC0 1.0**, including commercial use without royalties or required attribution: see `assets/audio/LICENSE.txt`. No third-party recordings, samples, soundfonts or melodies were copied. `tools/render-menu-blues.py` reproduces the 12-bar, 76 BPM composition using offline synthesis (NumPy, SciPy and FFmpeg). The audio file also carries the CC0 license in its metadata.

### Scene, floor, and lighting

In **Settings → Appearance → Background**, choose **Room** to show **Studio**, **Listening Room**, or **Industrial Loft**. These empty rooms use 2304 × 720 ultra-wide panoramas (3.2:1), with a shared floor line. Only the three active ultra-wide WebP backgrounds remain in `assets/rooms`; obsolete room images and time variants have been removed. **Time of day** offers **Dawn**, **Late afternoon**, and **Night**. Time changes equipment lighting and applies a lightweight color grade to the same panorama, keeping the room geometry and window positions fixed. Each scene has its own floor. Other backgrounds (**Light**, **Graphite**, **Midnight Blue**, and **Sepia**) remain available.

First-run defaults are **Room → Industrial Loft**, **Late afternoon**, **Dots** grid, connection guidance on, **Small Room** with intensity **5**, app volume at **100%**, and interaction sounds at **50%**. Background, scene, time, grid, and zoom are remembered in the browser and stored with a project. Older projects using previous scenes open with their corresponding illustrated options.

The three active WebP panoramas total about 318 KB and retain the background depth blur. They contain no fixed furniture or lamps. Window effects use 53 measured glass openings (4 in the studio, 4 in the listening room, and 45 in the loft), excluding frames and mullions. At maximum rain, a shared 103 KB photographic WebP material supplies irregular beads and rivulets. A one-time material pass isolates dark menisci and bright glints while leaving clear glass transparent; each pane uses independent photographic offsets and a reduced droplet scale instead of procedural circles. Wet glass is baked once per room into a cached PNG aligned to the scene, with up to 2× resolution on Retina displays. The decoded material and pending bakes are shared so rapid room/time changes do not duplicate work. Only 4–6 drops per window animate (18 maximum in the loft), without a full-scene blur filter; offscreen glass pauses its animations. Rain stays clipped to the individual glass openings; dust projects from individual panes into the interior instead of appearing across the whole screen. `assets/rooms/scenes.js` defines the shared source-image coordinates for each floor, glass-only rain mask, particle origin, and invisible window light source. Dawn, late afternoon, and night reuse one decoded image per room instead of downloading separate time variants. Window emitters illuminate equipment and furniture; particles continue to float in front of devices. The optional Audio Desk lamp, pendant light, and user-added wall lights also illuminate the scene walls and floor and contribute to dynamic device shadows. Background illumination follows fixture positions and shade direction, clears when fixtures are removed, and uses a buffer capped at 1400 pixels wide with no separate animation loop. Background grading and blur use CSS filters. Added fixtures contribute soft light pools composited over the scene; there are no CSS light beams. Particle effects use a viewport-sized buffer capped at 1600 pixels wide and approximately 24 frames per second. Disabled or hidden effects stop drawing, and reduced motion draws a static frame. Knobs, keys, sliders, and plugs retain contact shadows and distinct heights; shelves and furniture sides cast shadows inside their openings. Furniture and equipment cast soft shadows on the floor. The view stays frontal, and sound, connections, and control operation do not depend on visual effects.

The art direction combines modern mid-century interiors with softened photographic materials: restrained wood grain, concrete, brick, and acoustic fabric. Background contrast stays lower than the equipment and its controls.

When the canvas moves or zooms, the scene image moves at a different rate from the equipment to create parallax. Moving the pointer alone does not change the effect. The wider world preserves equipment scale and permits a 17.5% minimum zoom, raised as needed to cover the viewport. Image coverage also includes the transparent corners behind the bottom dock at every viewport size. Devices can extend slightly onto the pictured floor so they appear to rest on it.

The catalog separates **Furniture** from **Lighting**. The **Pendant light** follows ceiling height with an adjustable cable and gently swings; **Industrial** and **Dish** wall lamps can be moved along the walls. All lights illuminate equipment, and their shades block light outside their openings. The **DEBUG** category is hidden. To expose **Controls · Demo**, set `DEBUG_CATALOG_ENABLED=true` in `src/app/01-state-and-preferences.js` and run `node tools/build-script.cjs`. There is no user-facing toggle and saved preferences cannot enable it. A small square icon on compatible speakers restores a removed grille.

### Spotify album collection

Under **Furniture**, add **Record Collection · Spotify**, available in light or dark wood. Drag, scroll, or use the arrows over the covers to browse saved albums. Select a cover to open the record; select it again or use the play control to start playback. The lower bar jumps to a position and sorts the collection. Only covers near the current position are rendered.

To connect, register the **Redirect URI** shown in **Settings → Spotify** at [Spotify for Developers](https://developer.spotify.com/dashboard). The project provides a prefilled Client ID that you can change in that section. Open Audio Lab over HTTPS or at `http://127.0.0.1` through a local server: PKCE authorization and the Web Playback SDK do not work when opening `index.html` directly from disk. Spotify Premium is required for browser playback. The Spotify player is shared across furniture items; its audio does not pass through the simulated cables or signal system.

Each item saves its position, sort order, and selected album. The Client ID remains in the browser; access tokens stay in the session. The library and tokens are not exported with a project. Reconnect your account after opening the project in another browser.

### Phones and tablets

Every device uses the desktop interface, including the home menu, catalog and floating inspector. Phones and tablets use a minimum 1280 CSS-pixel layout scaled down by the browser to fit the screen. There is no separate mobile navigation, stacked menu, bottom action bar or enlarged touch layout. Touch input, press-and-hold movement and two-finger canvas navigation remain available.

To add Audio Lab to the iPhone or iPad Home Screen, open it in Safari and choose **Share → Add to Home Screen**. The installed shortcut uses the Audio Lab icon. If a previously saved shortcut retains an older icon, remove that shortcut and add it again. The Home Screen shortcut and its browser storage depend on the address used to open the app.

### Noise, sound signature, and comparison

On turntables, the four **Vinyl noise** icons choose none, low, medium, or high. On the tape deck, **Tape noise** uses the same four levels; the three **Tape wow** waves choose low, medium, or high. The active choice is highlighted, and names are available in tooltips and accessible navigation.

![Tape deck panel with English controls for noise and wow](docs/images/tape-controles.png)

On headphones and speakers with a **Sound signature** panel, indicators summarize the same curve shown in the graph: bass at **60–200 Hz**, mids at **300–2,500 Hz**, and treble at **5,000–12,000 Hz**. The center is neutral from **−1 to +1 dB**; strong cut/boost begins at a **4 dB** deviation. A local peak can differ from the average across a band. Global volume reduction for headroom does not move the indicators.

![Example: strong treble boost on Bookshelf · Upper Tweeter, consistent with its response curve](docs/images/assinatura-agudos.png)

On amplifiers, **Sonic behavior** uses a different scale to compare the model's bass, treble, saturation, and even harmonics. To compare outputs, keep levels similar and use **SOLO** and **MUTE** in the listening panel. Sound signature describes a model's tonal profile; a spectrum shows signal content at a particular point in the chain.

## Guides by topic

| Wiki guide | Topics |
| --- | --- |
| [Audio sources](https://github.com/gperegr/AudioSystem/wiki/Fontes-de-audio) | Turntables, tape, CD, streamers, radio, and virtual Bluetooth |
| [Amplification](https://github.com/gperegr/AudioSystem/wiki/Amplificacao) | Preamps, integrated amps, receivers, power amps, and headphone outputs |
| [Speakers, subwoofers, and headphones](https://github.com/gperegr/AudioSystem/wiki/Caixas-subwoofers-e-fones) | Active/passive models, grilles, headphones, and impedance |
| [Sound signature](https://github.com/gperegr/AudioSystem/wiki/Assinatura-sonora) | 0 dB reference, indicators, frequency bands, and visual examples |
| [Processors](https://github.com/gperegr/AudioSystem/wiki/Processadores-de-audio) | Seven-band EQ, mixers, and crossovers |
| [Selectors and adapters](https://github.com/gperegr/AudioSystem/wiki/Seletores-e-adaptadores) | A/B paths, routing matrices, and level conversion |
| [Generators and meters](https://github.com/gperegr/AudioSystem/wiki/Geradores-e-medidores) | Sine, sweep, pink noise, and signal measurement |
| [Settings and projects](https://github.com/gperegr/AudioSystem/wiki/Configuracoes-e-projetos) | Furniture, the audio desk, presentation, sound, saving, and export |

Bluetooth and FM radio are virtual; the app does not pair with physical devices or receive broadcasts through a computer antenna. Compare the same passage and change one component at a time.

## Save and share

When available, autosave uses local browser storage. Check the status in the interface; saved data belongs to the browser and address used to open the app.

```mermaid
flowchart LR
    M["Current assembly"] -->|"Autosave"| N["This browser's storage"]
    M -->|"Export project"| A["File with assembly and available audio"]
    A -->|"Open project"| R["Restored assembly · sources paused"]
```

**Export project** downloads an `.audiolab` file (JSON) containing device positions, cables, settings, and available music files. **Open project** accepts `.audiolab` and older `.json` exports. Projects carry a format version: files from earlier releases are upgraded when opened (turntables saved before the 760 px standard width are moved clear of their neighbours), and a file saved by a newer release is refused without touching the current assembly. **Open project** replaces the current assembly; export anything you want to keep first. Clearing browser data, changing browsers or addresses, or using private browsing may prevent local saves from being recovered. Export important projects.

## If there is no sound

1. Click or tap the app and start the source. Restored projects begin paused.
2. Check media volume, the selected device output, and whether the browser tab is muted.
3. Check power, volume/gain, the selected input, SOLO, and MUTE.
4. Follow the path from source to listening output; check L/R, signal type, and load warnings.
5. For personal music, try another compatible file such as MP3 or WAV.

On iPhone or iPad Safari, tap **Play**. When returning from another tab, an already activated session attempts to resume; tap again if needed. See [Troubleshooting](https://github.com/gperegr/AudioSystem/wiki/Problemas-frequentes).

## Development and references

Release notes are in the [changelog](CHANGELOG.md) and the release process in [docs/RELEASING.md](docs/RELEASING.md). [Accessibility](docs/ACCESSIBILITY.md) describes keyboard, screen reader and voice-control support and how it is tested; the [physical scale](docs/reference/PHYSICAL-SCALE.md) explains how equipment sizes map to millimetres.

The [architecture decision record](docs/adr/0001-application-architecture.md) describes the runtime, state, storage, configuration, and maintenance workflow.

The app uses HTML, CSS, and JavaScript with no runtime dependencies. Development tools are pinned in `package.json` (Node.js 20 or newer):

```sh
npm ci                     # esbuild, Playwright and Tailwind at fixed versions
npx playwright install chromium
npm run serve              # http://127.0.0.1:8765/
npm run check              # script.js matches src/app/
npm run test:unit          # Node tests, no browser
npm run test:browser       # every Playwright suite (performance runs separately: npm run test:perf)
npm run build              # dist/: minified scripts and styles with content-hashed names
npm run test:dist          # dist/ in a browser, under a subpath as on GitHub Pages (build first)
```

`node tools/run-tests.cjs browser turntable` runs only the suites whose names contain a word. Browser suites serve the repository themselves; set `TEST_BASE_URL` to test a running server, or `CHROMIUM_PATH` to use another Chromium. GitHub Actions runs the build check, unit tests, the production build and the browser suites on every push to `main` and on pull requests (`.github/workflows/ci.yml`). It also opens the production build in a browser; on `main`, when every job passes, it publishes that same build to GitHub Pages.

The site is the contents of `dist/`: hashed file names let browsers cache scripts and styles indefinitely while still picking up each release. The service worker (`service-worker.js`) keeps the app usable offline after the first visit; it registers on HTTPS and on `localhost`/`127.0.0.1`. Uncaught errors appear as a short notice in the corner instead of failing silently (`src/modules/error-reporter.js`).

Application code is split by responsibility in [`src/app/`](src/app/README.md); supporting modules are in [`src/modules/`](src/modules/README.md), translations in [`src/i18n/`](src/i18n/README.md), and styles in [`styles/`](styles/README.md). After editing a section under `src/app/`, regenerate `script.js` with `node tools/build-script.cjs`. Opening the repository directly loads this classic entry point from the root beside `index.html`; the published site loads its minified copy from `dist/`.

Tailwind utility classes are compiled ahead of time into [`styles/tailwind.css`](styles/tailwind.css); the browser no longer runs the Tailwind Play CDN compiler. After adding or changing a utility class in `index.html` or `src/`, rebuild it (this step needs npm):

```sh
npx tailwindcss@3.4.19 -c tools/tailwind.config.cjs -i tools/tailwind.input.css -o styles/tailwind.css --minify
```

`node tests/performance.browser.cjs` measures a scene with ten connected devices: it checks that a still scene lets the visual loop rest and prints pan, zoom and drag costs at 4× CPU throttling for before/after comparisons.

Choose Portuguese or English in the **Language** selector at the root of Settings. [`languages.js`](src/i18n/languages.js) provides translations and tracks dynamic interface elements; the selected language is saved in this browser.

The test suite covers audio activation/resumption, moving groups with furniture, and consistent sound-signature indicators. See the [signal model and electrical limits](docs/reference/REVISAO-SINAIS.md), [control library](docs/reference/COMPONENTES.md), and [equipment fonts](assets/fonts/README.md).

The [documentation images](docs/images/README.md) are simulator captures; diagrams illustrate signal paths. Models are virtual approximations: W, Ω, dB, and graphs are not measurements of physical equipment or predictions of acoustic volume in a room. Consult manufacturers' specifications for real systems.

### Guided access and examples

**Settings → Guided access** opens an interactive tutorial in the current project. A lower bar guides one action at a time, highlights controls, and offers **Locate**, **Back**, **Skip topic**, and **Exit**. The next arrow becomes available when the app detects the completed action. No music, authentication, or capture starts automatically. Changes made while practicing remain in the project.

On first launch, the invitation appears after calibration is completed or skipped. You can decline, continue later, or restart from Settings. Progress is preserved when returning from Spotify authentication. The Spotify topic explains that equalizers and other effects do not process Spotify audio; the chain controls audibility and volume.

**Settings → Setup examples** is a separate feature with five systems on furniture: CD/MP3 with active speakers; external input with an amplifier and passive speakers; an equalization lab; tape with shared headphones; and a Spotify collection with a turntable. The menu lists each example's requirements and first step. Replacing a nonempty canvas requires confirmation. Export your project first if you may need it later. The app stores the current assembly locally before replacement and restores it with its audio files if loading fails. Replacement requires local storage and resets movement history. Sources start paused, with no active capture.


To validate guided access, run `node --test tests/guided-access.test.cjs`. The optional browser check uses Playwright and Chromium: start a local server, then run `node tests/guided-access.browser.cjs` (`TEST_BASE_URL` and `CHROMIUM_PATH` can change the address and executable).

Loose album covers and records snap to the grid when dropped on the canvas, including when restoring a project. A record on a turntable follows the platter's exact position. During startup, the interface appears after catalog preparation and project restoration; the HTML no longer contains the replaced catalog drawings.

## License

Audio Lab is released under the [MIT License](LICENSE).
