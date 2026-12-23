# Remove as tarefas agendadas, o bloqueio e os arquivos instalados.
# A pasta ModoEstudo do seu usuário fica, caso queira reinstalar.
param([switch]$Elevado)
. "$PSScriptRoot\comum.ps1"
$script:Idioma = Get-IdiomaInicial   # antes de apagar a configuração
if (-not $Elevado) {
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Elevado"
    return
}
$ErrorActionPreference = 'Stop'
try {
    $tarefas = @(Get-ScheduledTask -TaskPath '\ModoEstudo\' -ErrorAction SilentlyContinue)
    if ($tarefas) { $tarefas | Stop-ScheduledTask; $tarefas | Unregister-ScheduledTask -Confirm:$false }
    Stop-Sobras
    $null = Set-SitesBloqueados @() "$env:SystemRoot\System32\drivers\etc\hosts"
    Clear-DnsClientCache
    $destino = "$env:ProgramFiles\ModoEstudo"
    foreach ($x in @($destino, "$env:ProgramData\ModoEstudo", "$env:LOCALAPPDATA\ModoEstudo", $script:ChaveNotificacao, $script:ChaveApp) + @(Get-Atalhos)) {
        if (Test-Path $x) { Remove-Item $x -Recurse -Force }
    }
    Write-Host (T 'Modo Estudo removido e tudo liberado.') -ForegroundColor Green
} catch {
    Write-Host (T 'Não foi possível remover tudo: {0}' $_.Exception.Message) -ForegroundColor Red
}
Read-Host (T 'Pressione Enter para fechar')
