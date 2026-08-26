--- Wires the platform-agnostic TopStats core to Garry's Mod: GLua's HTTP,
--- timers, and JSON in, gameplay events out. Server realm only; nothing
--- content-shaped (no chat, no positions) is ever sent.

if not SERVER then return end

include('topstats/vendor_sdk.lua')

local api_key_cvar = CreateConVar('topstats_api_key', '',
    bit.bor(FCVAR_ARCHIVE, FCVAR_PROTECTED, FCVAR_UNREGISTERED),
    'Your TopStats workspace API key (ts_live_... or ts_test_...)')
local host_cvar = CreateConVar('topstats_host', '',
    bit.bor(FCVAR_ARCHIVE, FCVAR_PROTECTED),
    'TopStats API origin override')
local source_cvar = CreateConVar('topstats_source', 'gmod',
    FCVAR_ARCHIVE, 'The _source label on every event')
local sessions_cvar = CreateConVar('topstats_events_sessions', '1',
    FCVAR_ARCHIVE, 'Track player connect and disconnect events')
local deaths_cvar = CreateConVar('topstats_events_deaths', '1',
    FCVAR_ARCHIVE, 'Track player death events')
local heartbeat_cvar = CreateConVar('topstats_heartbeat_seconds', '60',
    FCVAR_ARCHIVE, 'Seconds between server_stats events; 0 disables')

local platform = {
    http = function(url, body, headers, callback)
        HTTP({
            url = url,
            method = 'POST',
            body = body,
            type = 'application/json',
            headers = headers,
            success = function(code, _, response_headers)
                local retry_after = nil

                if istable(response_headers) then
                    retry_after = response_headers['Retry-After']
                        or response_headers['retry-after']
                end

                callback(code, '', retry_after)
            end,
            failed = function()
                callback(0, '', nil)
            end,
        })
    end,
    set_timeout = function(ms, fn)
        timer.Simple(ms / 1000, fn)
    end,
    now_iso = function()
        return os.date('!%Y-%m-%dT%H:%M:%SZ')
    end,
    json_encode = function(value)
        return util.TableToJSON(value)
    end,
    log = function(message)
        print('[topstats] ' .. message)
    end,
    random = function()
        return math.random()
    end,
    -- GLua strips os.getenv; convars are the configuration surface here.
    getenv = nil,
}

local api_key = api_key_cvar:GetString()

if api_key == '' then
    print('[topstats] no topstats_api_key convar set - TopStats is disabled until you add one.'
        .. ' Create a key in your workspace under Settings -> API keys, then put'
        .. ' `topstats_api_key "ts_live_..."` in server.cfg.')
    return
end

local core, problem = TopStatsCore.new(platform, {
    api_key = api_key,
    host = host_cvar:GetString(),
    default_source = source_cvar:GetString(),
})

if core == nil then
    print('[topstats] ' .. tostring(problem))
    return
end

--- SteamID64 is the stable identity; the display name rides along as the
--- label so renames never split a player's history.
local function context_for(ply)
    if not IsValid(ply) or not ply:IsPlayer() then
        return {}
    end

    return {
        actor = ply:SteamID64(),
        actor_label = ply:Nick(),
    }
end

local joined_at = {}

if sessions_cvar:GetBool() then
    hook.Add('PlayerInitialSpawn', 'topstats_connect', function(ply)
        if not IsValid(ply) or ply:IsBot() then return end

        joined_at[ply:SteamID64()] = os.time()
        core:track('player_connected', { map = game.GetMap() }, context_for(ply))
    end)

    hook.Add('PlayerDisconnected', 'topstats_disconnect', function(ply)
        if not IsValid(ply) or ply:IsBot() then return end

        local steam_id = ply:SteamID64()
        local properties = { map = game.GetMap() }

        if joined_at[steam_id] ~= nil then
            properties.session_seconds = math.max(0, os.time() - joined_at[steam_id])
            joined_at[steam_id] = nil
        end

        core:track('player_dropped', properties, context_for(ply))
    end)
end

if deaths_cvar:GetBool() then
    hook.Add('PlayerDeath', 'topstats_death', function(victim, _, attacker)
        if not IsValid(victim) or victim:IsBot() then return end

        local cause = 'world'

        if IsValid(attacker) then
            if attacker:IsPlayer() then
                cause = 'player'
            else
                cause = attacker:GetClass()
            end
        end

        core:track('player_death', { cause = cause, map = game.GetMap() },
            context_for(victim))
    end)
end

local heartbeat_seconds = heartbeat_cvar:GetInt()

if heartbeat_seconds > 0 then
    timer.Create('topstats_heartbeat', heartbeat_seconds, 0, function()
        core:track('server_stats', {
            players_online = player.GetCount(),
            max_players = game.MaxPlayers(),
            map = game.GetMap(),
            uptime_seconds = math.floor(CurTime()),
        })
    end)
end

hook.Add('ShutDown', 'topstats_shutdown', function()
    core:shutdown()
end)

--- Other addons post their own events through the same buffered client:
---   TopStats.Track('quest_completed', { reward = 100 }, {
---       actor = ply:SteamID64(), actor_label = ply:Nick(),
---   })
TopStats = {
    Track = function(name, properties, context)
        core:track(name, properties, context)
    end,
    Flush = function()
        core:flush()
    end,
}

print('[topstats] TopStats Analytics is on. Events will appear in your workspace.')
