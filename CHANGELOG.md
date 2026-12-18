# Changelog

## v1.0.0 - First release

- C64 port of the whole game, PAL and NTSC.
- VIC-20 port for the unexpanded machine, PAL and NTSC: its own program, the rooms worked out from their data.
- `'` moves up as well as `*` (the C64's `;` and `7` keys, which VICE sends for `'`).
- C64: rooms draw in about half the time (1.2 to 1.5 seconds, from 2.3 to 2.8): drawn cells are kept by content and reused, shapes on whole cells go straight into the scene, and only cells written to are drawn.
- Headless VICE checks for both machines (`make test`).
