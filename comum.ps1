# Funções usadas pelo bloqueio, pelos avisos e pelo instalador.

$script:MarcaInicio = '# >>> MODO ESTUDO'
$script:MarcaFim = '# <<< MODO ESTUDO'
$script:Painel = 'http://localhost:8791/'
# Usada só até a versão 2, para as notificações do Windows. Fica aqui para ser removida.
$script:ChaveNotificacao = 'HKLM:\SOFTWARE\Classes\AppUserModelId\ModoEstudo.App'
$script:ChaveApp = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\ModoEstudo'
$script:Dias = @('domingo', 'segunda', 'terca', 'quarta', 'quinta', 'sexta', 'sabado')

# ---- Idioma. O texto em português é a chave: T 'Voltar' devolve "Back" se o app estiver em inglês.
# Sem tradução em ingles.json, sai o português. {0}, {1}... recebem os valores seguintes.
$script:Idioma = 'pt'
$script:Ingles = $null
$script:ArquivoIngles = "$PSScriptRoot\ingles.json"
function Set-Idioma($Config) { $script:Idioma = $(if ($Config.idioma -ceq 'en') { 'en' } else { 'pt' }) }
function T([string]$Texto) {
    $valores = $args
    if ($script:Idioma -eq 'en') {
        if ($null -eq $script:Ingles) {
            Add-Type -AssemblyName System.Web.Extensions
            $script:Ingles = @{}
            try { $script:Ingles = (New-Object Web.Script.Serialization.JavaScriptSerializer).DeserializeObject([IO.File]::ReadAllText($script:ArquivoIngles, [Text.Encoding]::UTF8)) } catch { }
        }
        if ($script:Ingles.ContainsKey($Texto)) { $Texto = $script:Ingles[$Texto] }
    }
    [regex]::Replace($Texto, '\{(\d)\}', { param($m) [string]$valores[[int]$m.Groups[1].Value] })
}
# Quem já usava o app continua em português até trocar. Instalação nova segue o idioma do Windows.
function Get-IdiomaInicial {
    if (Test-Path $script:ConfigPadrao) { try { return $(if ((Read-Config $script:ConfigPadrao).idioma -ceq 'en') { 'en' } else { 'pt' }) } catch { } }
    if ((Get-UICulture).TwoLetterISOLanguageName -eq 'pt') { 'pt' } else { 'en' }
}
# A configuração de fábrica, já no idioma escolhido.
function Get-ConfigFabrica([string]$Caminho, [string]$Idioma) {
    $c = Read-Config $Caminho
    $c | Add-Member idioma $Idioma -Force
    $antes = $script:Idioma
    $script:Idioma = $Idioma
    foreach ($m in $c.materias.PSObject.Properties) { $m.Value.nome = T $m.Value.nome }
    $script:Idioma = $antes
    $c | ConvertTo-Json -Depth 6
}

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
    $a.Description = T 'Sessões de estudo com bloqueio de distrações'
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
        if ($null -ne $C.idioma -and $C.idioma -cnotin 'pt', 'en') { return T 'Idioma desconhecido.' }
        # O tempo é de quem estuda: qualquer minuto inteiro vale. Quem limita é a sessão, que precisa caber no dia.
        if ($C.minutosFoco -isnot [int] -or $C.minutosFoco -lt 1 -or $C.minutosFoco -gt 1439) { return T 'O foco precisa de pelo menos 1 minuto.' }
        if ($C.minutosPausa -isnot [int] -or $C.minutosPausa -lt 1 -or $C.minutosPausa -gt 1439) { return T 'O intervalo precisa de pelo menos 1 minuto.' }
        if ([int]$C.minutosAviso -lt 1 -or [int]$C.minutosAviso -gt 60) { return T 'O aviso deve ser de 1 a 60 minutos antes.' }

        $x = $C.espectro
        if ($x -and ($x.ativo -isnot [bool] -or $x.canto -notin 'esquerdo', 'direito' -or $x.tamanho -notin 2, 3, 4 -or ($null -ne $x.som -and $x.som -isnot [bool]) -or ($null -ne $x.efeitos -and $x.efeitos -isnot [bool]) -or ($null -ne $x.voz -and ($x.voz -isnot [string] -or $x.voz -notin 'abismo', 'carrasco')))) { return T 'As opções do Espectro são inválidas.' }

        if ($x.volumes) {
            foreach ($v in $x.volumes.PSObject.Properties) {
                if ($v.Name -notin 'geral', 'voz', 'golpe', 'zumbido', 'avanco' -or $v.Value -isnot [int] -or $v.Value -lt 0 -or $v.Value -gt 100) { return T 'Os volumes do Espectro vão de 0 a 100.' }
            }
        }

        $materias = @($C.materias.PSObject.Properties)
        if (-not $materias) { return T 'Cadastre pelo menos uma matéria.' }
        foreach ($m in $materias) {
            if ($m.Name -notmatch '^[a-z0-9-]{1,40}\z') { return T 'Matéria com identificador inválido.' }
            $nome = [string]$m.Value.nome
            if (-not $nome.Trim() -or $nome.Length -gt 60) { return T 'Toda matéria precisa de um nome de até 60 letras.' }
            if ($m.Value.link -and [string]$m.Value.link -notmatch '^https?://\S+\z') { return T 'O link de {0} deve começar com https://' $nome }
        }
        foreach ($d in @($C.agenda.PSObject.Properties)) {
            if ($script:Dias -cnotcontains $d.Name) { return T 'Dia desconhecido: {0}' $d.Name }
            $erro = Test-Sessao $C $d.Value
            if ($erro) { return $erro }
        }
        foreach ($f in $C.folgas) { if ([string]$f -notmatch '^\d{4}-\d\d-\d\d\z') { return T 'Há uma folga com data inválida.' } }

        $v = $C.privacidade
        if ($v -and ($v.navegador -isnot [bool] -or [string]$v.em -notmatch '^\d{4}-\d\d-\d\d\z')) { return T 'A escolha de privacidade é inválida.' }

        $ids = @()
        foreach ($b in $C.bloqueios) {
            if ([string]$b.id -notmatch '^[a-z0-9-]{1,40}\z' -or $ids -contains $b.id) { return T 'Bloqueio com identificador inválido.' }
            $ids += $b.id
            $nome = [string]$b.nome
            if (-not $nome.Trim() -or $nome.Length -gt 60) { return T 'Todo bloqueio precisa de um nome de até 60 letras.' }
            if (-not @($b.programas).Count -and -not @($b.sites).Count) { return T 'Informe um site ou programa em {0}.' $nome }
            foreach ($p in $b.programas) {
                if ([string]$p -notmatch '^[\w .+()-]{1,80}\z') { return T 'Nome de programa inválido em {0}: {1}' $nome $p }
                if ($script:Protegidos -contains $p) { return T '{0} é essencial para o Windows ou para o Modo Estudo e não pode ser bloqueado.' $p }
            }
            foreach ($s in $b.sites) {
                if ([string]$s -notmatch '^(?=.{4,200}\z)([a-z0-9]([a-z0-9-]*[a-z0-9])?\.)+[a-z][a-z0-9-]*[a-z0-9]\z') { return T 'Site inválido em {0}: {1}' $nome $s }
            }
        }
        ''
    } catch { T 'As configurações estão incompletas ou com valores inválidos.' }
}

# Quantos minutos leva uma sessão: o intervalo fica só entre os blocos.
function Get-Duracao($C, [int]$Blocos) { $Blocos * ([int]$C.minutosFoco + [int]$C.minutosPausa) - [int]$C.minutosPausa }

function Test-Sessao($C, $Sessao) {
    $blocos = @($Sessao.blocos)
    if ([string]$Sessao.inicio -notmatch '^([01]\d|2[0-3]):[0-5]\d\z') { return T 'Há um horário de início inválido.' }
    if ($blocos.Count -lt 1 -or $blocos.Count -gt 8) { return T 'Cada sessão deve ter de 1 a 8 blocos.' }
    foreach ($b in $blocos) { if (@($C.materias.PSObject.Properties.Name) -cnotcontains $b) { return T 'Há um bloco sem matéria.' } }
    $minutos = [TimeSpan]::Parse($Sessao.inicio).TotalMinutes + (Get-Duracao $C $blocos.Count)
    if ($minutos -ge 1440) { return T 'A sessão das {0} passaria da meia-noite. Comece antes ou use menos blocos.' $Sessao.inicio }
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
    [pscustomobject]@{ data = $Agora.ToString('yyyy-MM-dd'); cancelada = $false; pausadaDesde = [long]0; pausaAte = [long]0; esperandoDesde = [long]0; atraso = [long]0; liberados = @(); extra = $null; plano = '' }
}

# Existe enquanto o app está encerrado por completo: segura os avisos e o bloqueio.
function Get-Marca([string]$Controle) { Join-Path (Split-Path $Controle) 'encerrado' }

function Read-Controle([string]$Caminho, [datetime]$Agora) {
    if (Test-Path $Caminho) {
        $c = [IO.File]::ReadAllText($Caminho, [Text.Encoding]::UTF8) | ConvertFrom-Json
        if ($c.data -eq $Agora.ToString('yyyy-MM-dd')) {
            if (-not $c.PSObject.Properties['extra']) { $c | Add-Member extra $null }
            if (-not $c.PSObject.Properties['plano']) { $c | Add-Member plano '' }
            if (-not $c.PSObject.Properties['esperandoDesde']) { $c | Add-Member esperandoDesde ([long]0) }
            return $c
        }
    }
    New-Controle $Agora
}

# ---- Regras de fase: só existem aqui. Bloqueio, avisos, Espectro e painel usam o que sai destas funções.

# A sessão de um dia, na hora marcada, dividida em partes de foco e de intervalo.
# $Extra é a sessão criada em "Estudar agora" e substitui a do dia.
function Get-Sessao($Config, [datetime]$Dia, $Extra) {
    $marcada = if ($Extra) { $Extra }
        elseif (@($Config.folgas) -notcontains $Dia.ToString('yyyy-MM-dd')) { $Config.agenda.($script:Dias[[int]$Dia.DayOfWeek]) }
    if (-not $marcada) { return $null }
    $inicio = $Dia.Date + [TimeSpan]::Parse($marcada.inicio)
    $t = $inicio
    $partes = New-Object Collections.ArrayList
    $bloco = 0
    foreach ($id in @($marcada.blocos)) {
        if ($bloco) {
            $ate = $t.AddMinutes([int]$Config.minutosPausa)
            $null = $partes.Add([pscustomobject]@{ Fase = 'pausa'; Bloco = $bloco; Id = $id; De = $t; Ate = $ate })
            $t = $ate
        }
        $ate = $t.AddMinutes([int]$Config.minutosFoco)
        $null = $partes.Add([pscustomobject]@{ Fase = 'foco'; Bloco = $bloco; Id = $id; De = $t; Ate = $ate })
        $t = $ate
        $bloco++
    }
    [pscustomobject]@{ Inicio = $inicio; Fim = $t; Partes = $partes }
}

# O relógio da sessão anda junto com o real, menos o atraso. Numa pausa sua, ou esperando você fechar um app bloqueado,
# ele fica parado em Parado: até Ate, na pausa, ou sem prazo, na espera. Atraso é o que vale quando ele volta a andar.
function Get-Relogio($Controle, [long]$Ms) {
    $r = [pscustomobject]@{ Parado = $null; Ate = $null; Atraso = [long]$Controle.atraso; Agora = [long]0 }
    $desde = [long]$Controle.pausadaDesde
    $ate = [long]$Controle.pausaAte
    $espera = [long]$Controle.esperandoDesde
    if ($desde) {
        if ($Ms -lt $ate) { $r.Parado = $desde - $r.Atraso; $r.Ate = $ate }
        $r.Atraso += $ate - $desde
    }
    elseif ($espera) { $r.Parado = [Math]::Min($Ms, $espera) - $r.Atraso }
    $r.Agora = $(if ($null -ne $r.Parado) { $Ms - $r.Parado } else { $r.Atraso })
    $r
}

# Estado final: a agenda do dia somada às pausas e ao cancelamento pedidos no painel.
function Get-Estado($Config, [datetime]$Agora, $Controle) {
    if (-not $Controle) { $Controle = New-Controle $Agora }
    $relogio = Get-Relogio $Controle (ConvertTo-Ms $Agora)
    $e = Get-EstadoAgenda $Config $Agora.AddMilliseconds(-$relogio.Agora) $Controle.extra
    if ($e.Fase -eq 'fora') { return $e }
    $e.Fim = $e.Fim.AddMilliseconds($relogio.Agora)
    $e.FimFase = $e.FimFase.AddMilliseconds($relogio.Agora)
    if ($Controle.cancelada) { $e.Fase = 'cancelada' }
    elseif ($relogio.Ate) { $e.Fase = 'pausada'; $e.FimFase = $Agora.AddMilliseconds($relogio.Ate - (ConvertTo-Ms $Agora)) }
    $e
}

# Momento da sessão só pela agenda: fora, antes, foco ou pausa.
function Get-EstadoAgenda($Config, [datetime]$Agora, $Extra) {
    $fora = [pscustomobject]@{ Fase = 'fora'; Bloco = -1; Materia = ''; Inicio = $null; Fim = $null; FimFase = $null }
    $s = Get-Sessao $Config $Agora $Extra
    if (-not $s -or $Agora -ge $s.Fim) { return $fora }
    if ($Agora -lt $s.Inicio) {
        # Folga de 1 min para a tarefa agendada que dispara um instante antes.
        if ($Agora -lt $s.Inicio.AddMinutes(-[int]$Config.minutosAviso - 1)) { return $fora }
        return [pscustomobject]@{ Fase = 'antes'; Bloco = 0; Materia = $s.Partes[0].Id; Inicio = $s.Inicio; Fim = $s.Fim; FimFase = $s.Inicio }
    }
    foreach ($p in $s.Partes) {
        if ($Agora -lt $p.Ate) { return [pscustomobject]@{ Fase = $p.Fase; Bloco = $p.Bloco; Materia = $p.Id; Inicio = $s.Inicio; Fim = $s.Fim; FimFase = $p.Ate } }
    }
}

# O que o painel mostra: a sessão de hoje, as duas próximas e o relógio. Com isso ele conta os segundos sozinho, sem saber as regras.
function Get-Momento($Config, [datetime]$Agora, $Controle) {
    $relogio = Get-Relogio $Controle (ConvertTo-Ms $Agora)
    $proximas = New-Object Collections.ArrayList
    for ($i = 0; $i -lt 60 -and $proximas.Count -lt 2; $i++) {
        $s = Get-Sessao $Config $Agora.Date.AddDays($i) $(if (-not $i) { $Controle.extra })
        if ($s -and $s.Inicio -gt $Agora) { $null = $proximas.Add((ConvertTo-Painel $s)) }
    }
    [pscustomobject]@{
        dia = $Agora.ToString('yyyy-MM-dd')
        relogio = [pscustomobject]@{ parado = $relogio.Parado; ate = $relogio.Ate; atraso = $relogio.Atraso }
        hoje = ConvertTo-Painel (Get-Sessao $Config $Agora.AddMilliseconds(-$relogio.Agora) $Controle.extra)
        proximas = [object[]]$proximas.ToArray()
        duracoes = [int[]]@(1..8 | ForEach-Object { Get-Duracao $Config $_ })
    }
}
function ConvertTo-Painel($Sessao) {
    if (-not $Sessao) { return $null }
    [pscustomobject]@{
        chave = $Sessao.Inicio.ToString('yyyy-MM-dd'); inicio = ConvertTo-Ms $Sessao.Inicio; fim = ConvertTo-Ms $Sessao.Fim
        partes = [object[]]@($Sessao.Partes | ForEach-Object { [pscustomobject]@{ fase = $_.Fase; id = $_.Id; de = ConvertTo-Ms $_.De; ate = ConvertTo-Ms $_.Ate } })
    }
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
