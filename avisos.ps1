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
    $ConfigFabrica = Get-ConfigFabrica "$PSScriptRoot\config.json" (Get-IdiomaInicial)
    $config = $ConfigFabrica | ConvertFrom-Json
    if (-not $Teste) { Save-Json $ConfigFabrica $ConfigPath }
}
Set-Idioma $config
# As janelas abertas daqui leem o idioma neste arquivo.
$env:MODO_ESTUDO_CONFIG = $ConfigPath
# Logo depois de um comando seu, o app não notifica nem abre: você já está nele.
$quietoAte = [datetime]::MinValue
if (-not $ControlePath) { $ControlePath = $script:ControlePadrao }

# Aviso no centro da tela. O insistente espera você clicar em "Entendi"; com -Plano, pergunta o que você quer terminar.
function Show-Aviso([string]$Titulo, [string]$Texto, [switch]$Insistente, [switch]$Plano, [switch]$Fechar) {
    if ($Silencioso) { return }
    $opcoes = @('--aviso') + @($Titulo, $Texto | ForEach-Object { [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($_)) })
    if ($Insistente) { $opcoes += '--insistente' }
    if ($Plano) { $opcoes += '--plano', $Porta }
    if ($Fechar) { $opcoes += '--fechar', $Porta }
    Start-Process "$PSScriptRoot\ModoEstudo.exe" -ArgumentList $opcoes
}

# Nome da matéria e, se houver, o ponto em que você parou nela.
function Get-Retomada([string]$Id) {
    $texto = "$($config.materias.$Id.nome)."
    try {
        $onde = ([IO.File]::ReadAllText($DadosPath, [Text.Encoding]::UTF8) | ConvertFrom-Json).paradas.$Id.texto
        if ($onde) { $texto += ' ' + (T 'Você parou em: {0}.' $onde) }
    } catch { }
    $texto
}

. "$PSScriptRoot\celular.ps1"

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

Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.Runtime.InteropServices; using System.Text;
namespace ModoEstudo
{
    public static class Energia { [DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint f); }
    // As janelas que você tem abertas: só de que processo são. Título e conteúdo não são lidos.
    public static class Janelas
    {
        delegate bool Cada(IntPtr j, IntPtr x);
        struct Area { public int E, T, D, B; }
        static string Classe(IntPtr j) { var s = new StringBuilder(80); GetClassName(j, s, 80); return s.ToString(); }
        static int Dono(IntPtr j, string classe)
        {
            int p; GetWindowThreadProcessId(j, out p);
            // App da Store: a moldura é do Windows; o app é o dono da janela de dentro.
            IntPtr dentro = classe == "ApplicationFrameWindow" ? FindWindowEx(j, IntPtr.Zero, "Windows.UI.Core.CoreWindow", null) : IntPtr.Zero;
            if (dentro != IntPtr.Zero) GetWindowThreadProcessId(dentro, out p);
            return p;
        }
        static bool Aberta(IntPtr j, string classe)
        {
            if (!IsWindowVisible(j)) return false;
            // Em outra área de trabalho virtual ela conta. Só app suspenso da Store não.
            int oculta; if (DwmGetWindowAttribute(j, 14, out oculta, 4) == 0 && oculta != 0 && (oculta != 2 || classe == "ApplicationFrameWindow" || classe == "Windows.UI.Core.CoreWindow")) return false;
            Area a; GetWindowRect(j, out a);
            return IsIconic(j) || a.D - a.E > 50 && a.B - a.T > 50 && (GetWindowLong(j, -20) & 0x20) == 0;
        }
        public static int[] Donos()
        {
            var d = new HashSet<int>();
            EnumWindows((j, x) => { string c = Classe(j); if (Aberta(j, c)) d.Add(Dono(j, c)); return true; }, IntPtr.Zero);
            var r = new int[d.Count]; d.CopyTo(r); return r;
        }
        // O mesmo que clicar no X: o programa pergunta o que quiser antes de sair. Com uma pergunta já aberta, não insiste.
        public static void Fechar(int[] processos)
        {
            EnumWindows((j, x) =>
            {
                string c = Classe(j);
                if (Aberta(j, c) && IsWindowEnabled(j) && GetWindow(j, 4) == IntPtr.Zero && Array.IndexOf(processos, Dono(j, c)) >= 0) PostMessage(j, 0x112, (IntPtr)0xF060, IntPtr.Zero);
                return true;
            }, IntPtr.Zero);
        }
        [DllImport("user32.dll")] static extern bool EnumWindows(Cada c, IntPtr x);
        [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr j);
        [DllImport("user32.dll")] static extern bool IsWindowEnabled(IntPtr j);
        [DllImport("user32.dll")] static extern bool IsIconic(IntPtr j);
        [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr j, out Area a);
        [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr j, int i);
        [DllImport("user32.dll")] static extern IntPtr GetWindow(IntPtr j, uint q);
        [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr j, out int p);
        [DllImport("user32.dll")] static extern bool PostMessage(IntPtr j, int m, IntPtr w, IntPtr l);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr j, StringBuilder s, int n);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindowEx(IntPtr pai, IntPtr depois, string classe, string titulo);
        [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr j, int a, out int v, int n);
    }
}
'@

# Apps bloqueados que já estavam abertos. Nada é fechado sem o seu sim, e quem fecha é o próprio programa, que pergunta
# se há algo por salvar. À força, só o que ficou 20 s sem nenhuma janela, como os que se escondem perto do relógio.
$abertos = @{}
$abertosEm = [datetime]::MinValue
$abertosFase = ''
$pedidoEm = [datetime]::MinValue
$minhaSessao = (Get-Process -Id $PID).SessionId
function Get-Processos($Item) { @(Get-Process -Name $Item.programas -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $minhaSessao }) }

function Update-Abertos([string]$Fase, $Controle) {
    $agora = Get-Date
    if ($Fase -notin 'foco', 'pausa') { $script:abertos = @{}; $script:abertosFase = $Fase; $script:pedidoEm = [datetime]::MinValue; return }
    # Na troca de fase olha na hora, para o relógio nem começar.
    if ($Fase -eq $script:abertosFase -and ($agora - $script:abertosEm).TotalSeconds -lt 2) { return }
    $script:abertosEm = $agora
    $script:abertosFase = $Fase
    $novos = @{}
    $donos = $null
    foreach ($item in $config.bloqueios) {
        if (-not @($item.programas).Count -or @($Controle.liberados) -contains $item.id -or ($Fase -eq 'pausa' -and $item.liberadoNaPausa)) { continue }
        $processos = Get-Processos $item
        if (-not $processos) { continue }
        if ($null -eq $donos) { $donos = [ModoEstudo.Janelas]::Donos() }
        $visto = $script:abertos[$item.id]
        if (-not $visto) { $visto = @{ nome = [string]$item.nome; desde = $agora; semJanela = $null; janela = $false } }
        $visto.janela = [bool]@($processos | Where-Object { $donos -contains $_.Id }).Count
        if ($visto.janela) { $visto.semJanela = $null }
        elseif (-not $visto.semJanela) { $visto.semJanela = $agora }
        elseif (($agora - $visto.semJanela).TotalSeconds -ge 20) { $processos | Stop-Process -Force -ErrorAction SilentlyContinue }
        $novos[$item.id] = $visto
    }
    $script:abertos = $novos
    $nomes = @(Get-NomesAbertos)
    # Um respiro para o aviso de foco aparecer primeiro; depois, lembra a cada 3 minutos.
    if (-not $nomes -or ($agora - $script:pedidoEm).TotalMinutes -lt 3 -or -not @($novos.Values | Where-Object { $_.janela -and ($agora - $_.desde).TotalSeconds -ge 3 })) { return }
    $script:pedidoEm = $agora
    $lista = if ($nomes.Count -gt 1) { "$($nomes[0..($nomes.Count - 2)] -join ', ')$(T ' e ')$($nomes[-1])" } else { $nomes[0] }
    $texto = if ($nomes.Count -gt 1) { T '{0} estão abertos e na sua lista de bloqueios. O foco só começa a contar quando você fechar.' $lista } else { T '{0} está aberto e na sua lista de bloqueios. O foco só começa a contar quando você fechar.' $lista }
    Show-Aviso (T 'Salve antes de fechar') $texto -Insistente -Fechar
}
# O foco só conta com os apps bloqueados fechados. Enquanto houver um aberto, o relógio fica parado; devolve se está esperando.
function Update-Espera($Estado, $Controle) {
    $espera = $Estado.Fase -eq 'foco' -and @(Get-NomesAbertos).Count -gt 0
    $desde = [long]$Controle.esperandoDesde
    if ($espera -eq [bool]$desde) { return $espera }
    $ms = ConvertTo-Ms (Get-Date)
    if ($espera) {
        # Bloco que mal começou volta ao início. "Estudar agora" conta desde o minuto cheio, por isso a folga passa de 1 minuto.
        $inicio = ConvertTo-Ms $Estado.FimFase.AddMinutes(-[int]$config.minutosFoco)
        $Controle.esperandoDesde = $(if ($ms - $inicio -lt 70000) { [Math]::Min($ms, $inicio) } else { $ms })
    } else {
        $Controle.atraso = [long]$Controle.atraso + [Math]::Max(0, $ms - $desde)
        $Controle.esperandoDesde = [long]0
    }
    Save-Json $Controle $ControlePath
    $espera
}
function Get-NomesAbertos { $script:abertos.Values | Where-Object { $_.janela } | ForEach-Object { $_.nome } | Sort-Object }

# O que o Espectro precisa saber: o momento, onde ficar e o que está bloqueado agora.
$adeusAte = [datetime]::MinValue
$festa = ''   # muda a cada bloco de foco terminado
$volta = ''   # muda a cada volta do intervalo para o foco
function Get-Espectro {
    $agora = Get-Date
    $c = Read-Controle $ControlePath $agora
    $fase = (Get-Estado $config $agora $c).Fase
    $x = $config.espectro
    $pose = switch ($fase) { 'antes' { 'atento' } 'pausada' { 'atento' } 'foco' { 'paz' } 'pausa' { 'intervalo' } default { if ($agora -lt $adeusAte -or ($fase -eq 'fora' -and $anterior -match '^(foco|pausa-)')) { 'adeus' } else { '' } } }
    # Desligado nas configurações, ele fica invisível, mas ainda tira você dos sites bloqueados.
    if ($x -and -not $x.ativo) { $pose = if ($fase -in 'foco', 'pausa') { 'oculto' } else { '' } }
    # Sem a sua permissão, ele não olha o endereço nem o título das abas: só os programas.
    $navega = [bool]$config.privacidade.navegador
    $ativos = @(if ($fase -eq 'foco') { $config.bloqueios | Where-Object { @($c.liberados) -notcontains $_.id } })
    # Quem ainda está salvando tem uns minutos sem ser atacado.
    $programas = @($ativos | Where-Object { -not $abertos[$_.id] -or ($agora - $abertos[$_.id].desde).TotalMinutes -ge 3 } | ForEach-Object { $_.programas } | Select-Object -Unique)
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
    [pscustomobject]@{ pose = [string]$pose; fase = [string]$fase; festa = [string]$festa; volta = [string]$volta; navegador = $navega; livres = $livres; proibidos = $proibidos; canto = $(if ($x) { $x.canto } else { 'direito' }); tamanho = $(if ($x) { $x.tamanho } else { 3 }); ataque = [string](Get-UltimoFechado); sites = $sites; programas = $programas; som = (-not $x -or $x.som -ne $false); efeitos = (-not $x -or ($x.som -ne $false -and $x.efeitos -ne $false)); volumes = $volumes; voz = $(if ($x.voz) { $x.voz } else { 'abismo' }) }
}

# Abre o Espectro quando há o que mostrar. Ele sai sozinho.
$espectro = $null
$espectroEm = [datetime]::MinValue
function Open-Espectro {
    if ($Silencioso -or ((Get-Date) - $script:espectroEm).TotalSeconds -lt 5) { return }
    if ($script:espectro -and -not $script:espectro.HasExited) { return }
    $script:espectroEm = Get-Date
    # Na despedida ele vai embora: não o chama de volta.
    if ((Get-Espectro).pose -notin '', 'adeus') { $script:espectro = Start-Process "$PSScriptRoot\ModoEstudo.exe" -ArgumentList '--espectro', $Porta -PassThru }
}

# O ícone perto do relógio fica enquanto o app estiver no ar.
$bandejaEm = [datetime]::MinValue
function Open-Bandeja {
    if ($Silencioso -or ((Get-Date) - $script:bandejaEm).TotalSeconds -lt 10) { return }
    $script:bandejaEm = Get-Date
    $m = $null
    if ([Threading.Mutex]::TryOpenExisting("ModoEstudo.Bandeja.$Porta", [ref]$m)) { $m.Dispose(); return }
    Start-Process "$PSScriptRoot\ModoEstudo.exe" -ArgumentList '--bandeja', $Porta
}

# Quando você entrou no Windows, segundo ele mesmo.
function Get-Entrada {
    Add-Type -Namespace ModoEstudo -Name Entrada -MemberDefinition '[DllImport("wtsapi32.dll")] public static extern bool WTSQuerySessionInformationW(System.IntPtr s, int id, int qual, out System.IntPtr dados, out int n); [DllImport("wtsapi32.dll")] public static extern void WTSFreeMemory(System.IntPtr p);'
    $p = [IntPtr]::Zero; $n = 0
    if (-not [ModoEstudo.Entrada]::WTSQuerySessionInformationW([IntPtr]::Zero, -1, 24, [ref]$p, [ref]$n)) { return [datetime]::MaxValue }
    try { [datetime]::FromFileTimeUtc([Runtime.InteropServices.Marshal]::ReadInt64($p, 200)) } finally { [ModoEstudo.Entrada]::WTSFreeMemory($p) }
}

# Encerra por completo: cancela a sessão em andamento e deixa a marca. Este script sai em seguida.
function Stop-App {
    $agora = Get-Date
    if ((Get-Estado $config $agora (Read-Controle $ControlePath $agora)).Fase -in 'foco', 'pausa', 'pausada') { $null = Invoke-Acao ([pscustomobject]@{ acao = 'cancelar' }) }
    [IO.File]::WriteAllText((Get-Marca $ControlePath), '')
    $script:sair = $true
}

if ($Teste) {
    Show-Aviso (T 'Tudo pronto') (T 'Os avisos do Modo Estudo vão aparecer aqui.')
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
        if ($Pedido.ligado -isnot [bool]) { return T 'Diga se os efeitos ficam ligados ou desligados.' }
        if (-not $config.espectro) { return T 'Abra as configurações do Espectro e salve uma vez.' }
        $config.espectro | Add-Member efeitos $Pedido.ligado -Force
        $config.espectro | Add-Member som $true -Force
        Save-Json $config $ConfigPath
        return ''
    }
    if ($Pedido.acao -eq 'idioma') {
        if ($Pedido.idioma -cnotin 'pt', 'en') { return T 'Idioma desconhecido.' }
        $config | Add-Member idioma $Pedido.idioma -Force
        Save-Json $config $ConfigPath
        Set-Idioma $config
        return ''
    }
    $fase = (Get-Estado $config $agora $c).Fase

    # "Pode fechar": pede a cada programa que feche. Ele volta a lembrar daqui a pouco se algum continuar aberto.
    if ($Pedido.acao -eq 'fechar') {
        $ids = @($config.bloqueios | Where-Object { $abertos[$_.id] -and $abertos[$_.id].janela } | ForEach-Object { Get-Processos $_ } | ForEach-Object { $_.Id })
        if ($ids) { [ModoEstudo.Janelas]::Fechar([int[]]$ids) }
        $script:pedidoEm = $agora
        return ''
    }

    # Soma ao atraso a pausa que terminou ou que este comando está encerrando.
    if ([long]$c.pausadaDesde -and ($Pedido.acao -in 'retomar', 'cancelar' -or $ms -ge [long]$c.pausaAte)) {
        $c.atraso = [long]$c.atraso + [Math]::Min($ms, [long]$c.pausaAte) - [long]$c.pausadaDesde
        $c.pausadaDesde = [long]0
        $c.pausaAte = [long]0
    }
    # Pausar ou cancelar encerra a espera; se ainda houver app aberto na volta, ela recomeça.
    if ([long]$c.esperandoDesde -and $Pedido.acao -in 'pausar', 'cancelar') {
        $c.atraso = [long]$c.atraso + [Math]::Max(0, $ms - [long]$c.esperandoDesde)
        $c.esperandoDesde = [long]0
    }
    switch ($Pedido.acao) {
        'pausar' {
            if ($fase -notin 'foco', 'pausa' -or $Pedido.minutos -notin 5, 15, 30, 60) { return T 'Só dá para pausar durante a sessão.' }
            $c.pausadaDesde = $ms
            $c.pausaAte = $ms + [long]$Pedido.minutos * 60000
        }
        'retomar' { }
        'cancelar' { $c.cancelada = $true }
        'reativar' { $c.cancelada = $false }
        { $_ -in 'desbloquear', 'bloquear' } {
            if (@($config.bloqueios.id) -notcontains $Pedido.item) { return T 'Esse bloqueio não existe mais.' }
            $lista = @($c.liberados | Where-Object { $_ -and $_ -ne $Pedido.item })
            if ($Pedido.acao -eq 'desbloquear') { $lista += [string]$Pedido.item }
            $c.liberados = $lista
        }
        'iniciar' {
            if ($fase -notin 'fora', 'antes', 'cancelada') { return T 'Já existe uma sessão em andamento.' }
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
        default { return T 'Comando desconhecido.' }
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
    try { $nova = $Texto | ConvertFrom-Json } catch { return T 'Não entendi as configurações enviadas.' }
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
    Set-Idioma $nova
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
        if ((Get-Estado $config $agora $c).Fase -in 'foco', 'pausa', 'pausada') { return T 'Há uma sessão em andamento. Cancele-a antes de apagar tudo.' }
        $erro = Set-Config (Get-ConfigFabrica "$PSScriptRoot\config.json" $script:Idioma)
        if ($erro) { return $erro }
        $null = Disconnect-Celular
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
    if (-not $s) { Send-Resposta $Contexto 404 'text/plain' (T 'Som não encontrado'); return }
    $Contexto.Response.ContentType = 'audio/wav'
    $Contexto.Response.ContentLength64 = $s.Length
    $s.CopyTo($Contexto.Response.OutputStream)
    $s.Close()
    $Contexto.Response.Close()
}

function Invoke-Pedido($Contexto) {
    $p = $Contexto.Request
    $rota = "$($p.HttpMethod) $($p.Url.AbsolutePath)"
    if ($rota -eq 'GET /') {
        # A página já sai no idioma certo e com a tradução dentro, para não piscar em português.
        $pagina = [IO.File]::ReadAllText("$PSScriptRoot\painel.html", [Text.Encoding]::UTF8)
        if (Test-Path $script:ArquivoIngles) { $pagina = $pagina.Replace('/*ingles.json*/{}', [IO.File]::ReadAllText($script:ArquivoIngles, [Text.Encoding]::UTF8).Replace('</', '<\/')) }
        if ($script:Idioma -eq 'en') { $pagina = $pagina.Replace('<html lang="pt-BR">', '<html lang="en">') }
        Send-Resposta $Contexto 200 'text/html' $pagina
        return
    }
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
        if ($p.Headers['X-Modo-Estudo'] -ne '1') { Send-Resposta $Contexto 403 'text/plain' (T 'Recusado'); return }
        Send-Resposta $Contexto 200 'application/json' (ConvertTo-Json -InputObject @(Get-AppsInstalados))
        return
    }
    if ($rota -eq 'GET /celular') {
        if ($p.Headers['X-Modo-Estudo'] -ne '1') { Send-Resposta $Contexto 403 'text/plain' (T 'Recusado'); return }
        Send-Resposta $Contexto 200 'application/json' (Get-SituacaoCelular | ConvertTo-Json)
        return
    }
    if ($rota -eq 'GET /dados') {
        $texto = if (Test-Path $DadosPath) { [IO.File]::ReadAllText($DadosPath, [Text.Encoding]::UTF8) } else { '{}' }
        Send-Resposta $Contexto 200 'application/json' $texto
        return
    }
    if ($rota -in 'POST /acao', 'POST /config', 'POST /dados', 'POST /apagar', 'POST /encerrar', 'POST /conferir', 'POST /celular') {
        # Outro site aberto no navegador não consegue enviar este cabeçalho.
        if ($p.Headers['X-Modo-Estudo'] -ne '1' -or $p.ContentLength64 -lt 1 -or $p.ContentLength64 -gt $(if ($rota -eq 'POST /dados') { 4MB } else { 64KB })) { Send-Resposta $Contexto 403 'text/plain' (T 'Recusado'); return }
        $texto = (New-Object IO.StreamReader $p.InputStream, ([Text.Encoding]::UTF8)).ReadToEnd()
        if ($rota -eq 'POST /dados') {
            $lido = $texto | ConvertFrom-Json
            if (-not $lido.PSObject.Properties['tarefas'] -or -not $lido.PSObject.Properties['sessoes']) { Send-Resposta $Contexto 400 'text/plain' (T 'Dados incompletos'); return }
            Save-Json $texto $DadosPath
            Send-Resposta $Contexto 200 'text/plain' ''
            return
        }
        # Antes de salvar: com estas configurações, haveria sessão agora? Não grava nada.
        if ($rota -eq 'POST /conferir') {
            $fase = try { $agora = Get-Date; (Get-Estado ($texto | ConvertFrom-Json) $agora (Read-Controle $ControlePath $agora)).Fase } catch { '' }
            Send-Resposta $Contexto 200 'application/json' (ConvertTo-Json @{ emSessao = $fase -in 'foco', 'pausa', 'pausada' })
            return
        }
        if ($rota -eq 'POST /celular') {
            $pedido = $texto | ConvertFrom-Json
            $erro = switch -CaseSensitive ($pedido.acao) { 'conectar' { Connect-Celular $pedido } 'desconectar' { Disconnect-Celular } default { T 'Comando desconhecido.' } }
            if ($erro) { Send-Resposta $Contexto 400 'text/plain' $erro } else { Send-Resposta $Contexto 200 'application/json' (Get-SituacaoCelular | ConvertTo-Json) }
            return
        }
        if ($rota -eq 'POST /encerrar') { Stop-App; Send-Resposta $Contexto 200 'text/plain' ''; return }
        $erro = if ($rota -eq 'POST /acao') { Invoke-Acao ($texto | ConvertFrom-Json) } elseif ($rota -eq 'POST /apagar') { Clear-Dados ([bool]($texto | ConvertFrom-Json).tudo) } else { Set-Config $texto }
        if ($erro) { Send-Resposta $Contexto 400 'text/plain' $erro; return }
    } elseif ($rota -ne 'GET /controle') { Send-Resposta $Contexto 404 'text/plain' (T 'Não encontrado'); return }
    $agora = Get-Date
    $controle = Read-Controle $ControlePath $agora
    $resposta = $controle | Select-Object *, @{ n = 'versao'; e = { Get-Versao $ConfigPath } }, abertos, momento
    $resposta.momento = Get-Momento $config $agora $controle
    $resposta.abertos = [string[]]@(Get-NomesAbertos)
    Send-Resposta $Contexto 200 'application/json' ($resposta | ConvertTo-Json -Depth 7 -Compress)
}


# Encerrado por você: fica fora até você abrir o app, que apaga a marca, ou entrar de novo no Windows.
$marca = Get-Marca $ControlePath
if (Test-Path $marca) {
    if ((Get-Item $marca).LastWriteTimeUtc -gt (Get-Entrada)) { exit 0 }
    Remove-Item $marca
}
$sair = $false

$servidor = New-Object Net.HttpListener
$servidor.Prefixes.Add("http://localhost:$Porta/")
# Porta ocupada significa que já há uma cópia rodando: esta sai.
try { $servidor.Start() } catch { exit 1 }
$espera = $servidor.GetContextAsync()

$anterior = ''
$avisouVolta = $false
$esperando = $false
while ($true) {
    if ($espera.Wait(500)) {
        $contexto = $espera.Result
        $espera = $servidor.GetContextAsync()
        try { Invoke-Pedido $contexto } catch { try { $contexto.Response.Abort() } catch { } }
    }
    if ($sair) { Stop-Celular; $servidor.Stop(); break }
    try { Open-Bandeja } catch { }

    try { $controle = Read-Controle $ControlePath (Get-Date) } catch { continue }
    try { Update-Celular $controle } catch { }
    $e = Get-Estado $config (Get-Date) $controle
    $ate = if ($e.FimFase) { $e.FimFase.ToString('HH:mm') } else { '' }

    # Mantém PC e tela acordados durante a sessão, inclusive logo depois de sair da suspensão.
    if ($e.Fase -in 'antes', 'foco', 'pausa' -and -not [long]$controle.esperandoDesde) { $null = [ModoEstudo.Energia]::SetThreadExecutionState(3) }

    if ($e.Fase -ne 'pausada') { $avisouVolta = $false }
    elseif (-not $avisouVolta -and ($e.FimFase - (Get-Date)).TotalSeconds -le 60) {
        $avisouVolta = $true
        try { Show-Aviso (T 'A sessão volta em 1 minuto') (T 'Os bloqueios voltam junto. Salve o que estiver aberto ou pause de novo.') } catch { }
    }

    # Chegou ao fim sem cancelar: o Espectro se despede e sai. No fim de um bloco, só comemora.
    if ($e.Fase -eq 'fora' -and $anterior -match '^(foco|pausa-)') { $adeusAte = (Get-Date).AddSeconds(12) }
    if ($e.Fase -eq 'pausa' -and $anterior -like 'foco-*') { $festa = [string](Get-Date).Ticks }
    if ($e.Fase -eq 'foco' -and $anterior -like 'pausa-*') { $volta = [string](Get-Date).Ticks }
    try { Open-Espectro } catch { }
    $esperava = $esperando
    try { Update-Abertos $e.Fase $controle; $esperando = Update-Espera $e $controle } catch { }
    # Fechou tudo: agora sim o foco começa, com a hora de fim já corrigida.
    if ($esperava -and -not $esperando -and $e.Fase -eq 'foco' -and (Get-Date) -gt $quietoAte) {
        try { Show-Aviso (T 'Foco até {0}' (Get-Estado $config (Get-Date) $controle).FimFase.ToString('HH:mm')) (Get-Retomada $e.Materia) } catch { }
    }

    $chave = "$($e.Fase)-$($e.Bloco)"
    if ($chave -eq $anterior) { continue }
    $materia = if ($e.Materia) { Get-Retomada $e.Materia } else { '' }
    if ((Get-Date) -gt $quietoAte) {
        $emSessao = '^(foco|pausa)'   # inclui "pausada"
        try {
            switch ($e.Fase) {
                'antes' {
                    $plano = if ($controle.plano) { ' ' + (T 'Seu plano: {0}.' $controle.plano) } else { '' }
                    Show-Aviso (T 'Estudo às {0}' $ate) (T 'Começa com {0} Salve o que está aberto e feche o jogo.' "$materia$plano") -Insistente -Plano:(-not $plano)
                }
                'foco'  {
                    if (-not $esperando) { Show-Aviso (T 'Foco até {0}' $ate) $materia }
                    if ($anterior -notmatch $emSessao) { Open-Painel -Expandido }
                }
                'pausa' { Show-Aviso (T 'Intervalo até {0}' $ate) (T 'Depois: {0}' $materia) }
                'fora'  {
                    if ($anterior -match $emSessao) {
                        Show-Aviso (T 'Sessão encerrada') (T 'Tudo liberado. Registre como foi.')
                        Open-Painel
                    }
                }
            }
        } catch { }
    }
    $anterior = $chave
}