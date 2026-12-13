# Patch: Logger File Rotation Throttle
# Throttles rotateFileIfNeed() to run at most once every 5 seconds instead of on every console.log call.

$asarPath = Join-Path $env:LOCALAPPDATA 'SimAppPro2\resources\app.asar'
$mark = '/*rot-throttle*/'
$pattern = [regex]'rotateFileIfNeed\(\)\{'

[pscustomobject]@{
    Id            = 'logger-rotation-throttle'
    Name          = 'Logger Rotation Check Throttle (5s)'
    Description   = 'Throttles rotateFileIfNeed() in WWTEm logger chunks to check date/path rotation at most once every 5s.'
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
            return @{ State = 'patched'; Detail = 'rotation check throttled' }
        }
        $m = $pattern.Matches($Text)
        if ($m.Count -eq 1) {
            return @{ State = 'applicable'; Detail = 'unthrottled rotateFileIfNeed found' }
        }
        return @{ State = 'unsupported'; Detail = "pattern matched $($m.Count) times (expected 1)" }
    }.GetNewClosure()

    Apply         = {
        param([string]$Text, [string]$Entry)
        return $pattern.Replace($Text, "rotateFileIfNeed(){let _n=Date.now();if(this.stream&&this._lrc&&_n-this._lrc<5e3)return;this._lrc=_n;$mark")
    }.GetNewClosure()
}
