# Roda como SYSTEM o tempo todo: aplica o bloqueio durante as sessões e remove fora delas.
param(
    [string]$HostsPath = "$env:SystemRoot\System32\drivers\etc\hosts",
    [string]$ControlePath,
    [string]$ConfigPath,
    [string]$Agora,      # teste: simula um horário e faz uma única passada
    [switch]$Simular     # teste: lista os programas sem fechar
)
. "$PSScriptRoot\comum.ps1"
if (-not $ControlePath) { $ControlePath = $script:ControlePadrao }
if (-not $ConfigPath) { $ConfigPath = $script:ConfigPadrao }
$controle = $null
$log = if ($Simular) { $null } else { "$PSScriptRoot\bloqueio.log" }

function Write-Registro([string]$Texto) {
    $linha = '{0:yyyy-MM-dd HH:mm:ss}  {1}' -f (Get-Date), $Texto
    if ($log) { Add-Content -Path $log -Value $linha -Encoding UTF8 } else { $linha }
}

# Agenda o Windows para sair da suspensão antes de cada sessão.
function Sync-Acordar($Config) {
    $gatilhos = @(New-GatilhosAcordar $Config)
    $id = @{ TaskPath = '\ModoEstudo\'; TaskName = 'Acordar' }
    if (-not $gatilhos) { Unregister-ScheduledTask @id -Confirm:$false -ErrorAction SilentlyContinue; return }
    $acao = New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\cmd.exe" -Argument '/c exit'
    $ajustes = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -WakeToRun
    $conta = New-ScheduledTaskPrincipal -UserId 'S-1-5-18' -LogonType ServiceAccount
    $null = Register-ScheduledTask @id -Action $acao -Trigger $gatilhos -Settings $ajustes -Principal $conta -Force -ErrorAction Stop
}

# Fecha os programas bloqueados assim que nascem, antes de a janela aparecer: ainda não há nada para salvar.
# O que já estava aberto quando o bloqueio começou nunca é fechado aqui: avisos.ps1 pede para você salvar antes.
# Roda à parte, 25 vezes por segundo; o laço principal só diz a ele o que está bloqueado.
Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.Diagnostics; using System.IO; using System.Runtime.InteropServices; using System.Text; using System.Threading;
public static class VigiaProgramas
{
    // Cada texto é um item da lista, com os programas dele separados por "|".
    public static volatile string[] Grupos = new string[0];
    static HashSet<string> conhecidos = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
    static readonly HashSet<int> anteriores = new HashSet<int>();
    static string registro;
    static readonly Dictionary<string, DateTime> anotados = new Dictionary<string, DateTime>(StringComparer.OrdinalIgnoreCase);

    public static void Iniciar(string arquivo)
    {
        registro = arquivo;
        new Thread(Vigiar) { IsBackground = true, Priority = ThreadPriority.AboveNormal }.Start();
    }
    static void Vigiar()
    {
        var ids = new int[4096]; var antes = new HashSet<int>(); var agora = new HashSet<int>(); string[] ultimos = null; int volta = 0;
        while (true)
        {
            Thread.Sleep(40);
            try
            {
                string[] nomes = Grupos;
                if (nomes.Length == 0) { ultimos = null; conhecidos.Clear(); anteriores.Clear(); continue; }
                // Listar os números é barato; os nomes só são lidos quando surge um processo, a lista muda ou a cada 2 segundos.
                int bytes; bool novo = nomes != ultimos || ++volta >= 50;
                if (EnumProcesses(ids, ids.Length * 4, out bytes))
                {
                    agora.Clear();
                    for (int i = 0; i < bytes / 4; i++) { agora.Add(ids[i]); if (!antes.Contains(ids[i])) novo = true; }
                    var troca = antes; antes = agora; agora = troca;
                }
                else novo = true;
                if (!novo) continue;
                ultimos = nomes; volta = 0;
                Passar(nomes);
            }
            catch { }
        }
    }
    static void Passar(string[] grupos)
    {
        var nomes = new HashSet<string>(string.Join("|", grupos).Split('|'), StringComparer.OrdinalIgnoreCase);
        var vivos = new Dictionary<int, string>();
        IntPtr foto = CreateToolhelp32Snapshot(2, 0);
        if (foto == (IntPtr)(-1)) return;
        try
        {
            var p = new Processo(); p.Tamanho = Marshal.SizeOf(typeof(Processo));
            for (bool ha = Process32First(foto, ref p); ha; ha = Process32Next(foto, ref p))
            {
                string nome = p.Arquivo.EndsWith(".exe", StringComparison.OrdinalIgnoreCase) ? p.Arquivo.Substring(0, p.Arquivo.Length - 4) : p.Arquivo;
                // Sessão 0 é dos serviços do Windows: nunca fecha nada de lá.
                int sessao;
                if (nomes.Contains(nome) && ProcessIdToSessionId(p.Id, out sessao) && sessao != 0) vivos[p.Id] = nome;
            }
        }
        finally { CloseHandle(foto); }

        // Nome que acabou de entrar no bloqueio: o que está vivo agora já estava aberto antes.
        foreach (var v in vivos) if (!conhecidos.Contains(v.Value)) anteriores.Add(v.Key);
        conhecidos = nomes;
        anteriores.IntersectWith(vivos.Keys);
        // Enquanto um item ainda tem algo aberto de antes, os outros processos dele também ficam: podem ser parte do mesmo trabalho.
        var poupados = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (string g in grupos)
        {
            string[] daqui = g.Split('|');
            foreach (int id in anteriores) if (Array.Exists(daqui, x => x.Equals(vivos[id], StringComparison.OrdinalIgnoreCase))) { poupados.UnionWith(daqui); break; }
        }
        foreach (var v in vivos)
        {
            if (poupados.Contains(v.Value)) continue;
            try { using (var alvo = Process.GetProcessById(v.Key)) { if (!alvo.ProcessName.Equals(v.Value, StringComparison.OrdinalIgnoreCase)) continue; alvo.Kill(); } } catch { continue; }
            Anotar(v.Value);
        }
    }
    // Um programa pode ter vários processos: anota uma vez a cada 2 segundos.
    static void Anotar(string nome)
    {
        DateTime agora = DateTime.Now, antes;
        if (anotados.TryGetValue(nome, out antes) && (agora - antes).TotalSeconds < 2) return;
        anotados[nome] = agora;
        for (int i = 0; i < 5; i++)
            try { File.AppendAllText(registro, agora.ToString("yyyy-MM-dd HH:mm:ss") + "  Fechado: " + nome + "\r\n", new UTF8Encoding(false)); return; } catch (IOException) { Thread.Sleep(15); }
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct Processo { public int Tamanho, Uso, Id; public IntPtr Pilha; public int Modulo, Linhas, Pai, Prioridade, Opcoes; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)] public string Arquivo; }
    [DllImport("kernel32.dll")] static extern IntPtr CreateToolhelp32Snapshot(int o, int id);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, EntryPoint = "Process32FirstW")] static extern bool Process32First(IntPtr f, ref Processo p);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, EntryPoint = "Process32NextW")] static extern bool Process32Next(IntPtr f, ref Processo p);
    [DllImport("kernel32.dll")] static extern bool ProcessIdToSessionId(int id, out int sessao);
    [DllImport("kernel32.dll", EntryPoint = "K32EnumProcesses")] static extern bool EnumProcesses(int[] ids, int tamanho, out int usados);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
}
'@

# O registro guarda só o dia de hoje. Reescreve o mesmo arquivo para manter a permissão dele.
function Clear-Registro {
    if (-not $log -or -not (Test-Path $log)) { return }
    $hoje = (Get-Date).ToString('yyyy-MM-dd')
    $linhas = @([IO.File]::ReadAllLines($log, [Text.Encoding]::UTF8) | Where-Object { $_.StartsWith($hoje) } | Select-Object -Last 2000)
    [IO.File]::WriteAllLines($log, [string[]]$linhas, (New-Object Text.UTF8Encoding $false))
}
$diaRegistro = ''

$config = Read-Config "$PSScriptRoot\config.json"
$versao = $null
$ultimoErro = ''
if (-not $Simular) { [VigiaProgramas]::Iniciar($log) }
while ($true) {
    if ($diaRegistro -ne (Get-Date).Date) { try { Clear-Registro; $diaRegistro = (Get-Date).Date } catch { } }

    # O painel pode ter salvado configurações novas. Se forem inválidas, mantém as atuais.
    $nova = Get-Versao $ConfigPath
    if ($nova -and $nova -ne $versao) {
        $versao = $nova
        try {
            $lida = Read-Config $ConfigPath
            $problema = Test-Config $lida
            if ($problema) { throw $problema }
            $config = $lida
            if (-not $Simular) { Sync-Acordar $config }
            Write-Registro 'Configurações carregadas'
        } catch { Write-Registro "ERRO nas configurações: $($_.Exception.Message)" }
    }

    $momento = if ($Agora) { [datetime]$Agora } else { Get-Date }
    # Se o painel estiver gravando neste instante, usa a última leitura.
    try { $controle = Read-Controle $ControlePath $momento } catch { }
    $estado = Get-Estado $config $momento $controle

    $sites = @()
    $programas = @()
    $grupos = @()
    if ($estado.Fase -in 'foco', 'pausa' -and -not (Test-Path (Get-Marca $ControlePath))) {
        foreach ($item in $config.bloqueios) {
            if (@($controle.liberados) -contains $item.id) { continue }
            if ($estado.Fase -eq 'pausa' -and $item.liberadoNaPausa) { continue }
            foreach ($s in $item.sites) { $sites += $s; if ($s -notlike 'www.*') { $sites += "www.$s" } }
            $programas += $item.programas
            if (@($item.programas).Count) { $grupos += $item.programas -join '|' }
        }
        $sites = @($sites | Select-Object -Unique)
    }

    try {
        if (Set-SitesBloqueados $sites $HostsPath) {
            if (-not $Simular) { Clear-DnsClientCache }
            Write-Registro "Fase $($estado.Fase): $($sites.Count) sites bloqueados"
        }
        $ultimoErro = ''
    } catch {
        if ($_.Exception.Message -ne $ultimoErro) {
            $ultimoErro = $_.Exception.Message
            Write-Registro "ERRO no hosts: $ultimoErro"
        }
    }

    if (-not $Simular) {
        $grupos = [string[]]@($grupos)
        if (($grupos -join '/') -ne ([VigiaProgramas]::Grupos -join '/')) { [VigiaProgramas]::Grupos = $grupos }
    }
    elseif ($programas) {
        foreach ($p in @(Get-Process -Name $programas -ErrorAction SilentlyContinue | Where-Object SessionId -ne 0)) { Write-Registro "Fecharia $($p.ProcessName)" }
    }

    if ($Agora) { break }
    Start-Sleep -Seconds 2
}
