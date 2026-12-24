# Conexão opcional com o iPhone. Manda para o serviço em celular/ só a hora de cada aviso e um pacote cifrado,
# que apenas o celular abre. Sem conexão feita, nada daqui usa a internet. O par em JavaScript é celular/pagina/cripto.js.
Add-Type -AssemblyName System.Net.Http, System.Security
$CelularPath = Join-Path (Split-Path $DadosPath) 'celular.json'
$celular = $null          # { endereco, codigo, desde } depois de conectado
$celularEnvio = $null     # o pedido em andamento; o laço principal nunca espera por ele
$celularErro = ''
$celularUltimo = ''       # o que o serviço já tem
$celularEnviadoEm = $null
$celularFalhas = 0
$celularTentar = [datetime]::MinValue
$celularOlhar = [datetime]::MinValue

function Get-ChavesCelular([string]$Codigo) {
    $h = New-Object Security.Cryptography.HMACSHA256 (, [Text.Encoding]::ASCII.GetBytes($Codigo))
    $r = @{}
    foreach ($n in 'canal', 'acesso', 'cifra', 'selo') { $r[$n] = $h.ComputeHash([Text.Encoding]::ASCII.GetBytes("modo-estudo/1/$n")) }
    $r.canal = ([BitConverter]::ToString($r.canal, 0, 16) -replace '-').ToLower()
    $r.acesso = ([BitConverter]::ToString($r.acesso) -replace '-').ToLower()
    $r
}
# Todo pacote sai com o mesmo tamanho: nem o comprimento do texto aparece para quem entrega.
function Protect-Aviso($Chaves, $Aviso) {
    $claro = [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json @{ q = $Aviso.quando; t = $Aviso.titulo; c = $Aviso.texto } -Compress))
    if ($claro.Length -gt 240) { throw 'aviso longo' }
    $claro = $claro + [byte[]](@(32) * (240 - $claro.Length))
    $aes = New-Object Security.Cryptography.AesCryptoServiceProvider   # CBC com PKCS7
    $aes.Key = $Chaves.cifra
    $corpo = $aes.IV + $aes.CreateEncryptor().TransformFinalBlock($claro, 0, $claro.Length)
    $aes.Dispose()
    [Convert]::ToBase64String($corpo + (New-Object Security.Cryptography.HMACSHA256 (, $Chaves.selo)).ComputeHash([byte[]]$corpo))
}
function ConvertTo-Codigo([string]$Texto) {
    $c = ($Texto.ToUpperInvariant() -replace '[\s-]').Replace('O', '0').Replace('I', '1').Replace('L', '1')
    if ($c -cmatch '^[0-9A-HJKMNP-TV-Z]{16}\z') { $c } else { '' }
}
# Só https e só o nome do site. O localhost serve aos testes e não sai do PC.
function ConvertTo-Endereco([string]$Texto) {
    $e = $Texto.Trim().TrimEnd('/')
    if ($e -notmatch '^https?://') { $e = "https://$e" }
    if ($e -match '^https://[a-z0-9-]+(\.[a-z0-9-]+)+\z' -or $e -match '^http://localhost:\d{2,5}\z') { $e.ToLowerInvariant() } else { '' }
}

# O código fica cifrado pelo Windows para a sua conta: copiado para outro PC ou lido por outra conta, não abre.
function Read-Celular {
    if (-not (Test-Path $CelularPath)) { return $null }
    try {
        $c = [IO.File]::ReadAllText($CelularPath, [Text.Encoding]::UTF8) | ConvertFrom-Json
        $codigo = [Text.Encoding]::ASCII.GetString([Security.Cryptography.ProtectedData]::Unprotect([Convert]::FromBase64String($c.segredo), $null, 'CurrentUser'))
        if (-not (ConvertTo-Codigo $codigo) -or -not (ConvertTo-Endereco $c.endereco)) { return $null }
        [pscustomobject]@{ endereco = $c.endereco; codigo = $codigo; desde = $c.desde }
    } catch { $null }
}
function Save-Celular($C) {
    $segredo = [Convert]::ToBase64String([Security.Cryptography.ProtectedData]::Protect([Text.Encoding]::ASCII.GetBytes($C.codigo), $null, 'CurrentUser'))
    Save-Json @{ endereco = $C.endereco; segredo = $segredo; desde = $C.desde } $CelularPath
}
function Remove-Celular {
    $script:celular = $null
    $script:celularUltimo = ''
    $script:celularEnviadoEm = $null
    if (Test-Path $CelularPath) { Remove-Item $CelularPath }
}

# Minutos sem teclado nem mouse. Só o tempo: nada do que foi digitado é lido.
function Get-MinutosParado {
    if (-not ('ModoEstudo.Parado' -as [type])) {
        Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; namespace ModoEstudo { public static class Parado { struct U { public uint t, q; } [DllImport("user32.dll")] static extern bool GetLastInputInfo(ref U u); public static double Minutos() { var u = new U(); u.t = 8; return GetLastInputInfo(ref u) ? unchecked((uint)Environment.TickCount - u.q) / 60000.0 : 0; } } }'
    }
    [ModoEstudo.Parado]::Minutos()
}
# Os avisos das próximas duas semanas, para chegarem mesmo com o PC desligado. Sai só a quantidade de tarefas, nunca o texto delas.
function Get-AvisosCelular($Config, [datetime]$Agora, $Controle, [int]$Tarefas, [double]$Parado) {
    $quantas = if ($Tarefas -eq 1) { T 'Você tem 1 tarefa no PC.' } elseif ($Tarefas) { T 'Você tem {0} tarefas no PC.' $Tarefas } else { T 'Abra o Modo Estudo no PC.' }
    # Fica na lista por mais 10 minutos: se o relógio do PC estiver adiantado, o serviço ainda não entregou. Repetido, ele descarta.
    $limite = $Agora.AddMinutes(-10)
    for ($i = 0; $i -lt 14; $i++) {
        # A sessão de "Estudar agora" começa com você no PC: não precisa de aviso.
        if (-not $i -and ($Controle.cancelada -or $Controle.extra)) { continue }
        $s = Get-Sessao $Config $Agora.Date.AddDays($i)
        if (-not $s) { continue }
        $hora = $s.Inicio.ToString('HH:mm')
        $antes = $s.Inicio.AddMinutes(-[int]$Config.minutosAviso)
        if ($antes -gt $limite) { [pscustomobject]@{ quando = ConvertTo-Ms $antes; titulo = T 'Estudo às {0}' $hora; texto = $quantas } }
        # O segundo aviso é para quem não apareceu: com alguém usando o PC, ele sai da lista.
        $depois = $s.Inicio.AddMinutes(5)
        if ($Tarefas -and $depois -gt $limite -and -not ($Agora -ge $s.Inicio -and $Parado -lt 5)) { [pscustomobject]@{ quando = ConvertTo-Ms $depois; titulo = T 'A sessão das {0} começou' $hora; texto = $quantas } }
    }
}
function Get-TarefasPendentes {
    try { @(([IO.File]::ReadAllText($DadosPath, [Text.Encoding]::UTF8) | ConvertFrom-Json).tarefas | Where-Object { $_ -and $_.texto -and -not $_.feitaEm }).Count } catch { 0 }
}

function Start-Celular($C, [string]$Tipo, [string]$Acao, $Corpo, [string]$Conteudo) {
    if (-not $script:celularHttp) {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $modo = New-Object Net.Http.HttpClientHandler
        $modo.AllowAutoRedirect = $false   # nunca segue para outro endereço
        $modo.UseCookies = $false
        $script:celularHttp = New-Object Net.Http.HttpClient $modo
        $script:celularHttp.Timeout = [TimeSpan]::FromSeconds(15)
        $script:celularHttp.MaxResponseContentBufferSize = 65536
    }
    $chaves = Get-ChavesCelular $C.codigo
    $p = New-Object Net.Http.HttpRequestMessage 'POST', "$($C.endereco)/api/canal/$($chaves.canal)/$Acao"
    $p.Headers.Authorization = New-Object Net.Http.Headers.AuthenticationHeaderValue 'Bearer', $chaves.acesso
    $p.Content = New-Object Net.Http.StringContent (ConvertTo-Json $Corpo -Depth 4 -Compress), ([Text.Encoding]::UTF8), 'application/json'
    [pscustomobject]@{ tipo = $Tipo; celular = $C; conteudo = $Conteudo; tarefa = $script:celularHttp.SendAsync($p) }
}
function Start-Agenda($C, $Avisos, [string]$Tipo, [string]$Conteudo) {
    $chaves = Get-ChavesCelular $C.codigo
    $lista = @($Avisos | Where-Object { $_ } | Select-Object -First 40 | ForEach-Object { @{ quando = $_.quando; pacote = Protect-Aviso $chaves $_ } })
    Start-Celular $C $Tipo 'agenda' @{ avisos = $lista } $Conteudo
}

function Connect-Celular($Pedido) {
    if ($script:celular -or $script:celularEnvio) { return T 'Já há um celular conectado.' }
    $endereco = ConvertTo-Endereco $Pedido.endereco
    if (-not $endereco) { return T 'Digite o endereço que aparece no celular.' }
    $codigo = ConvertTo-Codigo $Pedido.codigo
    if (-not $codigo) { return T 'O código tem 16 letras e números.' }
    $c = [pscustomobject]@{ endereco = $endereco; codigo = $codigo; desde = (Get-Date).ToString('yyyy-MM-dd') }
    $script:celularErro = ''
    # O primeiro aviso confirma no próprio celular que deu certo.
    $script:celularEnvio = Start-Agenda $c @([pscustomobject]@{ quando = ConvertTo-Ms (Get-Date); titulo = T 'PC conectado'; texto = T 'Os avisos de estudo vão chegar aqui.' }) 'conectar' ''
    ''
}
# Aqui para de enviar na hora. O pedido para apagar no serviço segue sozinho.
function Disconnect-Celular {
    if ($script:celular) {
        $c = $script:celular
        Remove-Celular
        $script:celularEnvio = Start-Celular $c 'apagar' 'apagar' @{} ''
    }
    $script:celularErro = ''
    ''
}
# Encerrar o app para também os avisos do celular. Eles voltam quando o app abrir.
function Stop-Celular {
    if (-not $script:celular) { return }
    try { if ($script:celularEnvio) { $null = $script:celularEnvio.tarefa.Wait(4000) } } catch { }
    try { $null = (Start-Agenda $script:celular @() 'parar' '').tarefa.Wait(4000) } catch { }
}

# Chamado pelo laço principal: recolhe a resposta anterior e, se algo mudou, envia de novo.
function Update-Celular($Controle) {
    $e = $script:celularEnvio
    $agora = Get-Date
    if ($e) {
        if (-not $e.tarefa.IsCompleted) { return }
        $script:celularEnvio = $null
        $codigo = if ($e.tarefa.Status -eq 'RanToCompletion') { [int]$e.tarefa.Result.StatusCode; $e.tarefa.Result.Dispose() } else { 0 }
        if ($e.tipo -eq 'apagar') { if ($codigo -notin 200, 404) { $script:celularErro = T 'Desconectado aqui, mas não consegui avisar o serviço. Toque em Desconectar também no celular.' }; return }
        if ($codigo -eq 200) {
            $script:celularFalhas = 0
            $script:celularErro = ''
            if ($e.tipo -eq 'conectar') { Save-Celular $e.celular; $script:celular = $e.celular; $script:celularOlhar = $agora.AddSeconds(3) }
            else { $script:celularUltimo = $e.conteudo; $script:celularEnviadoEm = $agora }
        } elseif ($e.tipo -eq 'conectar') {
            $script:celularErro = if ($codigo -in 403, 404) { T 'Código não encontrado. Confira o que aparece no celular.' } else { T 'Não consegui falar com esse endereço. Confira e tente de novo.' }
        } elseif ($codigo -in 403, 404) {
            Remove-Celular
            $script:celularErro = T 'O celular foi desconectado.'
        } else {
            $script:celularFalhas++
            $script:celularTentar = $agora.AddMinutes(@(1, 5, 15, 60)[[Math]::Min($script:celularFalhas, 4) - 1])
            if ($script:celularFalhas -ge 2) { $script:celularErro = T 'Sem contato com o serviço. Vou tentar de novo sozinho.' }
        }
        return
    }
    if (-not $script:celular -or $agora -lt $script:celularOlhar -or $agora -lt $script:celularTentar) { return }
    $script:celularOlhar = $agora.AddSeconds(5)
    $avisos = @(Get-AvisosCelular $config $agora $Controle (Get-TarefasPendentes) (Get-MinutosParado))
    # O que já passou sai da lista sozinho, no serviço. Só vale enviar se algo do futuro mudou, ou uma vez por dia.
    $conteudo = $agora.ToString('yyyy-MM-dd') + (@($avisos | ForEach-Object { "|$($_.quando) $($_.titulo) $($_.texto)" }) -join '')
    if ($conteudo -eq $script:celularUltimo) { return }
    $script:celularEnvio = Start-Agenda $script:celular $avisos 'agenda' $conteudo
}
# O que o painel mostra. O código nunca sai daqui.
function Get-SituacaoCelular {
    [pscustomobject]@{ ligado = [bool]$script:celular; conectando = [bool]($script:celularEnvio -and $script:celularEnvio.tipo -eq 'conectar'); endereco = [string]$script:celular.endereco; desde = [string]$script:celular.desde; erro = $script:celularErro }
}
$celular = Read-Celular
