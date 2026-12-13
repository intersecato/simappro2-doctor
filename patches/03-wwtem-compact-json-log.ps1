# Patch: WWTEm Compact JSON Logging Fix
# Replaces pretty-printed JSON.stringify(x,null,2) in the console logger chunks with compact JSON.stringify(x).

$asarPath = Join-Path $env:LOCALAPPDATA 'SimAppPro2\resources\app.asar'
$mark = '/*compact-log*/'
$pattern = [regex]'return JSON\.stringify\((?<v>[a-zA-Z_$][\w$]*),null,2\)'

[pscustomobject]@{
    Id            = 'wwtem-compact-json-log'
    Name          = 'WWTEm Compact JSON Console Logging'
    Description   = 'Removes 2-space pretty-printing from console logger JSON.stringify calls to reduce CPU and GC spikes.'
    FixedUpstream = 'No (observed in SimAppPro2 v0.1.190)'
    TargetType    = 'asar'
    TargetPath    = $asarPath
    AsarEntries   = @(
        'node_modules/WWTEm/dist/chunk-BUP4HBVE.js',
        'node_modules/WWTEm/dist/chunk-DXB4TQDN.cjs'
    )

    GetState      = {
        param([string]$Text, [string]$Entry)
        if ($Text.Contains($mark)) {
            return @{ State = 'patched'; Detail = 'compact JSON logging active' }
        }
        $m = $pattern.Matches($Text)
        if ($m.Count -ge 1) {
            return @{ State = 'applicable'; Detail = "found $($m.Count) pretty-print call(s)" }
        }
        return @{ State = 'unsupported'; Detail = 'pretty-print pattern not found' }
    }.GetNewClosure()

    Apply         = {
        param([string]$Text, [string]$Entry)
        return $pattern.Replace($Text, { param($m) "return JSON.stringify($($m.Groups['v'].Value))$mark" })
    }.GetNewClosure()
}
