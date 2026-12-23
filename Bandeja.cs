// O ícone perto do relógio: abre o app e é por onde ele se encerra por completo.
// Roda à parte, aberto por avisos.ps1: ModoEstudo.exe --bandeja <porta>.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Net;
using System.Text;
using System.Threading;
using System.Web.Script.Serialization;
using System.Windows.Forms;

// Encerrar por completo: um sinal que a janela e o Espectro escutam, e uma marca em disco que
// segura os avisos e o bloqueio até você abrir o app ou entrar de novo no Windows.
static class Encerramento
{
    public static EventWaitHandle Sinal(int porta) { return new EventWaitHandle(false, EventResetMode.ManualReset, "ModoEstudo.Encerrar." + porta); }

    // Abrir o app desfaz o encerramento. O PowerShell roda sem janela, como na tarefa agendada.
    public static void Desfazer()
    {
        string marca = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData), @"ModoEstudo\encerrado");
        if (!File.Exists(marca)) return;
        File.Delete(marca);
        string sistema = Environment.GetFolderPath(Environment.SpecialFolder.System), avisos = Path.Combine(Path.GetDirectoryName(Application.ExecutablePath), "avisos.ps1");
        Process.Start(new ProcessStartInfo(Path.Combine(sistema, "conhost.exe"), "--headless \"" + Path.Combine(sistema, @"WindowsPowerShell\v1.0\powershell.exe") + "\" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File \"" + avisos + "\"") { UseShellExecute = false, CreateNoWindow = true });
    }
}

class Bandeja : ApplicationContext
{
    readonly int porta;
    readonly NotifyIcon icone = new NotifyIcon();
    bool perguntando;

    public Bandeja(int porta)
    {
        this.porta = porta;
        var menu = new ContextMenuStrip { Renderer = new ToolStripProfessionalRenderer(new Cores()) { RoundedEdges = false }, ShowImageMargin = false, BackColor = Cores.Plano, ForeColor = Cores.Claro, Font = new Font("Segoe UI", 9.5f) };
        var abrir = new ToolStripMenuItem(Idioma.T("Abrir Modo Estudo"), null, delegate { Abrir(); }); abrir.Font = new Font(menu.Font, FontStyle.Bold);
        var encerrar = new ToolStripMenuItem(Idioma.T("Encerrar…"), null, delegate { Encerrar(); });
        foreach (var i in new[] { abrir, encerrar }) { i.ForeColor = Cores.Claro; i.Padding = new Padding(4, 5, 4, 5); }
        menu.Items.Add(abrir); menu.Items.Add(new ToolStripSeparator()); menu.Items.Add(encerrar);
        menu.Opening += delegate { abrir.Text = Idioma.T("Abrir Modo Estudo"); encerrar.Text = Idioma.T("Encerrar…"); };   // o idioma pode ter mudado
        icone.Icon = new Icon(Icon.ExtractAssociatedIcon(Application.ExecutablePath), SystemInformation.SmallIconSize);
        icone.Text = "Modo Estudo";
        icone.ContextMenuStrip = menu;
        icone.MouseClick += (o, e) => { if (e.Button == MouseButtons.Left) Abrir(); };
        icone.Visible = true;
    }

    void Abrir() { try { Process.Start(Application.ExecutablePath, porta == 8791 ? "" : "--porta " + porta); } catch (System.ComponentModel.Win32Exception) { } }

    void Encerrar()
    {
        if (perguntando) return;
        perguntando = true;
        try
        {
            string fase = "";
            try { fase = Convert.ToString(((Dictionary<string, object>)new JavaScriptSerializer().DeserializeObject(Pedir("GET", "espectro")))["fase"]); } catch (WebException) { }
            bool sessao = fase == "foco" || fase == "pausa" || fase == "pausada";
            using (var p = new Pergunta(sessao ? Idioma.T("Encerrar no meio da sessão?") : Idioma.T("Encerrar o Modo Estudo?"),
                (sessao ? Idioma.T("A sessão é cancelada, não conta como feita e tudo fica liberado.") : Idioma.T("Os avisos e os bloqueios param, inclusive os das próximas sessões.")) + "\n\n" + Idioma.T("Ele volta quando você abrir o app ou entrar de novo no Windows.")))
                if (p.ShowDialog() != DialogResult.OK) return;
            try { Pedir("POST", "encerrar"); }
            catch (WebException) { icone.ShowBalloonTip(5000, Idioma.T("Não consegui encerrar"), Idioma.T("Os controles não estão respondendo. Tente de novo em instantes."), ToolTipIcon.None); return; }
            using (var sinal = Encerramento.Sinal(porta)) { sinal.Set(); Thread.Sleep(300); }
            icone.Visible = false;
            ExitThread();
        }
        finally { perguntando = false; }
    }

    string Pedir(string metodo, string rota)
    {
        var p = (HttpWebRequest)WebRequest.Create("http://localhost:" + porta + "/" + rota);
        p.Method = metodo; p.Proxy = null; p.Timeout = 5000; p.Headers["X-Modo-Estudo"] = "1";
        if (metodo == "POST") { byte[] b = Encoding.UTF8.GetBytes("{}"); p.ContentLength = b.Length; using (var s = p.GetRequestStream()) s.Write(b, 0, b.Length); }
        using (var r = p.GetResponse()) using (var l = new StreamReader(r.GetResponseStream(), Encoding.UTF8)) return l.ReadToEnd();
    }

    protected override void Dispose(bool tudo) { if (tudo) icone.Dispose(); base.Dispose(tudo); }
}

class Cores : ProfessionalColorTable
{
    public static readonly Color Plano = Color.FromArgb(20, 20, 24), Claro = Color.FromArgb(233, 233, 236), Realce = Color.FromArgb(44, 45, 52);
    public override Color ToolStripDropDownBackground { get { return Plano; } }
    public override Color MenuBorder { get { return Realce; } }
    public override Color MenuItemBorder { get { return Realce; } }
    public override Color MenuItemSelected { get { return Realce; } }
    public override Color SeparatorDark { get { return Realce; } }
    public override Color SeparatorLight { get { return Plano; } }
}

// A confirmação. O botão em destaque, o Enter e o Esc são sempre "Voltar".
class Pergunta : Form
{
    public Pergunta(string titulo, string texto)
    {
        float k = DeviceDpi / 96f; Func<int, int> px = n => (int)Math.Round(n * k);
        Text = "Modo Estudo"; AccessibleDescription = titulo + " " + texto;
        FormBorderStyle = FormBorderStyle.None; StartPosition = FormStartPosition.CenterScreen; TopMost = true;
        Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); BackColor = Aviso.Fundo; KeyPreview = true;
        int largura = px(440), margem = px(32), util = largura - 2 * margem;
        var t = new Label { Text = titulo, ForeColor = Cores.Claro, Font = new Font("Segoe UI Semibold", px(20), GraphicsUnit.Pixel), Location = new Point(margem, px(30)), MaximumSize = new Size(util, 0), AutoSize = true };
        Controls.Add(t);
        var x = new Label { Text = texto, ForeColor = Aviso.Suave, Font = new Font("Segoe UI", px(15), GraphicsUnit.Pixel), Location = new Point(margem, t.Top + t.PreferredHeight + px(12)), MaximumSize = new Size(util, 0), AutoSize = true };
        Controls.Add(x);
        int y = x.Top + x.PreferredHeight + px(24);
        var voltar = Botao(Idioma.T("Voltar"), DialogResult.Cancel, Cores.Claro, Aviso.Fundo, new Rectangle(margem, y, px(110), px(40)), px(15));
        var sim = Botao(Idioma.T("Sim, encerrar"), DialogResult.OK, Aviso.Fundo, Aviso.Suave, new Rectangle(margem + px(120), y, px(140), px(40)), px(15));
        Controls.Add(voltar); Controls.Add(sim);
        AcceptButton = voltar; CancelButton = voltar; ActiveControl = voltar;
        ClientSize = new Size(largura, y + px(40) + px(30));
        Shown += delegate { Aviso.Moldura(Handle); Activate(); };
    }

    static Button Botao(string texto, DialogResult r, Color fundo, Color letra, Rectangle onde, int fonte)
    {
        var b = new Button { Text = texto, DialogResult = r, BackColor = fundo, ForeColor = letra, Bounds = onde, FlatStyle = FlatStyle.Flat, Font = new Font("Segoe UI", fonte, GraphicsUnit.Pixel), Cursor = Cursors.Hand };
        b.FlatAppearance.BorderSize = 0; b.FlatAppearance.MouseOverBackColor = fundo == Aviso.Fundo ? Cores.Realce : Color.White;
        return b;
    }
}
