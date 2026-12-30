# Local side of a WinRM connection: holds one PSSession open and relays requests to the collector.
$ProgressPreference = 'SilentlyContinue'

function Connect-PCosmos {
    $secret = $env:PCOSMOS_SECRET
    $env:PCOSMOS_SECRET = $null
    try {
        $o = @{ ComputerName = $env:PCOSMOS_HOST; ErrorAction = 'Stop' }
        if ($env:PCOSMOS_PORT) { $o.Port = [int]$env:PCOSMOS_PORT }
        if ($env:PCOSMOS_HTTPS) { $o.UseSSL = $true }
        if ($env:PCOSMOS_USER) {
            $secure = New-Object Security.SecureString
            foreach ($c in "$secret".ToCharArray()) { $secure.AppendChar($c) }
            $o.Credential = New-Object Management.Automation.PSCredential $env:PCOSMOS_USER, $secure
        }
        $o.SessionOption = New-PSSessionOption -OpenTimeout 15000 -OperationTimeout 60000
        $global:PCosmosSession = New-PSSession @o
        Invoke-Command -Session $global:PCosmosSession -ScriptBlock ([scriptblock]::Create($env:PCOSMOS_AGENT)) -ErrorAction Stop
    } catch {
        [Console]::Error.WriteLine("WinRM: $($_.Exception.Message)")
        exit 1
    }
}

function Invoke-PCosmos([string]$line) {
    try {
        Invoke-Command -Session $global:PCosmosSession -ScriptBlock { param($l) Invoke-PCosmos $l } -ArgumentList $line -ErrorAction Stop
    } catch {
        [Console]::Error.WriteLine("WinRM: $($_.Exception.Message)")
        exit 1
    }
}

Connect-PCosmos

