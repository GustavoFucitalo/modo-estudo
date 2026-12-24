# Instala ou atualiza o Modo Estudo. Suas configurações feitas no painel são mantidas.
param([string]$Usuario, [switch]$Elevado)
$ErrorActionPreference = 'Stop'
$destino = "$env:ProgramFiles\ModoEstudo"
$arquivos = 'config.json', 'comum.ps1', 'bloqueio.ps1', 'avisos.ps1', 'celular.ps1', 'painel.html', 'ingles.json', 'catalogo.json', 'ModoEstudo.exe', 'Microsoft.Web.WebView2.Core.dll', 'Microsoft.Web.WebView2.WinForms.dll', 'WebView2Loader.dll', 'icone.ico', 'icone.png', 'Instalar.ps1', 'Desinstalar.ps1', 'Liberar.ps1'

if (Test-Path "$PSScriptRoot\comum.ps1") { . "$PSScriptRoot\comum.ps1"; $idioma = Get-IdiomaInicial; $script:Idioma = $idioma }

if (-not $Elevado) {
    # Guarda uma cópia na pasta do usuário e pede autorização de administrador.
    $casa = "$env:USERPROFILE\ModoEstudo"
    if ($PSScriptRoot -ne $casa) {
        $null = New-Item -ItemType Directory -Force $casa
        foreach ($a in $arquivos) { Copy-Item "$PSScriptRoot\$a" $casa -Force }
    }
    $eu = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$casa\Instalar.ps1`" -Elevado -Usuario `"$eu`""
    Write-Host (T 'Continue na janela de administrador que abriu.')
    return
}

try {
    $problema = Test-Config (Read-Config "$PSScriptRoot\config.json")
    if ($problema) { throw $problema }

    $hosts = "$env:SystemRoot\System32\drivers\etc\hosts"
    Get-ScheduledTask -TaskPath '\ModoEstudo\' -ErrorAction SilentlyContinue | Stop-ScheduledTask
    Stop-Sobras
    $null = Set-SitesBloqueados @() $hosts

    $null = New-Item -ItemType Directory -Force $destino
    foreach ($a in $arquivos) { Copy-Item "$PSScriptRoot\$a" $destino -Force }
    if (-not (Test-Path "$destino\hosts.original")) { Copy-Item $hosts "$destino\hosts.original" }

    # Pasta das configurações e dos comandos do painel, que não pedem administrador.
    $dados = Split-Path $script:ConfigPadrao
    $null = New-Item -ItemType Directory -Force $dados
    # Só você, o Windows e os administradores: outras contas deste PC não leem suas tarefas nem seu histórico.
    $null = icacls $dados /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' "${Usuario}:(OI)(CI)M"
    if ($LASTEXITCODE) { throw (T 'Não consegui liberar a pasta de configurações.') }
    $registro = "$destino\bloqueio.log"
    if (-not (Test-Path $registro)) { [IO.File]::WriteAllText($registro, '') }
    $null = icacls $registro /inheritance:r /grant:r '*S-1-5-18:F' '*S-1-5-32-544:F' "${Usuario}:R"
    if ($LASTEXITCODE) { throw (T 'Não consegui proteger o registro do bloqueio.') }
    $marca = Get-Marca $script:ControlePadrao
    if (Test-Path $marca) { Remove-Item $marca }
    if (-not (Test-Path $script:ConfigPadrao)) { Save-Json (Get-ConfigFabrica "$PSScriptRoot\config.json" $idioma) $script:ConfigPadrao }

    # App do Windows: atalhos e item em Aplicativos instalados.
    if (Test-Path "$destino\janela.cs") { Remove-Item "$destino\janela.cs" }
    $antigo = "$([Environment]::GetFolderPath('Desktop'))\Modo Estudo.url"
    if (Test-Path $antigo) { Remove-Item $antigo }
    foreach ($atalho in Get-Atalhos) { New-Atalho $atalho "$destino\ModoEstudo.exe" }
    if (Test-Path $script:ChaveNotificacao) { Remove-Item $script:ChaveNotificacao -Recurse }
    $null = New-Item $script:ChaveApp -Force
    Set-ItemProperty $script:ChaveApp DisplayName 'Modo Estudo'
    Set-ItemProperty $script:ChaveApp DisplayIcon "$destino\icone.ico"
    Set-ItemProperty $script:ChaveApp InstallLocation $destino
    Set-ItemProperty $script:ChaveApp UninstallString "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$destino\Desinstalar.ps1`""
    Set-ItemProperty $script:ChaveApp NoModify 1 -Type DWord
    Set-ItemProperty $script:ChaveApp NoRepair 1 -Type DWord

    # As duas tarefas ficam sempre no ar. Se alguma cair, o gatilho de 5 em 5 minutos religa.
    $ajustes = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -MultipleInstances IgnoreNew -ExecutionTimeLimit ([TimeSpan]::Zero)
    $religar = New-ScheduledTaskTrigger -Once -At ([datetime]::Today) -RepetitionInterval (New-TimeSpan -Minutes 5)
    $ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    $base = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File'

    $acao = New-ScheduledTaskAction -Execute $ps -Argument "$base `"$destino\bloqueio.ps1`""
    $conta = New-ScheduledTaskPrincipal -UserId 'S-1-5-18' -LogonType ServiceAccount -RunLevel Highest
    $null = Register-ScheduledTask -TaskPath '\ModoEstudo\' -TaskName 'Bloqueio' -Action $acao -Trigger (New-ScheduledTaskTrigger -AtStartup), $religar -Settings $ajustes -Principal $conta -Force

    # conhost --headless roda sem janela: não há o que fechar por engano.
    $acao = New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\conhost.exe" -Argument "--headless $ps $base `"$destino\avisos.ps1`""
    $conta = New-ScheduledTaskPrincipal -UserId $Usuario -LogonType Interactive -RunLevel Limited
    $null = Register-ScheduledTask -TaskPath '\ModoEstudo\' -TaskName 'Avisos' -Action $acao -Trigger (New-ScheduledTaskTrigger -AtLogOn -User $Usuario), $religar -Settings $ajustes -Principal $conta -Force

    Start-ScheduledTask -TaskPath '\ModoEstudo\' -TaskName 'Bloqueio'
    Start-ScheduledTask -TaskPath '\ModoEstudo\' -TaskName 'Avisos'

    # Só diz que instalou depois de conferir que o painel responde.
    $noAr = $false
    foreach ($i in 1..20) {
        Start-Sleep -Seconds 1
        try { $null = Invoke-WebRequest 'http://localhost:8791/controle' -UseBasicParsing -TimeoutSec 3; $noAr = $true; break } catch { }
    }
    if (-not $noAr) { throw (T 'Os arquivos foram instalados, mas o painel não respondeu em http://localhost:8791.') }

    & "$destino\avisos.ps1" -Teste
    Write-Host "`n$(T 'Modo Estudo instalado e no ar.')" -ForegroundColor Green
    Write-Host (T 'Abra o Modo Estudo pela área de trabalho ou pelo menu Iniciar. Horários e bloqueios ficam em Configurações.')
} catch {
    Write-Host "`n$(T 'A instalação não terminou: {0}' $_.Exception.Message)" -ForegroundColor Red
}
Read-Host (T 'Pressione Enter para fechar')
