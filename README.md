# Neon Circuit

Night street racing for [Legacy Multiplayer](https://github.com/Legacy-Multiplayer). Build your own car, make a room and
race other players or bots through a city made for it.

## Preview

![Cars waiting on the start grid between the grandstand and the shops](docs/images/start-grid.jpg)

![A red car sliding into a corner lined with neon signs](docs/images/corner.jpg)

## Features

- Player-made rooms: up to six races at once, each with its own race type, difficulty, laps and up to 16 cars
- Three race types: Circuit, Drift Battle and Knockout
- Bots in Easy, Medium and Hard that brake for corners, overtake, and spin or slide when you hit them
- A garage with ten cars: paint, paintjobs, wheel size, body, neon lights, handling, and engine, tire, brake and turbo
  upgrades
- Accounts with a password, money, levels, daily tasks, a login bonus and lap records
- Free drive: drift for cash and set lap times whenever you like
- Its own display, minimap and player list in place of the game's, and voice chat

## Requirements

| Name | What it is for | Goes into |
| --- | --- | --- |
| [Server](https://github.com/Legacy-Multiplayer/Server/releases/latest) | Runs the game, with its built-in addons | this folder |
| [Addon-SQLite](https://github.com/Legacy-Multiplayer/Addon-SQLite/releases/latest) | Accounts, cars, money and lap records | `addons` |
| [Addon-Sscanf](https://github.com/Legacy-Multiplayer/Addon-Sscanf/releases/latest) | IPL-Loader reads the map with it | `addons` |
| [IPL-Loader](https://github.com/Legacy-Multiplayer/IPL-Loader/releases/latest) | Loads the map | `includes` |

Each name opens its download page. The server and the addons come in a Windows and a Linux version.

## Start your own

1. Download or clone this repository.
2. Download the server. Copy its program (`server.exe` on Windows, `server` on Linux) and its `addons` folder here. Leave
   its `main` folder and `setup.json` out: this repository has its own.
3. Get the other three, either way:
   - **With LMP**, in the terminal of VS Code with Lua Integration:

     ```sh
     lmp install
     ```

   - **By hand**, from the links above: the `.dll` (Windows) or `.so` (Linux) of both addons goes into `addons`, and the
     two `.lua` files from the `includes` folder of IPL-Loader go into `includes`.
4. Start the server and join `127.0.0.1:7777` with your Legacy client. On Windows, open `server.exe` and press
   **START SERVER**. On Linux, run `chmod +x server` once, then `./server`.

A 64-bit Linux needs the 32-bit C library, see the [server's README](https://github.com/Legacy-Multiplayer/Server#linux).
The first start takes a few seconds longer while the server packs the models. The server is ready when it says
`[Neon] Database ready` and `[Neon] Map ready`.

## Settings

| What | Where |
| --- | --- |
| Name, port, player limit, public list | `setup.json` |
| Number of rooms, time of day, light, bot speed, how hard crashes are | `main/config.lua` |
| Prices, prize money, daily tasks | `main/garage/shop.lua` |
| Cars, colours, neon lights, handling | `main/garage/parts.lua` |

There are 16 parking places. Players who join when all are taken can watch, but have no car; they get one by joining
again when a place is free.

Everything the server remembers is in `resources/data/neon.sqlite`. Stop the server before you copy it as a backup.

## Keys

| Key | Does |
| --- | --- |
| M | Menu: rooms, rankings and daily tasks |
| G | Garage |
| K | Free drive |
| N | Turbo, once you have bought one |
| R | Back on the track |
| L | Leave the room or free drive; twice during a race |
| TAB (hold) | Players, map and all keys |
| B (hold) | Talk to everyone in the same race, or to everyone in the city |

The same works with commands: `/menu`, `/race`, `/garage`, `/drive`, `/turbo`, `/reset`, `/leave`, `/top` and `/help`. The
game is made for a keyboard: there are no buttons for phones.

## How it is built

```text
main/
  main.lua      ties login, city, garage and races together
  config.lua    settings of this game mode
  core/         database, money and levels, loading the city, voice chat
  garage/       cars, what the garage offers, prices
  race/         rooms and races, bots, crashes, drift points and turbo
  ui/           display, login, menu, minimap, player list, camera flight behind the login
  maps/         places in the city, and the track with its gates and start grid
includes/       IPL-Loader goes here
addons/         the addons go here
assets/         the map's models and the web pages
resources/      map placements (.ide, .ipl), the database
docs/images/    the pictures in this file
```

The city is made from scratch and stands above the sea, south of San Andreas. It uses model IDs 190001 to 190064.

## License

[MIT](LICENSE)
