# Roblox Game Template

A clean, **bootable** starting point for new Roblox games of any genre — survival,
horror, incremental, simulation, and beyond. It ships the wiring every game needs
(auto-loaded systems, typed networking, persistent data, reactive UI) and nothing
genre-specific — drop in your own systems, UI and data and start building.

## Stack

| Concern        | Choice                                                            |
| -------------- | ---------------------------------------------------------------- |
| Build pipeline | [Rokit] · [Wally] · [Rojo] · [darklua] (alias requires) · [Lune] |
| Networking     | [Zap] — typed, binary, codegen'd                                 |
| Data           | [DataService] + ProfileStore (persistent, auto-replicated)       |
| State          | [Charm] atoms                                                    |
| UI             | [Vide] — reactive, auto-mounted, per-screen ScreenGui            |
| Quality        | [StyLua] · [Selene] · GitHub Actions CI                          |

## Quick start

```bash
rokit install      # toolchain
wally install      # packages
lune run dev       # build assets + watch + rojo serve  → connect Studio
```

Build a distributable place file:

```bash
lune run build     # → bin/Game.rbxl
```

Rename the template for your game:

```bash
lune run scripts/init_game "My Cool Game"
```

## What you get out of the box

- **Auto-loaded systems** — drop a module in `controllers/` (client) or `services/`
  (server); the [Loader](src/shared/framework/Loader.luau) runs its `Init`/`Start`
  lifecycle. No hand-maintained require lists.
- **Auto-mounted UI ([Vide])** — drop a screen in `ui/screens/` and it renders; no
  edits to `App.luau`. Each screen gets its own ScreenGui (independent topbar inset /
  draw order), reads state via the local `useAtom` hook, and gets a `*.story.luau`
  auto-scaffolded by `scripts/gen_stories.luau`.
- **Persistence** with a typed [`DataTemplate`](src/shared/constants/DataTemplate.luau),
  loading screen in `ReplicatedFirst`, asset-slicing pipeline, Logger + task-cleanup
  utilities, committed editor settings, and CI.

## Project structure

```
src/
  client/   ui/App.luau  preload/  replicated_first/  init.client.luau  Network.luau
  server/   init.server.luau  Network.luau
  shared/   framework/Loader.luau  state/Atom.luau  constants/{GameConfig,DataTemplate}  remote/Net.luau  utils/{Logger,TaskUtil}
network.zap                # networking schema (Zap codegen source)
scripts/                   # Lune build + asset + init helpers
```

`controllers/`, `services/` and `ui/screens/` appear once you add your own files — the
clean core ships without them.

## Learn more

Architecture, conventions, and "where do I add X?" live in [CLAUDE.md](CLAUDE.md) —
useful for humans and for Claude Code.

[Rokit]: https://github.com/rojo-rbx/rokit
[Wally]: https://wally.run
[Rojo]: https://rojo.space
[darklua]: https://darklua.com
[Lune]: https://lune-org.github.io/docs
[Zap]: https://zap.redblox.dev
[DataService]: https://github.com/leifstout/dataservice
[Charm]: https://github.com/littensy/charm
[Vide]: https://centau.github.io/vide
[StyLua]: https://github.com/JohnnyMorganz/StyLua
[Selene]: https://github.com/Kampfkarren/selene
# robloxlox
