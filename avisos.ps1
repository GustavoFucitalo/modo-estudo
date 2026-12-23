# Roda na sua conta desde o login: notificações, painel e os comandos dados nele.
param([switch]$Teste, [int]$Porta = 8791, [string]$ControlePath, [string]$ConfigPath, [string]$DadosPath, [switch]$Silencioso)
. "$PSScriptRoot\comum.ps1"
if (-not $DadosPath) { $DadosPath = $script:DadosPadrao }
if (-not $ConfigPath) { $ConfigPath = $script:ConfigPadrao }
try {
    $config = Read-Config $ConfigPath
    if (Test-Config $config) { throw 'inválida' }
} catch {
    # Arquivo ausente ou estragado: volta para as configurações de fábrica.
    $ConfigFabrica = [IO.File]::ReadAllText("$PSScriptRoot\config.json", [Text.Encoding]::UTF8)
    $config = $ConfigFabrica | ConvertFrom-Json
    if (-not $Teste) { Save-Json $ConfigFabrica $ConfigPath }
}
# Logo depois de um comando seu, o app não notifica nem abre: você já está nele.
$quietoAte = [datetime]::MinValue
if (-not $ControlePath) { $ControlePath = $script:ControlePadrao }

# Aviso no centro da tela. O insistente espera você clicar em "Entendi"; com -Plano, pergunta o que você quer terminar.
function Show-Aviso([string]$Titulo, [string]$Texto, [switch]$Insistente, [switch]$Plano) {
    if ($Silencioso) { return }
    $opcoes = @('--aviso') + @($Titulo, $Texto | ForEach-Object { [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($_)) })
    if ($Insistente) { $opcoes += '--insistente' }
    if ($Plano) { $opcoes += '--plano', $Porta }
    Start-Process "$PSScriptRoot\ModoEstudo.exe" -ArgumentList $opcoes
}

# Nome da matéria e, se houver, o ponto em que você parou nela.
function Get-Retomada([string]$Id) {
    $texto = "$($config.materias.$Id.nome)."
    try {
        $onde = ([IO.File]::ReadAllText($DadosPath, [Text.Encoding]::UTF8) | ConvertFrom-Json).paradas.$Id.texto
        if ($onde) { $texto += " Você parou em: $onde." }
    } catch { }
    $texto
}

function Get-Plano($Texto) {
    $limpo = ([string]$Texto -replace '\s+', ' ').Trim()
    $limpo.Substring(0, [Math]::Min(120, $limpo.Length))
}

# O próprio programa cuida de não abrir duas janelas.
function Open-Painel([switch]$Expandido) {
    if ($Silencioso) { return }
    $programa = "$PSScriptRoot\ModoEstudo.exe"
    if ($Expandido) { Start-Process $programa -ArgumentList '--sessao' } else { Start-Process $programa }
}

# Horário da última vez que o bloqueio fechou um programa, segundo o registro dele.
$registro = "$PSScriptRoot\bloqueio.log"
$registroVisto = $null
$ultimoFechado = ''
function Get-UltimoFechado {
    $versao = Get-Versao $registro
    if ($versao -and $versao -ne $script:registroVisto) {
        $script:registroVisto = $versao
        $linha = @(Get-Content $registro -Tail 12 -Encoding UTF8 | Where-Object { $_ -like '*  Fechado: *' })[-1]
        if ($linha) { $script:ultimoFechado = $linha.Substring(0, 19) }
    }
    $script:ultimoFechado
}

# O que o Espectro precisa saber: o momento, onde ficar e o que está bloqueado agora.
$vitoriaAte = [datetime]::MinValue
function Get-Espectro {
    $agora = Get-Date
    $c = Read-Controle $ControlePath $agora
    $fase = (Get-Estado $config $agora $c).Fase
    $x = $config.espectro
    $pose = switch ($fase) { 'antes' { 'atento' } 'pausada' { 'atento' } 'foco' { 'paz' } 'pausa' { 'intervalo' } default { if ($agora -lt $vitoriaAte -or ($fase -eq 'fora' -and $anterior -match '^(foco|pausa-)')) { 'vitoria' } else { '' } } }
    # Desligado nas configurações, ele fica invisível, mas ainda tira você dos sites bloqueados.
    if ($x -and -not $x.ativo) { $pose = if ($fase -in 'foco', 'pausa') { 'oculto' } else { '' } }
    # Sem a sua permissão, ele não olha o endereço nem o título das abas: só os programas.
    $navega = [bool]$config.privacidade.navegador
    $ativos = @(if ($fase -eq 'foco') { $config.bloqueios | Where-Object { @($c.liberados) -notcontains $_.id } })
    $programas = @($ativos | ForEach-Object { $_.programas } | Select-Object -Unique)
    $sites = @(@(if ($navega) { $ativos }) | ForEach-Object { $_.sites } | ForEach-Object { $_ -replace '^www\.', '' } | Select-Object -Unique)
    $proibidos = @($config.bloqueios | Where-Object { $navega -and $_.sites -and $fase -in 'foco', 'pausa' -and @($c.liberados) -notcontains $_.id -and -not ($fase -eq 'pausa' -and $_.liberadoNaPausa) } | ForEach-Object {
        @{ nome = [string]$_.nome; programas = @(); sites = @($_.sites | ForEach-Object { $_ -replace '^www\.', '' } | Select-Object -Unique) }
    })
    # Da lista, o que você desbloqueou e pode usar agora. O que tem folga no intervalo não conta nele.
    $livres = @($config.bloqueios | Where-Object { $fase -eq 'pausada' -or ($fase -in 'foco', 'pausa' -and @($c.liberados) -contains $_.id -and -not ($fase -eq 'pausa' -and $_.liberadoNaPausa)) } | ForEach-Object {
        @{ nome = [string]$_.nome; programas = @($_.programas); sites = @(@(if ($navega) { $_.sites }) | ForEach-Object { $_ -replace '^www\.', '' } | Select-Object -Unique) }
    })
    $volumes = @{ geral = 100; voz = 100; golpe = 100; zumbido = 50; avanco = 100 }
    if ($x.volumes) { foreach ($v in $x.volumes.PSObject.Properties) { $volumes[$v.Name] = $v.Value } }
    [pscustomobject]@{ pose = [string]$pose; navegador = $navega; livres = $livres; proibidos = $proibidos; canto = $(if ($x) { $x.canto } else { 'direito' }); tamanho = $(if ($x) { $x.tamanho } else { 3 }); ataque = [string](Get-UltimoFechado); sites = $sites; programas = $programas; som = (-not $x -or $x.som -ne $false); efeitos = (-not $x -or ($x.som -ne $false -and $x.efeitos -ne $false)); volumes = $volumes; voz = $(if ($x.voz) { $x.voz } else { 'abismo' }) }
}

# Abre o Espectro quando há o que mostrar. Ele sai sozinho.
$espectro = $null
$espectroEm = [datetime]::MinValue
function Open-Espectro {
    if ($Silencioso -or ((Get-Date) - $script:espectroEm).TotalSeconds -lt 5) { return }
    if ($script:espectro -and -not $script:espectro.HasExited) { return }
    $script:espectroEm = Get-Date
    if ((Get-Espectro).pose) { $script:espectro = Start-Process "$PSScriptRoot\ModoEstudo.exe" -ArgumentList '--espectro', $Porta -PassThru }
}

if ($Teste) {
    Show-Aviso 'Tudo pronto' 'Os avisos do Modo Estudo vão aparecer aqui.'
    return
}

# Aplica um comando do painel. Devolve o motivo se ele não puder ser aplicado.
function Invoke-Acao($Pedido) {
    $agora = Get-Date
    $ms = ConvertTo-Ms $agora
    $c = Read-Controle $ControlePath $agora
    # O plano não mexe na sessão, então não silencia os avisos.
    if ($Pedido.acao -eq 'planejar') { $c.plano = Get-Plano $Pedido.plano; Save-Json $c $ControlePath; return '' }
    # Efeitos são o golpe, o zumbido e o avanço. Sem eles, a voz continua: usar esta chave também desfaz o mudo total.
    if ($Pedido.acao -eq 'efeitos') {
        if ($Pedido.ligado -isnot [bool]) { return 'Diga se os efeitos ficam ligados ou desligados.' }
        if (-not $config.espectro) { return 'Abra as configurações do Espectro e salve uma vez.' }
        $config.espectro | Add-Member efeitos $Pedido.ligado -Force
        $config.espectro | Add-Member som $true -Force
        Save-Json $config $ConfigPath
        return ''
    }
    $fase = (Get-Estado $config $agora $c).Fase

    # Soma ao atraso a pausa que terminou ou que este comando está encerrando.
    if ([long]$c.pausadaDesde -and ($Pedido.acao -in 'retomar', 'cancelar' -or $ms -ge [long]$c.pausaAte)) {
        $c.atraso = [long]$c.atraso + [Math]::Min($ms, [long]$c.pausaAte) - [long]$c.pausadaDesde
        $c.pausadaDesde = [long]0
        $c.pausaAte = [long]0
    }
    switch ($Pedido.acao) {
        'pausar' {
            if ($fase -notin 'foco', 'pausa' -or $Pedido.minutos -notin 5, 15, 30, 60) { return 'Só dá para pausar durante a sessão.' }
            $c.pausadaDesde = $ms
            $c.pausaAte = $ms + [long]$Pedido.minutos * 60000
        }
        'retomar' { }
        'cancelar' { $c.cancelada = $true }
        'reativar' { $c.cancelada = $false }
        { $_ -in 'desbloquear', 'bloquear' } {
            if (@($config.bloqueios.id) -notcontains $Pedido.item) { return 'Esse bloqueio não existe mais.' }
            $lista = @($c.liberados | Where-Object { $_ -and $_ -ne $Pedido.item })
            if ($Pedido.acao -eq 'desbloquear') { $lista += [string]$Pedido.item }
            $c.liberados = $lista
        }
        'iniciar' {
            if ($fase -notin 'fora', 'antes', 'cancelada') { return 'Já existe uma sessão em andamento.' }
            $extra = [pscustomobject]@{ inicio = $agora.ToString('HH:mm'); blocos = @($Pedido.blocos | ForEach-Object { [string]$_ }) }
            $erro = Test-Sessao $config $extra
            if ($erro) { return $erro }
            # O desbloqueio vale até o fim da sessão em que foi feito.
            $liberados = @(if ($fase -eq 'antes') { $c.liberados })
            $c = New-Controle $agora
            $c.liberados = $liberados
            $c.extra = $extra
            $c.plano = Get-Plano $Pedido.plano
        }
        default { return 'Comando desconhecido.' }
    }
    Save-Json $c $ControlePath
    $script:quietoAte = $agora.AddSeconds(10)
    ''
}

function Get-ResumoDia($C, [datetime]$Agora) {
    $dia = if (@($C.folgas) -notcontains $Agora.ToString('yyyy-MM-dd')) { $C.agenda.($script:Dias[[int]$Agora.DayOfWeek]) }
    "$($dia.inicio) $($dia.blocos) $($C.minutosFoco) $($C.minutosPausa)"
}

# Grava as configurações feitas no painel. Devolve o motivo se forem inválidas.
function Set-Config([string]$Texto) {
    try { $nova = $Texto | ConvertFrom-Json } catch { return 'Não entendi as configurações enviadas.' }
    $erro = Test-Config $nova
    if ($erro) { return $erro }

    $agora = Get-Date
    $c = Read-Controle $ControlePath $agora
    $fase = (Get-Estado $config $agora $c).Fase
    $mudouHoje = (Get-ResumoDia $config $agora) -ne (Get-ResumoDia $nova $agora)
    $extraSemMateria = $c.extra -and (Test-Sessao $nova $c.extra)
    $extraAtiva = $c.extra -and $fase -in 'foco', 'pausa', 'pausada'

    Save-Json $Texto $ConfigPath
    $script:config = $nova
    # Horário novo para hoje começa limpo, sem pausas ou cancelamento do horário antigo.
    if ($extraSemMateria -or ($mudouHoje -and -not $extraAtiva)) {
        $limpo = New-Controle $agora
        $limpo.liberados = $c.liberados
        $limpo.plano = $c.plano
        Save-Json $limpo $ControlePath
        $script:anterior = ''
    }
    $script:quietoAte = $agora.AddSeconds(10)
    ''
}

# Programas com janela aberta, para escolher na tela de bloqueios.
# Os apps deste PC que você pode bloquear. Só roda quando você pede, e devolve só o nome e o programa:
# nada de caminhos, versões ou conteúdo. A lista não é guardada.
function Get-AppsInstalados {
    $lista = New-Object Collections.ArrayList
    $vistos = @{}
    $juntar = {
        param($Nome, $Programa)
        $Nome = ([string]$Nome).Trim()
        if (-not $Nome -or $Nome.Length -gt 60 -or $Programa -notmatch '^[\w .+()-]{1,80}\z' -or $script:Protegidos -contains $Programa -or $vistos["$Nome|$Programa"]) { return }
        $vistos["$Nome|$Programa"] = $vistos["|$Programa"] = $true
        $null = $lista.Add([pscustomobject]@{ nome = $Nome; programa = $Programa })
    }
    $janela = New-Object -ComObject WScript.Shell
    foreach ($pasta in 'Programs', 'CommonPrograms') {
        foreach ($f in @(Get-ChildItem ([Environment]::GetFolderPath($pasta)) -Recurse -Filter *.lnk -ErrorAction SilentlyContinue)) {
            try { $a = $janela.CreateShortcut($f.FullName) } catch { continue }
            $alvo = [string]$a.TargetPath
            if ($alvo -notlike '*.exe' -or $alvo -like "$env:SystemRoot\*" -or $f.BaseName -match '(?i)\b(uninstall|desinstalar|remover|readme|leia-me|help|ajuda|setup|repair|update|atualizar|manual|documentation)\b') { continue }
            # Alguns apps abrem por um atualizador; o programa de verdade vem nos parâmetros.
            $programa = if ($a.Arguments -match '--processStart[= ]+"?([^"\\]+)\.exe') { $Matches[1] } else { [IO.Path]::GetFileNameWithoutExtension($alvo) }
            # Site instalado pelo navegador: fechar o programa fecharia o navegador.
            if ($programa -match '_proxy\z' -or $a.Arguments -match '--app(-id)?=') { continue }
            & $juntar $f.BaseName $programa
        }
    }
    # Apps da Microsoft Store desta conta.
    $nomes = @{}
    foreach ($a in @(Get-StartApps)) { if ($a.AppID -like '*!*') { $nomes[$a.AppID] = $a.Name } }
    foreach ($p in @(Get-AppxPackage | Where-Object { -not $_.IsFramework -and $_.SignatureKind -ne 'System' })) {
        try { $m = [xml][IO.File]::ReadAllText("$($p.InstallLocation)\AppxManifest.xml") } catch { continue }
        foreach ($x in @($m.Package.Applications.Application)) {
            $n = $nomes["$($p.PackageFamilyName)!$($x.Id)"]
            if ($n -and $x.Executable) { & $juntar $n ([IO.Path]::GetFileNameWithoutExtension($x.Executable)) }
        }
    }
    # Jogos e programas sem atalho aparecem se estiverem abertos. Só o nome do programa: título de janela, nunca.
    foreach ($p in @(Get-Process | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -ExpandProperty ProcessName -Unique)) { if (-not $vistos["|$p"]) { & $juntar $p $p } }
    @($lista | Sort-Object nome)
}

# Apaga o que o app guarda sobre você. No meio de uma sessão, apagar tudo seria um jeito de burlar o bloqueio.
function Clear-Dados([bool]$Tudo) {
    $agora = Get-Date
    $c = Read-Controle $ControlePath $agora
    if ($Tudo) {
        if ((Get-Estado $config $agora $c).Fase -in 'foco', 'pausa', 'pausada') { return 'Há uma sessão em andamento. Cancele-a antes de apagar tudo.' }
        $erro = Set-Config ([IO.File]::ReadAllText("$PSScriptRoot\config.json", [Text.Encoding]::UTF8))
        if ($erro) { return $erro }
        $c = New-Controle $agora
    } else { $c.plano = '' }
    Save-Json $c $ControlePath
    if (Test-Path $DadosPath) { Remove-Item $DadosPath }
    ''
}

function Send-Resposta($Contexto, [int]$Codigo, [string]$Tipo, [string]$Texto) {
    $bytes = [Text.Encoding]::UTF8.GetBytes($Texto)
    $r = $Contexto.Response
    $r.StatusCode = $Codigo
    $r.ContentType = "$Tipo; charset=utf-8"
    $r.Headers['Cache-Control'] = 'no-store'
    $r.Headers['X-Frame-Options'] = 'DENY'
    $r.OutputStream.Write($bytes, 0, $bytes.Length)
    $r.Close()
}

# Os sons moram dentro do programa; o painel os pede para você ouvir antes de escolher.
$recursos = $null
function Send-Som($Contexto, [string]$Nome) {
    $exe = "$PSScriptRoot\ModoEstudo.exe"
    if (-not $script:recursos -and (Test-Path $exe)) { $script:recursos = [Reflection.Assembly]::ReflectionOnlyLoad([IO.File]::ReadAllBytes($exe)) }
    $s = if ($script:recursos) { $script:recursos.GetManifestResourceStream($Nome) }
    if (-not $s) { Send-Resposta $Contexto 404 'text/plain' 'Som não encontrado'; return }
    $Contexto.Response.ContentType = 'audio/wav'
    $Contexto.Response.ContentLength64 = $s.Length
    $s.CopyTo($Contexto.Response.OutputStream)
    $s.Close()
    $Contexto.Response.Close()
}

function Invoke-Pedido($Contexto) {
    $p = $Contexto.Request
    $rota = "$($p.HttpMethod) $($p.Url.AbsolutePath)"
    if ($rota -eq 'GET /') { Send-Resposta $Contexto 200 'text/html' ([IO.File]::ReadAllText("$PSScriptRoot\painel.html", [Text.Encoding]::UTF8)); return }
    if ($rota -in 'GET /icone.png', 'GET /favicon.ico') {
        $arquivo, $tipo = if ($rota -eq 'GET /icone.png') { 'icone.png', 'image/png' } else { 'icone.ico', 'image/x-icon' }
        $bytes = [IO.File]::ReadAllBytes("$PSScriptRoot\$arquivo")
        $Contexto.Response.ContentType = $tipo
        $Contexto.Response.OutputStream.Write($bytes, 0, $bytes.Length)
        $Contexto.Response.Close()
        return
    }
    if ($rota -eq 'GET /config.json') { Send-Resposta $Contexto 200 'application/json' ([IO.File]::ReadAllText($ConfigPath, [Text.Encoding]::UTF8)); return }
    if ($rota -eq 'GET /espectro') { Send-Resposta $Contexto 200 'application/json' (Get-Espectro | ConvertTo-Json -Depth 5); return }
    if ($rota -match '^GET /som/([a-z0-9-]+\.wav)\z') { Send-Som $Contexto $Matches[1]; return }
    if ($rota -eq 'GET /catalogo') { Send-Resposta $Contexto 200 'application/json' ([IO.File]::ReadAllText("$PSScriptRoot\catalogo.json", [Text.Encoding]::UTF8)); return }
    if ($rota -eq 'GET /instalados') {
        if ($p.Headers['X-Modo-Estudo'] -ne '1') { Send-Resposta $Contexto 403 'text/plain' 'Recusado'; return }
        Send-Resposta $Contexto 200 'application/json' (ConvertTo-Json -InputObject @(Get-AppsInstalados))
        return
    }
    if ($rota -eq 'GET /dados') {
        $texto = if (Test-Path $DadosPath) { [IO.File]::ReadAllText($DadosPath, [Text.Encoding]::UTF8) } else { '{}' }
        Send-Resposta $Contexto 200 'application/json' $texto
        return
    }
    if ($rota -in 'POST /acao', 'POST /config', 'POST /dados', 'POST /apagar') {
        # Outro site aberto no navegador não consegue enviar este cabeçalho.
        if ($p.Headers['X-Modo-Estudo'] -ne '1' -or $p.ContentLength64 -lt 1 -or $p.ContentLength64 -gt $(if ($rota -eq 'POST /dados') { 4MB } else { 64KB })) { Send-Resposta $Contexto 403 'text/plain' 'Recusado'; return }
        $texto = (New-Object IO.StreamReader $p.InputStream, ([Text.Encoding]::UTF8)).ReadToEnd()
        if ($rota -eq 'POST /dados') {
            $lido = $texto | ConvertFrom-Json
            if (-not $lido.PSObject.Properties['tarefas'] -or -not $lido.PSObject.Properties['sessoes']) { Send-Resposta $Contexto 400 'text/plain' 'Dados incompletos'; return }
            Save-Json $texto $DadosPath
            Send-Resposta $Contexto 200 'text/plain' ''
            return
        }
        $erro = if ($rota -eq 'POST /acao') { Invoke-Acao ($texto | ConvertFrom-Json) } elseif ($rota -eq 'POST /apagar') { Clear-Dados ([bool]($texto | ConvertFrom-Json).tudo) } else { Set-Config $texto }
        if ($erro) { Send-Resposta $Contexto 400 'text/plain' $erro; return }
    } elseif ($rota -ne 'GET /controle') { Send-Resposta $Contexto 404 'text/plain' 'Não encontrado'; return }
    Send-Resposta $Contexto 200 'application/json' (Read-Controle $ControlePath (Get-Date) | Select-Object *, @{ n = 'versao'; e = { Get-Versao $ConfigPath } } | ConvertTo-Json -Depth 6)
}

Add-Type -Namespace ModoEstudo -Name Energia -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint f);'

$servidor = New-Object Net.HttpListener
$servidor.Prefixes.Add("http://localhost:$Porta/")
# Porta ocupada significa que já há uma cópia rodando: esta sai.
try { $servidor.Start() } catch { exit 1 }
$espera = $servidor.GetContextAsync()

$anterior = ''
$avisouVolta = $false
while ($true) {
    if ($espera.Wait(500)) {
        $contexto = $espera.Result
        $espera = $servidor.GetContextAsync()
        try { Invoke-Pedido $contexto } catch { try { $contexto.Response.Abort() } catch { } }
    }

    try { $controle = Read-Controle $ControlePath (Get-Date) } catch { continue }
    $e = Get-Estado $config (Get-Date) $controle
    $ate = if ($e.FimFase) { $e.FimFase.ToString('HH:mm') } else { '' }

    # Mantém PC e tela acordados durante a sessão, inclusive logo depois de sair da suspensão.
    if ($e.Fase -in 'antes', 'foco', 'pausa') { $null = [ModoEstudo.Energia]::SetThreadExecutionState(3) }

    if ($e.Fase -ne 'pausada') { $avisouVolta = $false }
    elseif (-not $avisouVolta -and ($e.FimFase - (Get-Date)).TotalSeconds -le 60) {
        $avisouVolta = $true
        try { Show-Aviso 'A sessão volta em 1 minuto' 'Os bloqueios voltam junto. Salve o que estiver aberto ou pause de novo.' } catch { }
    }

    # Chegou ao fim sem cancelar: o Espectro comemora antes de sair.
    if ($e.Fase -eq 'fora' -and $anterior -match '^(foco|pausa-)') { $vitoriaAte = (Get-Date).AddSeconds(12) }
    try { Open-Espectro } catch { }

    $chave = "$($e.Fase)-$($e.Bloco)"
    if ($chave -eq $anterior) { continue }
    $materia = if ($e.Materia) { Get-Retomada $e.Materia } else { '' }
    if ((Get-Date) -gt $quietoAte) {
        $emSessao = '^(foco|pausa)'   # inclui "pausada"
        try {
            switch ($e.Fase) {
                'antes' {
                    $plano = if ($controle.plano) { " Seu plano: $($controle.plano)." } else { '' }
                    Show-Aviso "Estudo às $ate" "Começa com $materia$plano Salve o que está aberto e feche o jogo." -Insistente -Plano:(-not $plano)
                }
                'foco'  {
                    Show-Aviso "Foco até $ate" $materia
                    if ($anterior -notmatch $emSessao) { Open-Painel -Expandido }
                }
                'pausa' { Show-Aviso "Intervalo até $ate" "Depois: $materia" }
                'fora'  {
                    if ($anterior -match $emSessao) {
                        Show-Aviso 'Sessão encerrada' 'Tudo liberado. Registre como foi.'
                        Open-Painel
                    }
                }
            }
        } catch { }
    }
    $anterior = $chave
}