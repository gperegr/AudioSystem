# Equipment fonts

These fonts are distributed under the **SIL Open Font License 1.1**, which permits use, embedding, and redistribution, including commercial use. The font files remain copyrighted; the license grants these permissions. Keep each family's copyright notices and full license in its `OFL.txt` file when redistributing.

| Use | Family / file | Upstream source |
| --- | --- | --- |
| Vintage lettering and analog instruments | Barlow Condensed SemiBold | https://github.com/google/fonts/tree/main/ofl/barlowcondensed |
| Technical studio lettering | Barlow Medium | https://github.com/google/fonts/tree/main/ofl/barlow |
| Modern equipment | Manrope Variable | https://github.com/google/fonts/tree/main/ofl/manrope |
| Digital displays and numeric readouts | IBM Plex Mono Medium | https://github.com/google/fonts/tree/main/ofl/ibmplexmono |

The original, unmodified files come from Google Fonts. They load locally through `@font-face` in [`styles/app.css`](../../styles/app.css), so these four families do not depend on an external font service. The general application interface uses a separate typeface.

See `brand-identities/README.md` for the seven OFL lettering sources used to generate the outlined manufacturer identities. They are build inputs and are not loaded as browser fonts.
