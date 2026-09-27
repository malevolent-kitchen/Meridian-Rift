param(
    [Parameter(Mandatory)][ValidateSet('Compile', 'Run')][string]$Mode,
    [Parameter(Mandatory)][string]$InputFile,
    [string]$ByondBin = 'C:\Program Files (x86)\BYOND\bin',
    [switch]$Testing,
    [switch]$UnitTests,
    [ValidateRange(1024, 65535)][int]$Port = 48439,
    [int]$TimeoutSeconds = 1200
)

$ErrorActionPreference = 'Stop'
$taskRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$taskInput = (Resolve-Path (Join-Path $taskRoot $InputFile)).Path
if ([IO.Path]::GetDirectoryName($taskInput) -ne $taskRoot) {
    throw 'Use a unique root-local generated input beside tgstation.dme.'
}
$taskBase = [IO.Path]::GetFileNameWithoutExtension($taskInput)
if ($taskBase -notmatch '^apartment-completion-[a-z0-9-]+$') {
    throw 'Only this task-owned basename prefix is accepted.'
}
$taskStamp = [DateTime]::UtcNow.ToString('yyyyMMddTHHmmssfffZ')
$taskEvidence = Join-Path $taskRoot "data/apartment-completion/$taskStamp-$Mode-$taskBase"
New-Item -ItemType Directory -Path $taskEvidence | Out-Null

function Get-SourceFingerprint {
    $taskPaths = @(& git -C $taskRoot ls-files --cached --others --exclude-standard -- '*.dm' '*.dme' '*.dmm' 'dependencies.sh') | Sort-Object -Unique
    $taskRows = foreach ($taskPath in $taskPaths) {
        $taskFullPath = Join-Path $taskRoot $taskPath
        if (Test-Path -LiteralPath $taskFullPath -PathType Leaf) {
            '{0} {1}' -f (Get-FileHash -LiteralPath $taskFullPath -Algorithm SHA256).Hash, $taskPath
        }
    }
    $taskBytes = [Text.Encoding]::UTF8.GetBytes(($taskRows -join "`n"))
    $taskSha = [Security.Cryptography.SHA256]::Create()
    try { return [Convert]::ToHexString($taskSha.ComputeHash($taskBytes)) }
    finally { $taskSha.Dispose() }
}

$taskBefore = Get-SourceFingerprint
$taskArgs = [Collections.Generic.List[string]]::new()
$taskWorkingDirectory = $taskRoot
if ($Mode -eq 'Compile') {
    foreach ($taskExtension in @('.dmb', '.rsc', '.rsc.lk')) {
        if (Test-Path -LiteralPath (Join-Path $taskRoot "$taskBase$taskExtension")) {
            throw "Compile output already exists: $taskBase$taskExtension. Use a new basename."
        }
    }
    $taskExecutable = Join-Path $ByondBin 'dm.exe'
    $taskArgs.Add('-full_paths')
    $taskArgs.Add('-DCBT')
    if ($UnitTests) { $taskArgs.Add('-DCIBUILDING') }
    if ($Testing) { $taskArgs.Add('-DTESTING') }
    $taskArgs.Add([IO.Path]::GetFileName($taskInput))
} else {
    # dd.exe is the installed console daemon; its -help documents these flags and has no saved GUI settings.
    $taskExecutable = Join-Path $ByondBin 'dd.exe'
    if (Get-NetTCPConnection -LocalPort $Port -ErrorAction SilentlyContinue) {
        throw "Test port $Port is occupied; choose a different explicit port."
    }
    $taskTguiPublic = Join-Path $taskRoot 'tgui/public'
    foreach ($taskRequiredBundle in @(
        'tgui.bundle.js', 'tgui.bundle.css',
        'tgui-panel.bundle.js', 'tgui-panel.bundle.css',
        'tgui-lobby.bundle.js', 'tgui-lobby.bundle.css',
        'tgui-say.bundle.js', 'tgui-say.bundle.css'
    )) {
        if (!(Test-Path -LiteralPath (Join-Path $taskTguiPublic $taskRequiredBundle) -PathType Leaf)) {
            throw "Missing generated TGUI asset: $taskRequiredBundle. Build TGUI before the native client trial."
        }
    }
    # Native game paths are relative to cwd. Give each run fresh data/tmp/config state, never inherited saves.
    # Keep legacy native file APIs below MAX_PATH, especially long behavior-tree and adversarial-fixture paths.
    # Evidence stays descriptive; the task-owned runtime has a short unique basename inside this worktree.
    $taskWorkingDirectory = Join-Path $taskRoot "data/ac-$taskStamp"
    New-Item -ItemType Directory -Path $taskWorkingDirectory | Out-Null
    $taskRuntimePaths = @(& git -C $taskRoot ls-files -- 'config' '_maps' 'icons' 'strings' 'html' 'interface/fonts' 'sound/misc/menu' 'sound/misc/escape_menu' 'tgui/public' 'tgui/packages/tgui-lobby/styles/fonts.css' 'tgui/packages/tgui-escape-menu/styles/fonts.css' 'modular_nova' '*.dll' '*.dmm' '*.json' '*.toml')
    foreach ($taskRelative in $taskRuntimePaths) {
        if ($taskRelative -match '\.(dm|dme|md|ts|tsx|scss)$') { continue }
        $taskSource = Join-Path $taskRoot $taskRelative
        if (!(Test-Path -LiteralPath $taskSource -PathType Leaf)) { continue }
        $taskDestination = Join-Path $taskWorkingDirectory $taskRelative
        $null = New-Item -ItemType Directory -Force -Path ([IO.Path]::GetDirectoryName($taskDestination))
        Copy-Item -LiteralPath $taskSource -Destination $taskDestination
    }
    # Generated TGUI bundles are ignored by git, so the tracked-file copy above does not include them.
    Get-ChildItem -LiteralPath $taskTguiPublic -File | Copy-Item -Destination (Join-Path $taskWorkingDirectory 'tgui/public') -Force
    foreach ($taskExtension in @('.dmb', '.rsc')) {
        Copy-Item -LiteralPath (Join-Path $taskRoot "$taskBase$taskExtension") -Destination $taskWorkingDirectory
    }
    Get-ChildItem -LiteralPath $taskRoot -Filter '*.dll' -File | Copy-Item -Destination $taskWorkingDirectory -Force
    # DmTarget's behavior-tree dependency produces runtime JSON outside git; do not rebuild or remove inherited outputs.
    $taskBehaviorTrees = Join-Path $taskRoot 'build/behavior_trees'
    if (!(Test-Path -LiteralPath $taskBehaviorTrees -PathType Container)) {
        throw 'Run the repository BehaviorTreeCompilerTarget before native verification.'
    }
    $null = New-Item -ItemType Directory -Force -Path (Join-Path $taskWorkingDirectory 'build')
    Copy-Item -LiteralPath $taskBehaviorTrees -Destination (Join-Path $taskWorkingDirectory 'build/behavior_trees') -Recurse
    $taskArgs.Add("$taskBase.dmb")
    $taskArgs.Add("$Port")
    foreach ($taskArgument in @('-trusted', '-logself', '-invisible', '-params', "log-directory=$taskBase-$taskStamp")) {
        $taskArgs.Add($taskArgument)
    }
}

function Stop-TaskProcessForStartupModal {
    param(
        [Parameter(Mandatory)][ValidateSet('Compile', 'Run')][string]$Mode,
        [Parameter(Mandatory)]$Process
    )

    if ($Mode -ne 'Compile') { return $null }
    $taskWindowTitle = $Process.MainWindowTitle
    if ($taskWindowTitle -cne 'Browse for Folder') { return $null }

    $Process.Kill()
    $Process.WaitForExit()
    return $taskWindowTitle
}

$taskStartInfo = [Diagnostics.ProcessStartInfo]::new()
$taskStartInfo.FileName = $taskExecutable
$taskStartInfo.WorkingDirectory = $taskWorkingDirectory
$taskStartInfo.UseShellExecute = $false
$taskStartInfo.CreateNoWindow = $true
$taskStartInfo.RedirectStandardOutput = $true
$taskStartInfo.RedirectStandardError = $true
foreach ($taskArgument in $taskArgs) { $taskStartInfo.ArgumentList.Add($taskArgument) }
$taskProcess = [Diagnostics.Process]::new()
$taskProcess.StartInfo = $taskStartInfo
$taskStarted = [DateTime]::UtcNow
if (!$taskProcess.Start()) { throw 'Native process did not start.' }
$null = $taskProcess.Handle
$taskOut = $taskProcess.StandardOutput.ReadToEndAsync()
$taskErr = $taskProcess.StandardError.ReadToEndAsync()
$taskTimedOut = $false
$taskStartupModal = $null
$taskPeakWorkingSet = 0L
Write-Output "Started $Mode PID $($taskProcess.Id); evidence: $taskEvidence"
while (!$taskProcess.WaitForExit(1000)) {
    $taskProcess.Refresh()
    $taskPeakWorkingSet = [Math]::Max($taskPeakWorkingSet, $taskProcess.WorkingSet64)
    if ($Mode -eq 'Compile') {
        $taskStartupModal = Stop-TaskProcessForStartupModal -Mode $Mode -Process $taskProcess
        if ($null -ne $taskStartupModal) { break }
    }
    if (([DateTime]::UtcNow - $taskStarted).TotalSeconds -ge $TimeoutSeconds) {
        $taskTimedOut = $true
        # This retained handle belongs only to the child launched above. Never kill by process name.
        $taskProcess.Kill()
        $taskProcess.WaitForExit()
        break
    }
}
$taskExit = $taskProcess.ExitCode
$taskOutput = $taskOut.GetAwaiter().GetResult()
$taskError = $taskErr.GetAwaiter().GetResult()
[IO.File]::WriteAllText((Join-Path $taskEvidence 'stdout.log'), $taskOutput)
[IO.File]::WriteAllText((Join-Path $taskEvidence 'stderr.log'), $taskError)
$taskAfter = Get-SourceFingerprint
$taskResult = [ordered]@{
    mode = $Mode; input = $taskInput; executable = $taskExecutable
    working_directory = $taskWorkingDirectory
    executable_sha256 = (Get-FileHash -LiteralPath $taskExecutable).Hash
    arguments = $taskArgs.ToArray(); pid = $taskProcess.Id
    started_utc = $taskStarted; elapsed_seconds = ([DateTime]::UtcNow - $taskStarted).TotalSeconds
    native_exit = $taskExit; timed_out = $taskTimedOut; startup_modal = $taskStartupModal
    source_before = $taskBefore; source_after = $taskAfter
    source_unchanged = ($taskBefore -eq $taskAfter)
    sampled_peak_working_set_bytes = $taskPeakWorkingSet
    cpu_seconds = $taskProcess.TotalProcessorTime.TotalSeconds
}
$taskBinary = Join-Path $taskWorkingDirectory "$taskBase.dmb"
$taskResult.binary_present = Test-Path -LiteralPath $taskBinary -PathType Leaf
if ($taskResult.binary_present) { $taskResult.binary_sha256 = (Get-FileHash -LiteralPath $taskBinary).Hash }
$taskResult | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $taskEvidence 'result.json')
$taskProcess.Dispose()
Write-Output $taskOutput
Write-Output $taskError
$taskResult | ConvertTo-Json -Depth 4
if ($taskTimedOut -or $null -ne $taskStartupModal -or $taskExit -ne 0 -or ($Mode -eq 'Compile' -and $taskBefore -ne $taskAfter)) { exit 1 }
if ($Mode -eq 'Compile' -and (!$taskResult.binary_present -or $taskOutput -notmatch '0 errors,')) { exit 1 }
