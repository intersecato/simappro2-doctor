# Patch: SimLogic High CPU Spin Fix
# Replaces NanoTimer busy-waiting (setImmediate loop) in WWTEx_simLogic with standard setTimeout(..., 5).

$mark = '/*cpu-patch*/'
$pattern = [regex](
    '(?<fn>_0x[0-9a-f]+)=async\(\)=>\{const (?<d>_0x[0-9a-f]+)=_0x[0-9a-f]+;' +
    'await (?:_0x[0-9a-f]+\[\k<d>\(0x[0-9a-f]+\)\]\([\w$]+\)|[\w$]+\([\w$]*\)),' +
    '(?<call>_0x[0-9a-f]+\[\k<d>\(0x[0-9a-f]+\)\]\(\k<fn>,\[\],(?:_0x[0-9a-f]+\[\k<d>\(0x[0-9a-f]+\)\]|\k<d>\(0x[0-9a-f]+\))\));\}'
)

[pscustomobject]@{
    Id            = 'simlogic-cpu-spin'
    Name          = 'SimLogic High CPU Spin Fix'
    Description   = 'Replaces NanoTimer busy-wait loop in WWTEx_simLogic with setTimeout(..., 5) to stop 100% single-core CPU usage.'
    FixedUpstream = 'No (observed in SimAppPro2 v0.1.192)'
    TargetPath    = Join-Path $env:APPDATA 'SimAppPro2\extension\extensions\WWTEx_simLogic\dist\index.js'

    GetState      = {
        param([string]$Text)
        if ($Text.Contains($mark)) {
            return @{ State = 'patched'; Detail = 'CPU fix already applied' }
        }
        $matches_ = $pattern.Matches($Text)
        if ($matches_.Count -eq 1) {
            return @{ State = 'applicable'; Detail = 'NanoTimer spin loop found' }
        }
        return @{ State = 'unsupported'; Detail = "pattern matched $($matches_.Count) times (expected 1)" }
    }.GetNewClosure()

    Apply         = {
        param([string]$Text)
        $matches_ = $pattern.Matches($Text)
        if ($matches_.Count -ne 1) {
            return $null
        }
        $m = $matches_[0]
        $call = $m.Groups['call']
        $replacement = "setTimeout($($m.Groups['fn'].Value),5)$mark"
        return $Text.Substring(0, $call.Index) + $replacement + $Text.Substring($call.Index + $call.Length)
    }.GetNewClosure()
}
