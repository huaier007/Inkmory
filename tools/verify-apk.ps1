param([string]$Path = 'build/app/outputs/flutter-apk/app-release.apk')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $Path).Path)
try {
    $entry = $archive.GetEntry('assets/dictionary.pack')
    if ($null -eq $entry) { throw 'Packaged dictionary asset is missing.' }
    $stream = $entry.Open()
    try {
        if ($stream.ReadByte() -ne 31 -or $stream.ReadByte() -ne 139) { throw 'Dictionary gzip header was altered during packaging.' }
    } finally { $stream.Dispose() }
    foreach ($name in @('assets/flutter_assets/assets/learning.json', 'assets/flutter_assets/assets/ECDICT-LICENSE.txt')) {
        if ($null -eq $archive.GetEntry($name)) { throw "Missing asset: $name" }
    }
    $manifest = Get-Content assets/kokoro/MANIFEST.json -Raw | ConvertFrom-Json
    foreach ($item in $manifest.files.PSObject.Properties) {
        $asset = $archive.GetEntry("assets/flutter_assets/assets/kokoro/$($item.Name)")
        if ($null -eq $asset) { throw "Kokoro asset missing: $($item.Name)" }
        $data = $asset.Open()
        $digest = [Security.Cryptography.SHA256]::Create()
        try { $actual = [BitConverter]::ToString($digest.ComputeHash($data)).Replace('-', '').ToLowerInvariant() }
        finally { $data.Dispose(); $digest.Dispose() }
        if ($actual -ne $item.Value) { throw "Packaged Kokoro checksum mismatch: $($item.Name)" }
    }
    Write-Output 'PASS: packaged Kokoro model, voices and tokens verified.'
    Write-Output "PASS: dictionary gzip preserved ($($entry.Length) bytes), learning content and license included."
} finally { $archive.Dispose() }
