# Patch: DeviceSetting Steam Userdata Scope
# Restricts fs.readdirSync inside Steam\userdata\<SteamID> in WWTEx_deviceSetting to MSFS AppIDs (1250410, 2537590)
# so SimAppPro 2 does not recursively scan unrelated Steam games, mods, saves, or crash dumps.

$mark = '/*userdata-scope*/'
$pattern = [regex]"import\s*\*\s*as\s+(?<fs>[a-zA-Z_`$][\w`$]*)\s+from\s*['""](?:node:)?fs['""]\s*;"

[pscustomobject]@{
    Id            = 'devicesetting-steam-userdata-scope'
    Name          = 'DeviceSetting Steam Userdata Scope'
    Description   = 'Restricts Steam\userdata traversal in WWTEx_deviceSetting to MSFS AppIDs (1250410, 2537590) so unrelated game folders are skipped.'
    FixedUpstream = 'No (observed in SimAppPro2 v0.1.220)'
    TargetPath    = Join-Path $env:APPDATA 'SimAppPro2\extension\extensions\WWTEx_deviceSetting\dist\index.js'

    GetState      = {
        param([string]$Text)
        if ($Text.Contains($mark)) {
            return @{ State = 'patched'; Detail = 'Steam userdata traversal scoped to MSFS AppIDs' }
        }
        $m = $pattern.Matches($Text)
        if ($m.Count -eq 1) {
            return @{ State = 'applicable'; Detail = 'unscoped fs namespace import found' }
        }
        return @{ State = 'unsupported'; Detail = "pattern matched $($m.Count) times (expected 1)" }
    }.GetNewClosure()

    Apply         = {
        param([string]$Text)
        $m = $pattern.Matches($Text)
        if ($m.Count -ne 1) {
            return $null
        }
        $fsVar = $m[0].Groups['fs'].Value
        $rawVar = "${fsVar}_raw"
        $replacement = "import*as $rawVar from'fs';const $fsVar={...$rawVar,readdirSync:(p,o)=>{const r=$rawVar.readdirSync(p,o);if(typeof p==='string'&&/[\\/]userdata[\\/]\d+[\\/]?$/i.test(p)){return r.filter(e=>{const n=typeof e==='string'?e:e.name;return n==='1250410'||n==='2537590';});}return r;}};$mark"
        return $Text.Substring(0, $m[0].Index) + $replacement + $Text.Substring($m[0].Index + $m[0].Length)
    }.GetNewClosure()
}
