# Funções usadas pelo bloqueio, pelos avisos e pelo instalador.

$script:MarcaInicio = '# >>> MODO ESTUDO'
$script:MarcaFim = '# <<< MODO ESTUDO'
$script:Painel = 'http://localhost:8791/'
# Usada só até a versão 2, para as notificações do Windows. Fica aqui para ser removida.
$script:ChaveNotificacao = 'HKLM:\SOFTWARE\Classes\AppUserModelId\ModoEstudo.App'
$script:ChaveApp = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\ModoEstudo'
$script:Dias = @('domingo', 'segunda', 'terca', 'quarta', 'quinta', 'sexta', 'sabado')

function Read-Config([string]$Caminho) {
    [IO.File]::ReadAllText($Caminho, [Text.Encoding]::UTF8) | ConvertFrom-Json
}

# Os comandos do painel ficam em controle.json e valem só para o dia em que foram dados.
$script:ControlePadrao = "$env:ProgramData\ModoEstudo\controle.json"
$script:ConfigPadrao = "$env:ProgramData\ModoEstudo\config.json"
$script:DadosPadrao = "$env:ProgramData\ModoEstudo\dados.json"


function Get-Atalhos {
    "$([Environment]::GetFolderPath('Desktop'))\Modo Estudo.lnk"
    "$([Environment]::GetFolderPath('CommonPrograms'))\Modo Estudo.lnk"
}

function New-Atalho([string]$Caminho, [string]$Programa) {
    $a = (New-Object -ComObject WScript.Shell).CreateShortcut($Caminho)
    $a.TargetPath = $Programa
    $a.WorkingDirectory = Split-Path $Programa
    $a.Description = 'Sessões de estudo com bloqueio de distrações'
    $a.Save()
}

# Muda sempre que o arquivo é salvo.
function Get-Versao([string]$Caminho) {
    if (Test-Path $Caminho) { [string](Get-Item $Caminho).LastWriteTimeUtc.Ticks }
}

# Encerra o que tiver sobrado das tarefas instaladas (só os scripts da pasta de instalação).
function Stop-Sobras {
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
        Where-Object { $_.CommandLine -like "*$env:ProgramFiles\ModoEstudo\avisos.ps1*" -or $_.CommandLine -like "*$env:ProgramFiles\ModoEstudo\bloqueio.ps1*" } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    # A janela aberta também precisa sair, senão o programa não pode ser trocado.
    $janelas = @(Get-Process ModoEstudo -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq "$env:ProgramFiles\ModoEstudo\ModoEstudo.exe" })
    if ($janelas) { $janelas | Stop-Process -Force; $janelas | Wait-Process -Timeout 10 -ErrorAction SilentlyContinue }
}

function Save-Json($Objeto, [string]$Caminho) {
    $texto = if ($Objeto -is [string]) { $Objeto } else { $Objeto | ConvertTo-Json -Depth 6 }
    [IO.File]::WriteAllText("$Caminho.tmp", $texto, (New-Object Text.UTF8Encoding $false))
    Move-Item "$Caminho.tmp" $Caminho -Force
}

# Nunca podem ser bloqueados: partes do Windows, a proteção contra vírus e os recursos de acessibilidade.
$script:Protegidos = @('system', 'idle', 'registry', 'smss', 'csrss', 'wininit', 'winlogon', 'services', 'lsass', 'svchost', 'dwm', 'fontdrvhost', 'logonui', 'userinit', 'sihost', 'taskhostw', 'explorer', 'conhost', 'powershell', 'ModoEstudo', 'msedgewebview2',
    'consent', 'ctfmon', 'ApplicationFrameHost', 'ShellExperienceHost', 'StartMenuExperienceHost', 'SearchHost', 'TextInputHost', 'RuntimeBroker', 'dllhost', 'audiodg', 'spoolsv', 'WmiPrvSE', 'SystemSettings', 'Taskmgr',
    'MsMpEng', 'NisSrv', 'SecurityHealthService', 'SecurityHealthSystray', 'SecHealthUI', 'Narrator', 'Magnify', 'osk', 'nvda', 'jfw')

# Devolve o primeiro problema encontrado, ou vazio. O bloqueio roda como SYSTEM e lê um
# arquivo que o usuário pode editar, então nada passa daqui sem ser conferido.
function Test-Config($C) {
    try {
        if ([int]$C.minutosFoco -lt 5 -or [int]$C.minutosFoco -gt 180) { return 'O foco deve ter de 5 a 180 minutos.' }
        if ([int]$C.minutosPausa -lt 1 -or [int]$C.minutosPausa -gt 60) { return 'O intervalo deve ter de 1 a 60 minutos.' }
        if ([int]$C.minutosAviso -lt 1 -or [int]$C.minutosAviso -gt 60) { return 'O aviso deve ser de 1 a 60 minutos antes.' }

        $x = $C.espectro
        if ($x -and ($x.ativo -isnot [bool] -or $x.canto -notin 'esquerdo', 'direito' -or $x.tamanho -notin 2, 3, 4 -or ($null -ne $x.som -and $x.som -isnot [bool]) -or ($null -ne $x.efeitos -and $x.efeitos -isnot [bool]) -or ($null -ne $x.voz -and ($x.voz -isnot [string] -or $x.voz -notin 'abismo', 'carrasco')))) { return 'As opções do Espectro são inválidas.' }

        if ($x.volumes) {
            foreach ($v in $x.volumes.PSObject.Properties) {
                if ($v.Name -notin 'geral', 'voz', 'golpe', 'zumbido', 'avanco' -or $v.Value -isnot [int] -or $v.Value -lt 0 -or $v.Value -gt 100) { return 'Os volumes do Espectro vão de 0 a 100.' }
            }
        }

        $materias = @($C.materias.PSObject.Properties)
        if (-not $materias) { return 'Cadastre pelo menos uma matéria.' }
        foreach ($m in $materias) {
            if ($m.Name -notmatch '^[a-z0-9-]{1,40}\z') { return 'Matéria com identificador inválido.' }
            $nome = [string]$m.Value.nome
            if (-not $nome.Trim() -or $nome.Length -gt 60) { return 'Toda matéria precisa de um nome de até 60 letras.' }
            if ($m.Value.link -and [string]$m.Value.link -notmatch '^https?://\S+\z') { return "O link de $nome deve começar com https://" }
        }
        foreach ($d in @($C.agenda.PSObject.Properties)) {
            if ($script:Dias -cnotcontains $d.Name) { return "Dia desconhecido: $($d.Name)" }
            $erro = Test-Sessao $C $d.Value
            if ($erro) { return $erro }
        }
        foreach ($f in $C.folgas) { if ([string]$f -notmatch '^\d{4}-\d\d-\d\d\z') { return 'Há uma folga com data inválida.' } }

        $v = $C.privacidade
        if ($v -and ($v.navegador -isnot [bool] -or [string]$v.em -notmatch '^\d{4}-\d\d-\d\d\z')) { return 'A escolha de privacidade é inválida.' }

        $ids = @()
        foreach ($b in $C.bloqueios) {
            if ([string]$b.id -notmatch '^[a-z0-9-]{1,40}\z' -or $ids -contains $b.id) { return 'Bloqueio com identificador inválido.' }
            $ids += $b.id
            $nome = [string]$b.nome
            if (-not $nome.Trim() -or $nome.Length -gt 60) { return 'Todo bloqueio precisa de um nome de até 60 letras.' }
            if (-not @($b.programas).Count -and -not @($b.sites).Count) { return "Informe um site ou programa em $nome." }
            foreach ($p in $b.programas) {
                if ([string]$p -notmatch '^[\w .+()-]{1,80}\z') { return "Nome de programa inválido em ${nome}: $p" }
                if ($script:Protegidos -contains $p) { return "$p é essencial para o Windows ou para o Modo Estudo e não pode ser bloqueado." }
            }
            foreach ($s in $b.sites) {
                if ([string]$s -notmatch '^(?=.{4,200}\z)([a-z0-9]([a-z0-9-]*[a-z0-9])?\.)+[a-z][a-z0-9-]*[a-z0-9]\z') { return "Site inválido em ${nome}: $s" }
            }
        }
        ''
    } catch { 'As configurações estão incompletas ou com valores inválidos.' }
}

function Test-Sessao($C, $Sessao) {
    $blocos = @($Sessao.blocos)
    if ([string]$Sessao.inicio -notmatch '^([01]\d|2[0-3]):[0-5]\d\z') { return 'Há um horário de início inválido.' }
    if ($blocos.Count -lt 1 -or $blocos.Count -gt 8) { return 'Cada sessão deve ter de 1 a 8 blocos.' }
    foreach ($b in $blocos) { if (@($C.materias.PSObject.Properties.Name) -cnotcontains $b) { return 'Há um bloco sem matéria.' } }
    $minutos = [TimeSpan]::Parse($Sessao.inicio).TotalMinutes + $blocos.Count * ([int]$C.minutosFoco + [int]$C.minutosPausa) - [int]$C.minutosPausa
    if ($minutos -ge 1440) { return "A sessão das $($Sessao.inicio) passaria da meia-noite. Comece antes ou use menos blocos." }
    ''
}

# Um gatilho por dia de estudo, no horário do aviso, para tirar o PC da suspensão.
function New-GatilhosAcordar($Config) {
    foreach ($d in @($Config.agenda.PSObject.Properties)) {
        $minutos = [Math]::Max(0, [TimeSpan]::Parse($d.Value.inicio).TotalMinutes - [int]$Config.minutosAviso)
        New-ScheduledTaskTrigger -Weekly -DaysOfWeek ([DayOfWeek]$script:Dias.IndexOf($d.Name)) -At ([datetime]::Today.AddMinutes($minutos))
    }
}

function ConvertTo-Ms([datetime]$Data) { ([DateTimeOffset]$Data).ToUnixTimeMilliseconds() }

function New-Controle([datetime]$Agora) {
    [pscustomobject]@{ data = $Agora.ToString('yyyy-MM-dd'); cancelada = $false; pausadaDesde = [long]0; pausaAte = [long]0; atraso = [long]0; liberados = @(); extra = $null; plano = '' }
}

function Read-Controle([string]$Caminho, [datetime]$Agora) {
    if (Test-Path $Caminho) {
        $c = [IO.File]::ReadAllText($Caminho, [Text.Encoding]::UTF8) | ConvertFrom-Json
        if ($c.data -eq $Agora.ToString('yyyy-MM-dd')) {
            if (-not $c.PSObject.Properties['extra']) { $c | Add-Member extra $null }
            if (-not $c.PSObject.Properties['plano']) { $c | Add-Member plano '' }
            return $c
        }
    }
    New-Controle $Agora
}

# Estado final: a agenda do dia somada às pausas e ao cancelamento pedidos no painel.
function Get-Estado($Config, [datetime]$Agora, $Controle) {
    if (-not $Controle) { $Controle = New-Controle $Agora }
    $ms = ConvertTo-Ms $Agora
    $atraso = [long]$Controle.atraso
    $desde = [long]$Controle.pausadaDesde
    $ate = [long]$Controle.pausaAte
    if ($desde) { $atraso += [Math]::Min($ms, $ate) - $desde }

    $e = Get-EstadoAgenda $Config $Agora.AddMilliseconds(-$atraso) $Controle.extra
    if ($e.Fase -eq 'fora') { return $e }
    $e.Fim = $e.Fim.AddMilliseconds($atraso)
    $e.FimFase = $e.FimFase.AddMilliseconds($atraso)
    if ($Controle.cancelada) { $e.Fase = 'cancelada' }
    elseif ($desde -and $ms -lt $ate) { $e.Fase = 'pausada'; $e.FimFase = $Agora.AddMilliseconds($ate - $ms) }
    $e
}

# Momento da sessão só pela agenda: fora, antes, foco ou pausa.
# $Extra é a sessão criada em "Estudar agora" e substitui a do dia.
function Get-EstadoAgenda($Config, [datetime]$Agora, $Extra) {
    $fora = [pscustomobject]@{ Fase = 'fora'; Bloco = -1; Materia = ''; Inicio = $null; Fim = $null; FimFase = $null }
    $dia = if ($Extra) { $Extra }
        elseif (@($Config.folgas) -notcontains $Agora.ToString('yyyy-MM-dd')) { $Config.agenda.($script:Dias[[int]$Agora.DayOfWeek]) }
    if (-not $dia) { return $fora }

    $blocos = @($dia.blocos)
    $foco = [int]$Config.minutosFoco
    $ciclo = $foco + [int]$Config.minutosPausa
    $inicio = $Agora.Date + [TimeSpan]::Parse($dia.inicio)
    $fim = $inicio.AddMinutes($blocos.Count * $ciclo - [int]$Config.minutosPausa)

    if ($Agora -ge $fim) { return $fora }
    if ($Agora -lt $inicio) {
        # Folga de 1 min para a tarefa agendada que dispara um instante antes.
        if ($Agora -lt $inicio.AddMinutes(-[int]$Config.minutosAviso - 1)) { return $fora }
        return [pscustomobject]@{ Fase = 'antes'; Bloco = 0; Materia = $blocos[0]; Inicio = $inicio; Fim = $fim; FimFase = $inicio }
    }

    $indice = [int][Math]::Floor(($Agora - $inicio).TotalMinutes / $ciclo)
    $inicioBloco = $inicio.AddMinutes($indice * $ciclo)
    if ($Agora -lt $inicioBloco.AddMinutes($foco)) {
        return [pscustomobject]@{ Fase = 'foco'; Bloco = $indice; Materia = $blocos[$indice]; Inicio = $inicio; Fim = $fim; FimFase = $inicioBloco.AddMinutes($foco) }
    }
    [pscustomobject]@{ Fase = 'pausa'; Bloco = $indice + 1; Materia = $blocos[$indice + 1]; Inicio = $inicio; Fim = $fim; FimFase = $inicioBloco.AddMinutes($ciclo) }
}

# Troca só o trecho do Modo Estudo no hosts. Latin1 mantém os outros bytes iguais.
function Set-SitesBloqueados([string[]]$Sites, [string]$HostsPath) {
    $latin1 = [Text.Encoding]::GetEncoding(28591)
    $atual = $latin1.GetString([IO.File]::ReadAllBytes($HostsPath))
    $padrao = '(?s)(\r?\n)?' + [regex]::Escape($script:MarcaInicio) + '.*?' + [regex]::Escape($script:MarcaFim) + '\r?\n?'
    $novo = [regex]::Replace($atual, $padrao, '')

    if ($Sites) {
        $linhas = @($script:MarcaInicio)
        foreach ($site in $Sites) { $linhas += "0.0.0.0 $site"; $linhas += ":: $site" }
        $linhas += $script:MarcaFim
        $novo += "`r`n" + ($linhas -join "`r`n") + "`r`n"
    }
    if ($novo -cne $atual) {
        [IO.File]::WriteAllBytes($HostsPath, $latin1.GetBytes($novo))
        return $true
    }
    $false
}
