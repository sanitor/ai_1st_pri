param([string]$Tag)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
Push-Location "$root/experiments/flutter_overlay_spike"
try {
  $line = Select-String -Path pubspec.yaml -Pattern '^version: (\d+\.\d+\.\d+)\+(\d+)$'
  $version = $line.Matches[0].Groups[1].Value
  if ($Tag -and $Tag -cne "windows-v$version") { throw "Expected windows-v$version" }
  flutter build windows --release --no-pub
  if ($LASTEXITCODE) { throw 'Flutter build failed' }
  $release = 'build/windows/x64/runner/Release'
  $exe = 'ai_1st_school_overlay.exe'
  $info = (Get-Item "$release/$exe").VersionInfo
  if ($info.FileVersion -ne $line.Line.Substring(9)) { throw 'Unexpected EXE version' }
  $dist = New-Item -ItemType Directory -Force "$root/dist"
  $zip = "$dist/AI-1st-Pri-v$version-Windows-x64.zip"
  Copy-Item "$root/LICENSE" "$release/LICENSE.txt"
  Compress-Archive -Path "$release/*" -DestinationPath $zip -Force
  $hash = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLowerInvariant()
  "$hash  $(Split-Path $zip -Leaf)" | Set-Content "$zip.sha256" -Encoding ascii
  $stage = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
  try {
    Expand-Archive $zip $stage
    foreach ($file in @($exe, 'flutter_windows.dll', 'data/app.so', 'data/icudtl.dat',
                         'window_manager_plugin.dll', 'screen_retriever_windows_plugin.dll',
                         'data/flutter_assets/assets/paper_doll/rig.json')) {
      if (!(Test-Path "$stage/$file")) { throw "Missing $file" }
    }
    $app = Start-Process "$stage/$exe" -WorkingDirectory $stage -WindowStyle Hidden -PassThru
    try {
      if ($app.WaitForExit(6000)) { throw "Early exit $($app.ExitCode)" }
      if (!$app.Responding) { throw 'App is unresponsive' }
      Write-Host "Startup OK $hash"
    } finally {
      if (!$app.HasExited -and (!$app.CloseMainWindow() -or !$app.WaitForExit(3000))) {
        $app.Kill()
        $app.WaitForExit()
      }
    }
  } finally {
    if ((Split-Path $stage) -eq $env:TEMP -and (Test-Path $stage)) {
      Remove-Item -LiteralPath $stage -Recurse -Force
    }
  }
} finally {
  Pop-Location
}
