# Patch: WWTPeer Heartbeat Interval Tuning
# Increases default ZeroMQ peer heartbeatInterval from 5s (5*1e3) to 15s (15*1e3) to reduce idle IPC traffic.

$asarPath = Join-Path $env:LOCALAPPDATA 'SimAppPro2\resources\app.asar'
$mark = '/*hb-15s*/'
$pattern = [regex]'(?<lhs>heartbeatInterval=[a-zA-Z_$][\w$]*\.heartbeatInterval\|\|)5\*1e3'

[pscustomobject]@{
    Id            = 'wwtpeer-heartbeat-interval'
    Name          = 'WWTPeer Heartbeat Interval (5s -> 15s)'
    Description   = 'Raises default ZeroMQ peer heartbeatInterval from 5s to 15s to cut background IPC probe frequency.'
    FixedUpstream = 'No (observed in SimAppPro2 v0.1.220)'
    TargetType    = 'asar'
    TargetPath    = $asarPath
    AsarEntries   = @(
        'node_modules/WWTPeer/dist/index.js',
        'node_modules/WWTPeer/dist/index.cjs'
    )

    GetState      = {
        param([string]$Text, [string]$Entry)
        if ($Text.Contains($mark)) {
            return @{ State = 'patched'; Detail = '15s heartbeat active' }
        }
        $m = $pattern.Matches($Text)
        if ($m.Count -ge 1) {
            return @{ State = 'applicable'; Detail = "found $($m.Count) 5s heartbeat default(s)" }
        }
        return @{ State = 'unsupported'; Detail = 'heartbeatInterval pattern not found' }
    }.GetNewClosure()

    Apply         = {
        param([string]$Text, [string]$Entry)
        return $pattern.Replace($Text, { param($m) "$($m.Groups['lhs'].Value)15*1e3$mark" })
    }.GetNewClosure()
}
