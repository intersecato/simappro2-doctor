# Minimal pure-PowerShell ASAR reader/updater (no Node.js dependency).
Add-Type -AssemblyName System.Web.Extensions

function New-AsarSerializer {
    $ser = New-Object System.Web.Script.Serialization.JavaScriptSerializer
    $ser.MaxJsonLength = [int]::MaxValue
    $ser.RecursionLimit = 256
    return $ser
}

function Read-AsarArchive {
    param([string]$AsarPath)
    $fs = [IO.File]::OpenRead($AsarPath)
    try {
        $hdr = New-Object byte[] 16
        $read = $fs.Read($hdr, 0, 16)
        if ($read -ne 16) { throw "Invalid ASAR header in $AsarPath" }

        $u1 = [BitConverter]::ToUInt32($hdr, 4)
        $jsonLen = [BitConverter]::ToUInt32($hdr, 12)
        $dataStart = [int64]$u1 + 8

        $jsonBytes = New-Object byte[] $jsonLen
        $null = $fs.Read($jsonBytes, 0, [int]$jsonLen)
        $jsonStr = [System.Text.Encoding]::UTF8.GetString($jsonBytes)

        $ser = New-AsarSerializer
        $tree = $ser.DeserializeObject($jsonStr)
        return @{
            Path      = $AsarPath
            DataStart = $dataStart
            Tree      = $tree
        }
    }
    finally {
        $fs.Close()
    }
}

function Get-AsarEntryNode {
    param(
        [hashtable]$Archive,
        [string]$EntryPath
    )
    $parts = $EntryPath.Trim('/').Split('/')
    $cur = $Archive.Tree
    foreach ($part in $parts) {
        if (-not $cur.ContainsKey('files') -or -not $cur['files'].ContainsKey($part)) {
            return $null
        }
        $cur = $cur['files'][$part]
    }
    return $cur
}

function Read-AsarEntryText {
    param(
        [hashtable]$Archive,
        [string]$EntryPath,
        [System.Text.Encoding]$Encoding
    )
    $node = Get-AsarEntryNode -Archive $Archive -EntryPath $EntryPath
    if ($null -eq $node -or $node.ContainsKey('unpacked') -and $node['unpacked']) {
        return $null
    }
    $size = [int]$node['size']
    $offset = [int64]$node['offset']
    $buf = New-Object byte[] $size
    $fs = [IO.File]::OpenRead($Archive.Path)
    try {
        $null = $fs.Seek($Archive.DataStart + $offset, [IO.SeekOrigin]::Begin)
        $total = 0
        while ($total -lt $size) {
            $n = $fs.Read($buf, $total, $size - $total)
            if ($n -le 0) { break }
            $total += $n
        }
    }
    finally {
        $fs.Close()
    }
    return $Encoding.GetString($buf)
}

function Write-AsarWithReplacements {
    param(
        [string]$AsarPath,
        [hashtable]$Replacements # EntryPath -> [byte[]] newBytes
    )
    $archive = Read-AsarArchive -AsarPath $AsarPath
    $entries = New-Object System.Collections.Generic.List[object]

    function Collect-Entries {
        param($Node, [string]$Prefix)
        if ($Node.ContainsKey('files')) {
            foreach ($k in $Node['files'].Keys) {
                $child = $Node['files'][$k]
                $full = if ($Prefix) { "$Prefix/$k" } else { $k }
                Collect-Entries -Node $child -Prefix $full
            }
        }
        elseif (-not ($Node.ContainsKey('unpacked') -and $Node['unpacked']) -and -not $Node.ContainsKey('link')) {
            $entries.Add(@{
                Path      = $Prefix
                Node      = $Node
                OldOffset = [int64]$Node['offset']
                OldSize   = [int]$Node['size']
            })
        }
    }

    Collect-Entries -Node $archive.Tree -Prefix ''

    # Recompute sizes and sequential offsets for all packed entries
    [int64]$nextOffset = 0
    foreach ($e in $entries) {
        if ($Replacements.ContainsKey($e.Path)) {
            $newSize = $Replacements[$e.Path].Length
        }
        else {
            $newSize = $e.OldSize
        }
        $e.Node['offset'] = $nextOffset.ToString()
        $e.Node['size'] = $newSize
        $nextOffset += $newSize
    }

    $ser = New-AsarSerializer
    $newJson = $ser.Serialize($archive.Tree)
    $newJsonBytes = [System.Text.Encoding]::UTF8.GetBytes($newJson)
    $jsonLen = $newJsonBytes.Length
    $alignedLen = ($jsonLen + 3) -band (-bnot 3)
    $padLen = $alignedLen - $jsonLen

    $hdr = New-Object byte[] 16
    [BitConverter]::GetBytes([uint32]4).CopyTo($hdr, 0)
    [BitConverter]::GetBytes([uint32]($alignedLen + 8)).CopyTo($hdr, 4)
    [BitConverter]::GetBytes([uint32]($alignedLen + 4)).CopyTo($hdr, 8)
    [BitConverter]::GetBytes([uint32]$jsonLen).CopyTo($hdr, 12)

    $tmpPath = "$AsarPath.doctor.tmp"
    $inFs = [IO.File]::OpenRead($AsarPath)
    $outFs = [IO.File]::Create($tmpPath)
    try {
        $outFs.Write($hdr, 0, 16)
        $outFs.Write($newJsonBytes, 0, $jsonLen)
        if ($padLen -gt 0) {
            $pad = New-Object byte[] $padLen
            $outFs.Write($pad, 0, $padLen)
        }

        $copyBuf = New-Object byte[] 65536
        foreach ($e in $entries) {
            if ($Replacements.ContainsKey($e.Path)) {
                $b = $Replacements[$e.Path]
                $outFs.Write($b, 0, $b.Length)
            }
            else {
                $null = $inFs.Seek($archive.DataStart + $e.OldOffset, [IO.SeekOrigin]::Begin)
                $rem = $e.OldSize
                while ($rem -gt 0) {
                    $toRead = [Math]::Min($copyBuf.Length, $rem)
                    $r = $inFs.Read($copyBuf, 0, $toRead)
                    if ($r -le 0) { throw "Unexpected EOF reading $($e.Path)" }
                    $outFs.Write($copyBuf, 0, $r)
                    $rem -= $r
                }
            }
        }
    }
    finally {
        $inFs.Close()
        $outFs.Close()
    }

    Move-Item -LiteralPath $tmpPath -Destination $AsarPath -Force
}
