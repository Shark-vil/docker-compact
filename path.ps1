param(
    [Parameter(Mandatory)]
    [ValidateSet('Install', 'Remove', 'Migrate')]
    [string]$Action
)

$ErrorActionPreference = 'Stop'

function Update-PathValue([string]$Value, [string]$Folder, [string]$OldFolder, [string]$Mode) {
    $entries = $Value -split ';'
    if ($Mode -eq 'Remove') {
        return (($entries | Where-Object { $_ -ine $Folder }) -join ';')
    }
    if ($Mode -eq 'Migrate' -and $entries -icontains $OldFolder) {
        if ($entries -icontains $Folder) {
            return (($entries | Where-Object { $_ -ine $OldFolder }) -join ';')
        }
        return (($entries | ForEach-Object { if ($_ -ieq $OldFolder) { $Folder } else { $_ } }) -join ';')
    }
    if ($entries -icontains $Folder) { return $Value }
    if ($Value.Length -eq 0) { return $Folder }
    return "$Value;$Folder"
}

$key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey('Environment')
$changed = $false
try {
    $raw = $key.GetValue('Path', $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
    $kind = [Microsoft.Win32.RegistryValueKind]::ExpandString
    if ($null -ne $raw) {
        $kind = $key.GetValueKind('Path')
        if ($kind -notin 'String', 'ExpandString') { throw 'Unexpected registry type for user PATH.' }
    }
    $oldFolder = Join-Path (Split-Path -Parent $PSScriptRoot) 'compact-docker'
    $updated = Update-PathValue $raw $PSScriptRoot $oldFolder $Action
    if ($updated -cne [string]$raw) {
        $current = $key.GetValue('Path', $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        if ($current -cne $raw) { throw 'User PATH changed during this operation. Run the command again.' }
        $key.SetValue('Path', $updated, $kind)
        $changed = $true
    }
} finally {
    $key.Dispose()
}
if ($changed) {
    Add-Type -Namespace DockerCompact -Name EnvironmentNotice -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("user32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
public static extern System.IntPtr SendMessageTimeout(System.IntPtr window, uint message,
    System.UIntPtr wParam, string area, uint flags, uint timeout, out System.UIntPtr result);
'@
    $noticeResult = [UIntPtr]::Zero
    [void][DockerCompact.EnvironmentNotice]::SendMessageTimeout(
        [IntPtr]0xffff, 0x001a, [UIntPtr]::Zero, 'Environment', 2, 1000, [ref]$noticeResult)
}
Write-Host 'Done. Restart your terminal app to use the updated user PATH.'
