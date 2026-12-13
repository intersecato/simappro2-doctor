# Patch: Main Locale Polling Interval (3s -> 30s)
# Raises the Vue locale IPC polling interval in main.js from 3s (3e3) to 30s (3e4).

$asarPath = Join-Path $env:LOCALAPPDATA 'SimAppPro2\resources\app.asar'
$mark = '/*locale-30s*/'
$pattern = [regex]'(?<prefix>Starting locale polling \(5s delay done\)"\),(?<fn>[a-zA-Z_$][\w$]*)\(\)\},5e3\),setInterval\(\k<fn>,)3e3(?<suffix>\))'

[pscustomobject]@{
    Id            = 'main-locale-poll-interval'
    Name          = 'Main Locale Polling Interval (3s -> 30s)'
    Description   = 'Reduces locale IPC polling frequency in dist/app/main.js from every 3s to every 30s.'
    FixedUpstream = 'No (observed in SimAppPro2 v37.10.3)'
    TargetType    = 'asar'
    TargetPath    = $asarPath
    AsarEntries   = @(
        'dist/app/main.js'
    )

    GetState      = {
        param([string]$Text, [string]$Entry)
        if ($Text.Contains($mark)) {
            return @{ State = 'patched'; Detail = '30s locale polling active' }
        }
        $m = $pattern.Matches($Text)
        if ($m.Count -eq 1) {
            return @{ State = 'applicable'; Detail = '3s locale polling found' }
        }
        return @{ State = 'unsupported'; Detail = "pattern matched $($m.Count) times (expected 1)" }
    }.GetNewClosure()

    Apply         = {
        param([string]$Text, [string]$Entry)
        return $pattern.Replace($Text, {
            param($m)
            "$($m.Groups['prefix'].Value)3e4$mark$($m.Groups['suffix'].Value)"
        })
    }.GetNewClosure()
}
