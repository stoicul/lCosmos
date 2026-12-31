/// The collector that runs on a Windows server while a connection is open.
/// It must end with an empty line, or PowerShell keeps waiting for the rest of the last function.
/// This is a copy of `windows/src-tauri/src/agent.ps1`, so the app stays a single file. A test keeps the two the same.
enum AgentScript {
    static let source = #"""
    # pCosmos collector. Runs on the remote Windows machine for as long as the connection is open.
    # It is sent over the connection and held in memory: nothing is written to disk or installed.
    # Works with Windows PowerShell 4 and later.
    $ProgressPreference = 'SilentlyContinue'
    $PCosmosEpoch = New-Object DateTime 1970, 1, 1, 0, 0, 0, ([DateTimeKind]::Utc)

    function ConvertTo-PCosmosUnix($date) {
        if ($null -eq $date) { return 0 }
        [int64][Math]::Floor(($date.ToUniversalTime() - $PCosmosEpoch).TotalSeconds)
    }

    # Compact JSON in plain ASCII, so the console code page of the server does not matter.
    function ConvertTo-PCosmosJson($value) {
        $json = ConvertTo-Json -InputObject $value -Compress -Depth 5
        [regex]::Replace($json, '[^\x20-\x7e]', { param($m) '\u{0:x4}' -f [int][char]$m.Value })
    }

    function Get-PCosmosHost {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $admin = (New-Object Security.Principal.WindowsPrincipal $id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
        @{
            hostname = [string]$env:COMPUTERNAME
            os       = ([string]$os.Caption) -replace '^Microsoft ', ''
            cores    = [Environment]::ProcessorCount
            boot     = ConvertTo-PCosmosUnix $os.LastBootUpTime
            elevated = [bool]$admin
        }
    }

    function Get-PCosmosScan {
        $mem = Get-CimInstance Win32_OperatingSystem -Property TotalVisibleMemorySize, FreePhysicalMemory -ErrorAction Stop
        $query = 'SELECT ProcessId, ParentProcessId, Name, CommandLine, ExecutablePath, KernelModeTime, UserModeTime, WorkingSetSize, CreationDate FROM Win32_Process'
        $all = @(Get-CimInstance -Query $query -ErrorAction Stop)
        $now = [DateTime]::UtcNow.Ticks
        $idle = 0
        $rows = New-Object System.Collections.ArrayList
        foreach ($p in $all) {
            $time = [uint64]$p.KernelModeTime + [uint64]$p.UserModeTime
            if ($p.ProcessId -eq 0) { $idle = $time; continue }
            if ($p.ProcessId -eq $PID) { continue }
            [void]$rows.Add(@([uint32]$p.ProcessId, [uint32]$p.ParentProcessId, [string]$p.Name, [string]$p.CommandLine, [string]$p.ExecutablePath, $time, [uint64]$p.WorkingSetSize, (ConvertTo-PCosmosUnix $p.CreationDate)))
        }
        @{
            ticks    = $now
            idle     = $idle
            total_kb = [uint64]$mem.TotalVisibleMemorySize
            free_kb  = [uint64]$mem.FreePhysicalMemory
            procs    = $rows
            netstat  = [string]::Join("`n", @(& "$env:SystemRoot\System32\NETSTAT.EXE" -ano))
        }
    }

    function Stop-PCosmosProcess([uint32]$target, [int64]$start, [string]$mode) {
        $p = Get-CimInstance -Query "SELECT CreationDate FROM Win32_Process WHERE ProcessId = $target" -ErrorAction Stop
        if ($null -eq $p) { throw "PID $target has already exited." }
        if ($start -gt 0 -and [Math]::Abs((ConvertTo-PCosmosUnix $p.CreationDate) - $start) -gt 1) {
            throw "PID $target now belongs to a different process, so it was left alone."
        }
        $flags = @('/PID', "$target")
        if ($mode -ne 'graceful') { $flags = @('/F') + $flags }
        if ($mode -eq 'tree') { $flags = @('/T') + $flags }
        $ErrorActionPreference = 'Continue'
        $text = (& "$env:SystemRoot\System32\taskkill.exe" @flags 2>&1 | ForEach-Object { "$_" }) -join ' '
        @{ code = $LASTEXITCODE; text = $text }
    }

    function Invoke-PCosmos([string]$line) {
        $req = ConvertFrom-Json $line
        try {
            $data = switch ($req.op) {
                'hello' { Get-PCosmosHost }
                'scan'  { Get-PCosmosScan }
                'kill'  { Stop-PCosmosProcess $req.pid $req.start $req.mode }
                default { throw "Unknown request: $($req.op)" }
            }
            $reply = @{ id = $req.id; data = $data }
        } catch {
            $reply = @{ id = $req.id; error = "$($_.Exception.Message)" }
        }
        '@@PCOSMOS@@' + (ConvertTo-PCosmosJson $reply)
    }


    """#
}
