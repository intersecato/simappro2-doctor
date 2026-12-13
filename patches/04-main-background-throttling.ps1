# Patch: Main Window Background Throttling Fix
# Enables backgroundThrottling on Electron windows so hidden/tray windows throttle timers and rendering.

$asarPath = Join-Path $env:LOCALAPPDATA 'SimAppPro2\resources\app.asar'
$mark = '/*bg-throttle*/'
$pattern = [regex]'backgroundThrottling:(!1|false)'

[pscustomobject]@{
    Id            = 'main-background-throttling'
    Name          = 'Enable Background Window Throttling'
    Description   = 'Changes backgroundThrottling:false to true in main.js so hidden/minimized windows throttle.'
    FixedUpstream = 'No (observed in SimAppPro2 v37.10.3)'
    TargetType    = 'asar'
    TargetPath    = $asarPath
    AsarEntries   = @(
        'dist/app/main.js'
    )

    GetState      = {
        param([string]$Text, [string]$Entry)
        if ($Text.Contains($mark)) {
            return @{ State = 'patched'; Detail = 'backgroundThrottling enabled' }
        }
        $m = $pattern.Matches($Text)
        if ($m.Count -eq 1) {
            return @{ State = 'applicable'; Detail = 'backgroundThrottling disabled' }
        }
        return @{ State = 'unsupported'; Detail = "pattern matched $($m.Count) times (expected 1)" }
    }.GetNewClosure()

    Apply         = {
        param([string]$Text, [string]$Entry)
        return $pattern.Replace($Text, "backgroundThrottling:!0$mark")
    }.GetNewClosure()
}
