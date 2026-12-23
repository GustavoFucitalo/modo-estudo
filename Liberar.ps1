# Reserva, para quando o painel não responder: cancela a sessão de hoje e libera tudo.
param([switch]$Elevado)
. "$PSScriptRoot\comum.ps1"
$script:Idioma = Get-IdiomaInicial
if (-not $Elevado) {
    if ((Read-Host (T 'Você vai encerrar a sessão de hoje. Tem certeza? (S/N)')) -notin 'S', 'Y') { Write-Host (T 'Nada mudou. Volte ao foco.'); return }
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Elevado"
    return
}
Stop-ScheduledTask -TaskPath '\ModoEstudo\' -TaskName 'Bloqueio'
$controle = Read-Controle $script:ControlePadrao (Get-Date)
$controle.cancelada = $true
Save-Json $controle $script:ControlePadrao
$null = Set-SitesBloqueados @() "$env:SystemRoot\System32\drivers\etc\hosts"
Clear-DnsClientCache
Start-ScheduledTask -TaskPath '\ModoEstudo\' -TaskName 'Bloqueio'
Write-Host (T 'Tudo liberado. A próxima sessão continua agendada.')
Start-Sleep -Seconds 3
