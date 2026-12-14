# Patch: WWTEm Plugin V8 Heap Limit Fix
# Reduces child plugin --max-old-space-size from 1024 MB to 128 MB so V8 GC reclaims memory aggressively.

$asarPath = Join-Path $env:LOCALAPPDATA 'SimAppPro2\resources\app.asar'
$pattern = [regex]'max-old-space-size=(1024|256)'
$newArg = 'max-old-space-size=128'

[pscustomobject]@{
    Id            = 'wwtem-heap-limit'
    Name          = 'WWTEm Plugin Heap Limit (1024MB -> 128MB)'
    Description   = 'Lowers --max-old-space-size from 1024 to 128 for spawned plugin processes in WWTEm.'
    FixedUpstream = 'No (observed in SimAppPro2 v0.1.192)'
    TargetType    = 'asar'
    TargetPath    = $asarPath
    AsarEntries   = @(
        'node_modules/WWTEm/dist/index.js',
        'node_modules/WWTEm/dist/index.cjs'
    )

    GetState      = {
        param([string]$Text, [string]$Entry)
        if ($Text.Contains($newArg)) {
            return @{ State = 'patched'; Detail = '128MB heap limit set' }
        }
        if ($pattern.IsMatch($Text)) {
            return @{ State = 'applicable'; Detail = 'oversized heap limit found' }
        }
        return @{ State = 'unsupported'; Detail = 'max-old-space-size pattern not found' }
    }.GetNewClosure()

    Apply         = {
        param([string]$Text, [string]$Entry)
        return $pattern.Replace($Text, $newArg)
    }.GetNewClosure()
}
