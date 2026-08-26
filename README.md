# TopStats for Garry's Mod

The official TopStats Analytics addon for Garry's Mod servers. Player
connects, disconnects with session length, deaths, and a server stats
heartbeat land in your TopStats workspace as events, attributed per player -
plus a global so any addon can track its own events through the same
buffered client.

Server realm only. No chat, no positions, no content of any kind.

## Install

1. Drop this addon into `garrysmod/addons/topstats` (or mount it from the
   Workshop when listed).

2. Create an API key in your TopStats workspace (Settings -> API keys) and
   add to `server.cfg`:

   ```cfg
   topstats_api_key "ts_live_your_key_here"
   ```

3. Restart. Connects, disconnects, deaths, and server stats appear in your
   workspace within seconds.

## What gets sent

| Event | Properties | When |
| --- | --- | --- |
| `player_connected` | `map` | A player spawns in. |
| `player_dropped` | `map`, `session_seconds` | A player disconnects. |
| `player_death` | `map`, `cause` | A player dies (world, player, or the attacker's class). |
| `server_stats` | `players_online`, `max_players`, `map`, `uptime_seconds` | Every `topstats_heartbeat_seconds` (default 60). |

Players are identified by SteamID64, so the same person is the same actor
across sessions and name changes; their current name rides along as the
display label. Bots are ignored.

## Track your own events

Any addon on the server can post through the same buffered client:

```lua
TopStats.Track('quest_completed', { reward = 100 }, {
    actor = ply:SteamID64(),
    actor_label = ply:Nick(),
})
```

`TopStats.Track(name, properties, context)` never errors, batches with
everything else, and retries transient failures. `TopStats.Flush()` sends
the buffer immediately.

## Configuration

All via convars in `server.cfg`:

| Convar | Default | What it does |
| --- | --- | --- |
| `topstats_api_key` | required | Your workspace API key. |
| `topstats_host` | `https://topstats.gg` | API origin override. |
| `topstats_source` | `gmod` | The `_source` label on every event. |
| `topstats_events_sessions` | `1` | Player connect and disconnect events. |
| `topstats_events_deaths` | `1` | Player death events. |
| `topstats_heartbeat_seconds` | `60` | Seconds between `server_stats`. 0 disables. |

## How it works

The wire client is the [TopStats Lua SDK](https://github.com/top-stats/analytics-lua-sdk),
vendored into `lua/topstats/vendor_sdk.lua` with GLua's environment
injected: `HTTP()` for requests, `timer.Simple` for scheduling,
`util.TableToJSON` for encoding. Batching, retries with backoff, and the
drop-oldest queue are the SDK's, tested in its own CI on Lua 5.1 - the
lineage GLua descends from.

Full product documentation: <https://docs.topstats.gg/docs/analytics>
