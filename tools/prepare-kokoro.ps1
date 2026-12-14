$ErrorActionPreference = 'Stop'
$manifest = Get-Content assets/kokoro/MANIFEST.json -Raw | ConvertFrom-Json
$base = 'https://hf-mirror.com/darkmaniac7/tokforge-assets/resolve/main/kokoro-en-v0_19'
New-Item -ItemType Directory -Force assets/kokoro | Out-Null
foreach ($item in $manifest.files.PSObject.Properties) {
    $target = Join-Path assets/kokoro $item.Name
    if ((Test-Path -LiteralPath $target) -and (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -eq $item.Value) { continue }
    # Write a new complete file; only verified content replaces the asset.
    & curl.exe -L --fail --retry 2 --connect-timeout 20 -o "$target.download" "$base/$($item.Name)"
    if ($LASTEXITCODE -ne 0) { throw "Download failed: $($item.Name)" }
    if ((Get-FileHash -LiteralPath "$target.download" -Algorithm SHA256).Hash -ne $item.Value) { throw "Checksum mismatch: $($item.Name)" }
    Move-Item -LiteralPath "$target.download" -Destination $target -Force
}
& "$PSScriptRoot/verify-kokoro.ps1"
