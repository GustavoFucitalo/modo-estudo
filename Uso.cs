// Olha a janela da frente: sai de site bloqueado que ainda abre e nota o uso do que está desbloqueado.
// O arquivo hosts só barra conexões novas; uma aba que já estava aberta continuaria funcionando.
// O endereço lido no navegador só é comparado com a lista: não é guardado nem enviado.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Automation;

class Item { public string Nome; public string[] Programas, Sites; }

class Uso
{
    static readonly string[] Navegadores = { "chrome", "msedge", "firefox", "brave", "opera", "vivaldi" };

    public volatile Item[] Livres = new Item[0];
    public volatile Item[] Proibidos = new Item[0];
    // Só olha o título e o endereço das abas com a sua permissão.
    public volatile bool Navegador;
    // Quantas vezes já saiu de um site bloqueado.
    public volatile int Barradas;
    // Nome do item desbloqueado em uso, ou vazio.
    public volatile string Atual = "";

    IntPtr janela;
    AutomationElement barra;
    string tituloLido = "", enderecoLido = "";
    int insistencia;
    DateTime saiuEm, esperaAte;
    IntPtr saiuDe;

    // Roda à parte porque um navegador ocupado pode demorar a responder.
    public void Iniciar()
    {
        new Thread(() => { while (true) { try { Atual = Livres.Length + Proibidos.Length == 0 ? "" : Procurar(Livres, Proibidos); } catch { Atual = ""; } Thread.Sleep(Proibidos.Length > 0 ? 250 : 1000); } }) { IsBackground = true }.Start();
    }

    string Procurar(Item[] livres, Item[] proibidos)
    {
        IntPtr j = GetForegroundWindow();
        uint id, idSaida = 0; GetWindowThreadProcessId(j, out id);
        // Pediu para sair da página e ela não saiu: o navegador está perguntando, porque há algo não enviado.
        // Não aperta mais nada e dá um minuto para você salvar.
        if (saiuDe != IntPtr.Zero && (DateTime.Now - saiuEm).TotalMinutes < 1) GetWindowThreadProcessId(saiuDe, out idSaida);
        if (idSaida != 0 && idSaida == id && (j != saiuDe || !IsWindowEnabled(j))) { esperaAte = DateTime.Now.AddMinutes(1); return ""; }
        string programa; using (var p = Process.GetProcessById((int)id)) programa = p.ProcessName;
        foreach (var l in livres) if (Array.Exists(l.Programas, x => x.Equals(programa, StringComparison.OrdinalIgnoreCase))) return l.Nome;
        if (!Navegador || !Array.Exists(Navegadores, x => x.Equals(programa, StringComparison.OrdinalIgnoreCase))) return "";

        var t = new StringBuilder(400); GetWindowText(j, t, 400);
        string titulo = t.ToString(), endereco = Endereco(j, titulo);
        if (Achar(proibidos, endereco, titulo) != "") { if (j != saiuDe || DateTime.Now >= esperaAte) Sair(j); return ""; }
        if (j == saiuDe) { saiuDe = IntPtr.Zero; esperaAte = DateTime.MinValue; }   // saiu mesmo
        return Achar(livres, endereco, titulo);
    }

    static string Achar(Item[] itens, string endereco, string titulo)
    {
        foreach (var i in itens) if (endereco != "" ? DoSite(endereco, i.Sites) : i.Sites.Length > 0 && TituloDe(titulo, i.Nome)) return i.Nome;
        return "";
    }

    // Leva a aba para uma página em branco, sem fechá-la. Se não der (tela cheia, site instalado como app), fecha a aba.
    void Sair(IntPtr j)
    {
        insistencia = (DateTime.Now - saiuEm).TotalSeconds < 3 ? insistencia + 1 : 0;
        saiuEm = DateTime.Now; saiuDe = j;
        if (insistencia == 0) Barradas++;
        bool trocou = false;
        if (barra != null && insistencia < 2)
            try
            {
                barra.SetFocus();
                ((ValuePattern)barra.GetCurrentPattern(ValuePattern.Pattern)).SetValue("about:blank");
                if (GetForegroundWindow() != j) return;
                if (barra.Current.HasKeyboardFocus) { Tecla(13); trocou = true; }
            }
            catch { barra = null; }
        if (!trocou && GetForegroundWindow() == j) { keybd_event(17, 0, 0, IntPtr.Zero); Tecla(87); keybd_event(17, 0, 2, IntPtr.Zero); }
        tituloLido = enderecoLido = "";
        Thread.Sleep(400);
    }

    static void Tecla(byte t) { keybd_event(t, 0, 0, IntPtr.Zero); keybd_event(t, 0, 2, IntPtr.Zero); }

    // Vídeo em tela cheia esconde a barra, e quem digita nela ainda não saiu da página: vale o último endereço desse título.
    string Endereco(IntPtr j, string titulo)
    {
        if (j != janela) { janela = j; barra = null; tituloLido = enderecoLido = ""; }
        try
        {
            if (barra == null) barra = Barra(j);
            if (barra != null && !barra.Current.HasKeyboardFocus)
            {
                string v = ((ValuePattern)barra.GetCurrentPattern(ValuePattern.Pattern)).Current.Value;
                if (!string.IsNullOrEmpty(v)) { tituloLido = titulo; enderecoLido = v; return v; }
            }
        }
        catch { barra = null; }
        return titulo == tituloLido ? enderecoLido : "";
    }

    // A barra de endereço é o primeiro campo de texto fora da página.
    static AutomationElement Barra(IntPtr j)
    {
        var fila = new Queue<AutomationElement>(); fila.Enqueue(AutomationElement.FromHandle(j));
        var anda = TreeWalker.ControlViewWalker;
        for (int vistos = 0; fila.Count > 0 && vistos < 400; )
            for (var e = anda.GetFirstChild(fila.Dequeue()); e != null && vistos < 400; e = anda.GetNextSibling(e), vistos++)
            {
                var tipo = e.Current.ControlType; object valor;
                if (tipo == ControlType.Document) continue;
                if (tipo == ControlType.Edit && e.TryGetCurrentPattern(ValuePattern.Pattern, out valor)) return e;
                fila.Enqueue(e);
            }
        return null;
    }

    public static bool DoSite(string endereco, string[] sites)
    {
        var m = Regex.Match(endereco.Trim(), @"^(?:https?://)?(?:www\.)?([a-z0-9.-]+\.[a-z]+)(?::\d+)?(?:[/?#]|$)", RegexOptions.IgnoreCase);
        return m.Success && Array.Exists(sites, s => s.Equals(m.Groups[1].Value, StringComparison.OrdinalIgnoreCase));
    }

    // Sem barra de endereço (site instalado como app): "(3) Título - Nome do site - Google Chrome".
    public static bool TituloDe(string titulo, string nome)
    {
        string t = Regex.Replace(titulo, @"\s+[-–—]\s+(Google Chrome|Microsoft.? Edge|Mozilla Firefox|Brave|Opera|Vivaldi)$", "", RegexOptions.IgnoreCase);
        return Regex.IsMatch(t, @"(^|[-–—•]\s+)(\(\d+\)\s+)?" + Regex.Escape(nome) + "$", RegexOptions.IgnoreCase);
    }

    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool IsWindowEnabled(IntPtr j);
    [DllImport("user32.dll")] static extern void keybd_event(byte tecla, byte codigo, uint opcoes, IntPtr extra);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr j, out uint p);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr j, StringBuilder s, int n);
}
