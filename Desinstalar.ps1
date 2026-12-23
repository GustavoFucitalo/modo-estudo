# Remove as tarefas agendadas, o bloqueio e os arquivos instalados.
# A pasta ModoEstudo do seu usuário fica, caso queira reinstalar.
param([switch]$Elevado)
if (-not $Elevado) {
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Elevado"
    return
}
$ErrorActionPreference = 'Stop'
try {
    . "$PSScriptRoot\comum.ps1"
    $tarefas = @(Get-ScheduledTask -TaskPath '\ModoEstudo\' -ErrorAction SilentlyContinue)
    if ($tarefas) { $tarefas | Stop-ScheduledTask; $tarefas | Unregister-ScheduledTask -Confirm:$false }
    Stop-Sobras
    $null = Set-SitesBloqueados @() "$env:SystemRoot\System32\drivers\etc\hosts"
    Clear-DnsClientCache
    $destino = "$env:ProgramFiles\ModoEstudo"
    foreach ($x in @($destino, "$env:ProgramData\ModoEstudo", "$env:LOCALAPPDATA\ModoEstudo", $script:ChaveNotificacao, $script:ChaveApp) + @(Get-Atalhos)) {
        if (Test-Path $x) { Remove-Item $x -Recurse -Force }
    }
    Write-Host 'Modo Estudo removido e tudo liberado.' -ForegroundColor Green
} catch {
    Write-Host "Não foi possível remover tudo: $($_.Exception.Message)" -ForegroundColor Red
}
Read-Host 'Pressione Enter para fechar'
