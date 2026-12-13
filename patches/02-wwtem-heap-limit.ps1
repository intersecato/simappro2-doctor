# Patch: WWTEm Plugin V8 Heap Limit Fix
# Reduces child plugin --max-old-space-size from 1024 MB to 256 MB so V8 GC reclaims memory earlier.

$asarPath = Join-Path $env:LOCALAPPDATA 'SimAppPro2\resources\app.asar'
$origArg = 'max-old-space-size=1024'
$newArg = 'max-old-space-size=256'

[pscustomobject]@{
    Id            = 'wwtem-heap-limit'
    Name          = 'WWTEm Plugin Heap Limit (1024MB -> 256MB)'
    Description   = 'Lowers --max-old-space-size from 1024 to 256 for spawned plugin processes in WWTEm.'
    FixedUpstream = 'No (observed in SimAppPro2 v0.1.190)'
    TargetType    = 'asar'
    TargetPath    = $asarPath
    AsarEntries   = @(
        'node_modules/WWTEm/dist/index.js',
        'node_modules/WWTEm/dist/index.cjs'
    )

    GetState      = {
        param([string]$Text, [string]$Entry)
        if ($Text.Contains($newArg)) {
            return @{ State = 'patched'; Detail = '256MB heap limit set' }
        }
        if ($Text.Contains($origArg)) {
            return @{ State = 'applicable'; Detail = '1024MB heap limit found' }
        }
        return @{ State = 'unsupported'; Detail = 'max-old-space-size pattern not found' }
    }.GetNewClosure()

    Apply         = {
        param([string]$Text, [string]$Entry)
        return $Text.Replace($origArg, $newArg)
    }.GetNewClosure()
}
