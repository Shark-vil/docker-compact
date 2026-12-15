$ErrorActionPreference = 'Stop'
$disk = Join-Path $env:LOCALAPPDATA 'Docker\wsl\disk\docker_data.vhdx'
$desktop = (Get-Process -Name 'Docker Desktop' -ErrorAction SilentlyContinue |
    Select-Object -First 1).Path
$restart = $false
$result = 0
$scriptFile = $null

try {
    $before = (Get-Item -LiteralPath $disk).Length
    if ($desktop) {
        & wsl.exe -d docker-desktop -u root -- fstrim -v /mnt/docker-desktop-disk
        if ($LASTEXITCODE -ne 0) { Write-Warning 'TRIM failed. Continuing with offline compaction.' }

        $restart = $true
        & docker desktop stop --timeout 60
        if ($LASTEXITCODE -ne 0) { throw 'Docker Desktop did not stop cleanly.' }
    }

    $running = ((& wsl.exe --list --running --quiet) -join "`n") -replace '\x00', ''
    if ($LASTEXITCODE -ne 0) { throw 'Could not check running WSL distributions.' }
    if (($running -split '\s+') -contains 'docker-desktop') {
        & wsl.exe --terminate docker-desktop
        if ($LASTEXITCODE -ne 0) { throw 'Could not stop the Docker WSL distribution.' }
    }

    $deadline = (Get-Date).AddSeconds(30)
    while ($true) {
        try {
            [IO.File]::Open($disk, 'Open', 'Read', 'None').Dispose()
            break
        } catch [IO.IOException] {
            if ((Get-Date) -ge $deadline) { throw }
            Start-Sleep -Seconds 1
        }
    }
    if (Get-Process -Name 'Docker Desktop', 'com.docker.backend' -ErrorAction SilentlyContinue) {
        throw 'Docker Desktop is still running or restarted.'
    }

    $scriptFile = [IO.Path]::GetTempFileName()
    @(('select vdisk file="{0}"' -f $disk), 'compact vdisk') |
        Set-Content -LiteralPath $scriptFile -Encoding ascii
    Write-Host 'Approve the Windows UAC prompt to run DiskPart.'
    $diskpart = Start-Process -FilePath "$env:SystemRoot\System32\diskpart.exe" -Verb RunAs `
        -ArgumentList ('/s "{0}"' -f $scriptFile) -Wait -PassThru
    if ($diskpart.ExitCode -ne 0) { throw "DiskPart failed (exit code $($diskpart.ExitCode))." }

    $after = (Get-Item -LiteralPath $disk).Length
    Write-Host ('VHDX: {0:F2} -> {1:F2} GiB. Freed {2:F2} GiB.' -f
        ($before / 1GB), ($after / 1GB), (($before - $after) / 1GB))
} catch {
    Write-Warning $_.Exception.Message
    $result = 1
} finally {
    if ($scriptFile) { Remove-Item -LiteralPath $scriptFile -ErrorAction SilentlyContinue }
    if ($restart) {
        try {
            & docker desktop start --timeout 60
            if ($LASTEXITCODE -ne 0) { throw 'Docker Desktop did not become ready.' }
            & docker ps
            if ($LASTEXITCODE -ne 0) { throw 'Could not verify running containers.' }
        } catch {
            Write-Warning $_.Exception.Message
            $result = 1
        }
    }
}
exit $result
