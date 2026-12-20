# Contributing

Thanks for your interest in Planet Generator.

## Before you start

- Open an issue to describe a bug or a feature before writing a large change. Small fixes can go straight to a pull request.
- Search existing issues first to avoid duplicates.

## Development setup

1. Install Roblox Studio, and [Rojo 7](https://rojo.space/) if you want to sync automatically.
2. Clone the repository and run `rojo serve`, or copy `src/` into a test place.
3. Optional tools: [StyLua](https://github.com/JohnnyMorganz/StyLua) for formatting and [Selene](https://github.com/Kampfkarren/selene) for linting.

## Style

- Luau with `--!strict` where the file already uses it.
- Format with StyLua: `stylua src` (configuration in `.stylua.toml`).
- Keep comments in English. Documentation under `docs/` is in Spanish; add an English section if you prefer, but do not remove the Spanish text.
- Every file starts with a short header comment that names the stage (see existing files).
- No external modules or services. The generator must run with only Roblox services.

## Pull requests

- One topic per pull request. Say what it changes and why.
- Test in Studio: generate a planet with F6, check the quadtree, try flying over it and walking on it if your change touches those parts.
- Update the matching document in `docs/` when you change a public module, a `Config` field or a step of the flow.
- Update `CHANGELOG.md` under a new version heading when your change is user-visible.

## Reporting bugs

Include: what you did, what happened, what you expected, the Studio version, any output from the Output window, and the planet sheet or seed if the bug depends on the planet.

## License

By contributing you agree that your contributions are licensed under the MIT License.
