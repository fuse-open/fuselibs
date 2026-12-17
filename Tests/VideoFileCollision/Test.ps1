# Windows integration test for two WPF players sharing a temporary directory.
# From the repo root, run .\Tests\VideoFileCollision\Test.ps1 -Uno <path to uno.exe>
param([string]$Uno = 'uno')
$ErrorActionPreference = 'Stop'

& $Uno doctor -e "$PSScriptRoot\..\..\Source"
if ($LASTEXITCODE) { throw 'Could not update the local Fuse libraries' }
& $Uno build dotnet "$PSScriptRoot\VideoFileCollision.unoproj" -o "$PSScriptRoot\build" -b
if ($LASTEXITCODE) { throw 'Could not build the video fixture' }

# Both app instances share an otherwise empty temporary directory, just like
# a desktop preview running beside the standalone app.
$dir = Join-Path ([IO.Path]::GetTempPath()) ("video-test-" + [guid]::NewGuid())
[void][IO.Directory]::CreateDirectory($dir)
$apps = @()
try {
    foreach ($count in 1, 2) {
        $start = [Diagnostics.ProcessStartInfo]::new('dotnet', 'VideoFileCollision.exe.dll')
        $start.WorkingDirectory = "$PSScriptRoot\build"
        $start.UseShellExecute = $false
        $start.CreateNoWindow = $true
        $start.EnvironmentVariables['TMP'] = $dir
        $start.EnvironmentVariables['TEMP'] = $dir
        $start.EnvironmentVariables['UNO_WINDOW_HIDDEN'] = '1'
        $apps += [Diagnostics.Process]::Start($start)

        $timer = [Diagnostics.Stopwatch]::StartNew()
        while (@(Get-ChildItem -LiteralPath $dir -Filter '*.ready').Count -lt $count) {
            if ($apps.HasExited -contains $true -or $timer.Elapsed.TotalSeconds -gt 15) {
                throw "Playback failed while waiting for player $count"
            }
            Start-Sleep -Milliseconds 100
        }
    }

    if (@(Get-ChildItem -LiteralPath $dir -Filter '*.mp4').Count -ne 2) {
        throw 'Each instance must own a separate movie'
    }
    [IO.File]::WriteAllText((Join-Path $dir 'stop'), '')
    foreach ($app in $apps) {
        if (!$app.WaitForExit(10000) -or $app.ExitCode) { throw 'Player failed to exit' }
    }
    if (Get-ChildItem -LiteralPath $dir -Filter '*.mp4') { throw 'Movie left behind after disposal' }
} finally {
    foreach ($app in $apps) {
        if (!$app.HasExited) { $app.Kill(); $app.WaitForExit() }
        $app.Dispose()
    }
    foreach ($file in Get-ChildItem -LiteralPath $dir -File) {
        Remove-Item -LiteralPath $file.FullName
    }
    [IO.Directory]::Delete($dir)
}
