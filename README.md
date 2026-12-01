<p align="center"><img src="brand/banner.png" alt="Trench County"></p>

# Trench County

**A Roblox town where you trade memecoins.** Sit at a PC in Trench Cafe, open the terminal, trade coins on a bonding curve, then go and spend what you made on cars, houses, guns and clothes. An open-world roleplay game built from scratch over weeks: every script, car, building, sound and screen in it is ours.

**Play it:** [roblox.com/games/121901103139963](https://www.roblox.com/games/121901103139963) · free to play

**$TC**, the official coin of Trench County: CA soon.

<p align="center"><img src="brand/ticker.png" width="180" alt="$TC"></p>

---

## Watch

[![Trench County trailer](media/trailer-poster.jpg)](media/trailer.mp4)

**[Trailer](media/trailer.mp4)** (48 s, real footage recorded in the game, nothing mocked up) · **[In-game intro](media/in-game-intro.mp4)** (the story every new player sees, recorded in Roblox)

## The town

| | |
|---|---|
| ![Main Street at golden hour](media/screens/01-main-street-golden-hour.jpg) | ![Trench Cafe](media/screens/02-trench-cafe.jpg) |
| Main Street at golden hour | Trench Cafe, where you spawn and trade |
| ![TrenchOS desktop](media/screens/03-trenchos-desktop.jpg) | ![The Pulse terminal](media/screens/04-pulse-terminal.jpg) |
| TrenchOS, the PC you sit at | The trading terminal |
| ![Night street](media/screens/05-night-street.jpg) | ![MONARCH casino](media/screens/06-monarch-casino.jpg) |
| Downtown at night | MONARCH casino |
| ![MERIDIAN station](media/screens/07-meridian-station.jpg) | ![The garage](media/screens/08-garage.jpg) |
| MERIDIAN fuel station | The garage and lift |
| ![Store](media/screens/09-store.jpg) | ![VELLANO](media/screens/10-vellano.jpg) |
| Shops | VELLANO |
| ![Glass House](media/screens/11-glass-house.jpg) | ![North shore](media/screens/12-north-shore.jpg) |
| Houses you can buy | The north shore |
| ![Town map](media/screens/13-town-map.jpg) | ![Barista job](media/screens/14-barista-job.jpg) |
| The town map | Starter job: barista |

## What you can do

**Trade**
- Sit at any PC in Trench Cafe and TrenchOS boots: a desktop with apps, then the **Pulse terminal**.
- Launch a coin or trade others on a pump.fun-style bonding curve. Coins are global and persistent across servers, and graduate at 85 ROL.
- **Live pump.fun coins** stream into the terminal through our own relay ([trench-relay](https://github.com/dodo1653/trench-relay)), with their real charts, dev buys and sells, and linked X posts.
- Candle charts on the TradingView model, positions with entry and exit lines, Instant Trade, holder counts, creator fees on your own coins, and a public chat across servers.
- **ROL**, the in-game currency, follows the real SOL/USD price.

**Earn and spend**
- Starter jobs: barista at Trench Cafe (grind, pull the shot, steam the milk, serve the table) and street sweeper.
- A bank and ATMs, a briefcase that carries cash.
- Six cars with their own physics, from a 240 to a 992 Turbo S, plus fuel stations where you pump your own gas.
- Five houses, a gun shop, a tailor with real Roblox clothing, accessories, and MONARCH casino (blackjack, baccarat, sic bo, crash) on free daily chips.

**Live**
- Day and night, rain and fog, street lamps, a cafe radio, a phone with messages, posts and a wallet, a minimap and a town map.
- Breakable windows, cars that take damage and catch fire, fuel pumps that explode.

## Built from scratch

| | |
|---|---|
| Game scripts | **140** in the place at the pause, **~50,000 lines** of Luau, plus later patches ([game/](game)) |
| Vehicle physics | our own sim: raycast suspension, tyre slip, engine torque curve, gearbox, LSD, ABS, turbo, traction control ([CarSim](game/ReplicatedStorage/CarSim.module.lua)) |
| Cars | six bodies converted in Blender from licensed CC0 / CC-BY models, credited in [CREDITS.md](CREDITS.md) |
| Buildings, props, guns | modelled in Blender by script ([pipelines/blender](pipelines/blender), 50 scripts) |
| Sound | engines, guns and the world synthesised by our own code, real CC0 recordings where it matters ([pipelines/sound](pipelines/sound)) |
| UI | our own icons, map renderer and HUD art ([pipelines/ui](pipelines/ui)) |
| Thumbnails | rendered in game, stitched and graded by script ([pipelines/thumbs](pipelines/thumbs)) |

## Repository

```
game/                     every script in the place, by where it lives in the game tree
  ServerScriptService/    trading, jobs, cars, fuel, houses, casino, weapons, damage, chat
  StarterPlayer/          the client: terminal, PC desktop, phone, driving, HUD, map, jobs
  ReplicatedStorage/      shared: bonding curve, CarSim, catalogs, sound bank, coin heads
  ServerStorage/          world builders (roads, buildings, coast) and kits
  _later_patches/         scripts patched live after the snapshot
pipelines/                Blender, sound, UI, thumbnail and texture scripts that made the assets
media/                    trailer, in-game intro, screenshots
brand/                    ticker, banner, share card
CREDITS.md                every third-party model and sound, with its licence
```

## Credits

Car base models, sounds and icons from licensed CC0 / CC-BY sources, listed in [CREDITS.md](CREDITS.md).

*Independent Roblox experience. Not affiliated with, sponsored or endorsed by Roblox Corporation or pump.fun.*
