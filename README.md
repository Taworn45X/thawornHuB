# ⚡ thawornHuB

> **thawornHuB** — High-Performance, Minimalist, 60 FPS Roblox Script Suite & Automation Hub powered by custom-hardened Rayfield Interface Architecture.

---

## 🚀 Quick Start (One-Line Executor Loader)

Copy and execute the command below in any modern Roblox executor (Delta, Fluxus, Wave, Codex, Arceus X, etc.):

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/Taworn45X/thawornHuB/main/loader.lua"))()
```

The loader automatically detects your current game by `PlaceId`, downloads the corresponding script, and boots the minimal interface seamlessly.

---

## 🎮 Supported Games

| Game Name | Status | PlaceId | Key Features |
| :--- | :---: | :---: | :--- |
| **Build and Kill Zombies** | ✅ Active | `105011592530400` | Auto Drive (100 studs/s), Ghost Obstacles (No-Clip), Adaptive Anti-Snap, Auto Roll & Buy, Auto Build, Skills, Quests, Anti-AFK |
| **Anime Dice [UPD 7]** | ✅ Active | `113290951185459` | Auto Fast Roll, Auto Rebirth, Auto Collect Drops/Orbs, Auto Tower, Quests, Dual-Engine (AKkiwi & ScriptBlox) |

---

## 💎 Features & Architecture

* **Minimal & Ultra-Fluid:** Clean 5-tab interface styled in `Amethyst` (Deep Dark Violet / Neon). Zero bloat, zero intrusive ads or banners.
* **Zero-Telemetry Privacy:** All background analytics, tracking tokens, and remote webhooks stripped 100%.
* **Offline Caching:** Saves game scripts locally to `thaworn_cache/` for instant execution even during network hiccups.
* **Mobile Friendly:** Built-in floating toggle button for mobile and touchscreen executors.

---

## 📁 Repository Structure

```text
thawornHuB/
├── loader.lua                  # Universal Oneliner Loader
├── games/
│   ├── buildzombies.lua        # Build and Kill Zombies Suite
│   └── animedice.lua           # Anime Dice Automation Suite
├── lib/
│   └── ThawornUI.lua           # Zero-Telemetry Rayfield Interface Engine
└── README.md                   # Documentation & Setup Guide
```

---

*Crafted with precision for thawornHuB.*

## AutoDump v2

Use the original GitHub loading flow, once in the emulator:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/Taworn45X/thawornHuB/main/tools/AutoDump.lua?t=" .. os.time(), false))()
```

The script uploads to the PC relay automatically; no persistent LiveBridge client
or Connected heartbeat is needed. The cache-busting timestamp fetches the current
GitHub version. Run `tools/AutoDump.lua` once to capture every reachable client-visible DataModel
node, without name filters, hierarchy-depth limits or per-parent child caps.
The capture also includes nil instances, loaded modules and executor-known scripts
when those capabilities exist. It does not execute unknown modules or fire game
remotes. This is a snapshot, not an ongoing remote-traffic recorder.

The JSON contains flat nodes with unique snapshot IDs, parent/child references,
path segments, tags, typed Attributes and properties, all remote/bindable classes,
and a script manifest. Source/decompile/bytecode results are recorded separately
with unavailable, failed and timeout statuses. Property metadata is bundled in
`tools/AutoDumpPropertySchema.json` with its upstream SHA-256; plain JSON metadata
may be fetched if unavailable locally. No remote executable dependency is loaded.

Files are saved in the executor's `thaworn_dumps/` folder before upload. The v2
LiveBridge receiver accepts base64 chunks, verifies byte length and Adler-32, then
returns a SHA-256 receipt. It retains `bridge_server/dumps/<dumpId>.json` history
and atomically updates `last_game_dump.json`. Existing `/api/dump` clients remain
supported. Start the updated receiver with `python bridge_server/run_relay.py`.

For local development only, the receiver also serves the current local script
with no browser cache. On the same PC:

```lua
loadstring(game:HttpGet("http://127.0.0.1:34872/api/autodump.lua"))()
```

On another device, replace `127.0.0.1` with the reachable PC address. The GitHub
loader above remains the normal entry point. Property metadata can be fetched
from the relay or the bundled GitHub schema.

AutoDump keeps the original one-shot workflow: execute once in the emulator,
upload to the PC relay, and inspect `last_game_dump.json` on the PC. It does not
require LiveBridgeClient to be running or `/api/status` to show Connected. The
persistent LiveBridge/MCP client is optional for interactive commands, not a
prerequisite for receiving a dump. The observed PC LAN address for this session
is `192.168.10.79`; AutoDump currently tries it first.

Optional configuration before execution:

```lua
getgenv().THAWORN_AUTODUMP_CONFIG = {
    Hosts = {"127.0.0.1"}, -- use your PC's reachable address on another device
    ReadSources = true,
    SaveBytecode = true,
    DecompileTimeout = 5,
    MaxNodes = 0, -- 0 means no configured cap
    MaxCaptureSeconds = 0,
}
```

Server-only objects, DataStores and unstreamed regions cannot be exported by a
client. Mesh/texture identifiers are recorded; asset file contents are not
downloaded. Permission failures and display-only datatypes are explicit in
coverage. Native non-yielding executor calls cannot be forcibly timed out by Lua.
The receiver currently limits a dump to 256 MiB; an oversized upload fails
explicitly and the local file is retained. V2 consumers should read `nodes`,
`scripts` and `coverage`; the old nested `stages/eventGuis` shape is not emitted.

Validation: `python -m unittest discover -s tests -v` from LuaScriptLab, using
`tests/requirements.txt`. Tests execute the standalone Lua source in a mock
DataModel through lupa and exercise the real HTTP upload routes. Live Roblox and
executor compatibility still require an in-game run.
