# Patch: WWTRpc Broadcast Payload Hoist
# Moves t=this.nestDealParams(t) outside the peer broadcast loop in WWTRpc.send so the payload is serialized once per broadcast instead of N times.

$asarPath = Join-Path $env:LOCALAPPDATA 'SimAppPro2\resources\app.asar'
$mark = '/*rpc-hoist*/'
$pattern = [regex]'for\(let (?<s>[a-zA-Z_$][\w$]*) in this\.peer\.peerInfoInId\)(?<t>[a-zA-Z_$][\w$]*)=this\.nestDealParams\(\k<t>\),this\.rpc\.notify\((?<r>[a-zA-Z_$][\w$]*),\k<t>,\{id:\k<s>\}\);'

[pscustomobject]@{
    Id            = 'wwtrpc-broadcast-hoist'
    Name          = 'WWTRpc Broadcast Payload Hoist'
    Description   = 'Hoists nestDealParams(t) out of the peer loop in WWTRpc.send() so broadcast payloads are processed once instead of per-peer.'
    FixedUpstream = 'No (observed in SimAppPro2 v0.1.190)'
    TargetType    = 'asar'
    TargetPath    = $asarPath
    AsarEntries   = @(
        'node_modules/WWTRpc/dist/index.js',
        'node_modules/WWTRpc/dist/index.cjs'
    )

    GetState      = {
        param([string]$Text, [string]$Entry)
        if ($Text.Contains($mark)) {
            return @{ State = 'patched'; Detail = 'nestDealParams hoisted' }
        }
        $m = $pattern.Matches($Text)
        if ($m.Count -eq 1) {
            return @{ State = 'applicable'; Detail = 'in-loop nestDealParams found' }
        }
        return @{ State = 'unsupported'; Detail = "pattern matched $($m.Count) times (expected 1)" }
    }.GetNewClosure()

    Apply         = {
        param([string]$Text, [string]$Entry)
        return $pattern.Replace($Text, {
            param($m)
            $t = $m.Groups['t'].Value
            $s = $m.Groups['s'].Value
            $r = $m.Groups['r'].Value
            "$t=this.nestDealParams($t);$mark" + "for(let $s in this.peer.peerInfoInId)this.rpc.notify($r,$t,{id:$s});"
        })
    }.GetNewClosure()
}
