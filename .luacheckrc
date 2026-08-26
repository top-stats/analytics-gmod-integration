std = 'min'
max_line_length = 120

globals = { 'TopStatsCore', 'TopStats' }
read_globals = {
    -- GLua server realm surface this addon touches.
    'SERVER', 'include', 'CreateConVar', 'FCVAR_ARCHIVE', 'FCVAR_PROTECTED',
    'FCVAR_UNREGISTERED', 'bit', 'HTTP', 'istable', 'timer', 'util', 'hook',
    'IsValid', 'game', 'player', 'CurTime', 'print', 'os', 'math',
}
files['lua/topstats/vendor_sdk.lua'] = {
    globals = { 'TopStatsCore' },
}
