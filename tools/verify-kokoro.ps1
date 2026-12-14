$ErrorActionPreference = 'Stop'
$manifest = Get-Content assets/kokoro/MANIFEST.json -Raw | ConvertFrom-Json
foreach ($file in $manifest.files.PSObject.Properties) {
    $actual = (Get-FileHash -LiteralPath (Join-Path assets/kokoro $file.Name) -Algorithm SHA256).Hash
    if ($actual -ne $file.Value) { throw "Kokoro checksum mismatch: $($file.Name)" }
}
Write-Output 'PASS: Kokoro model, voices and tokens match recorded SHA256.'
