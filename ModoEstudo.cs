// Janela do Modo Estudo: sem moldura, com o painel dentro. Compilado por Compilar.ps1.
using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

[assembly: System.Reflection.AssemblyTitle("Modo Estudo")]
[assembly: System.Reflection.AssemblyProduct("Modo Estudo")]
[assembly: System.Reflection.AssemblyVersion("2.0.0.0")]

static class Programa
{
    static string Ler(string base64) { return System.Text.Encoding.UTF8.GetString(Convert.FromBase64String(base64)); }

    [STAThread]
    static void Main(string[] args)
    {
        // Avisos rodam à parte: ModoEstudo.exe --aviso <título> <texto> [--insistente] [--plano <porta>] [--fechar <porta>], textos em base64.
        if (args.Length >= 3 && args[0] == "--aviso")
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            int plano = Array.IndexOf(args, "--plano"), portaPlano = 0;
            if (plano > 0 && plano + 1 < args.Length) int.TryParse(args[plano + 1], out portaPlano);
            int fechar = Array.IndexOf(args, "--fechar"), portaFechar = 0;
            if (fechar > 0 && fechar + 1 < args.Length) int.TryParse(args[fechar + 1], out portaFechar);
            Application.Run(new Aviso(Ler(args[1]), Ler(args[2]), Array.IndexOf(args, "--insistente") > 0, portaPlano, portaFechar));
            return;
        }

        // O personagem no canto da tela também roda à parte: ModoEstudo.exe --espectro <porta>.
        if (args.Length >= 2 && args[0] == "--espectro")
        {
            int portaEspectro; bool unico;
            if (!int.TryParse(args[1], out portaEspectro)) return;
            using (new Mutex(true, "ModoEstudo.Espectro." + portaEspectro, out unico))
            {
                if (!unico) return;
                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);
                Application.Run(new Espectro(portaEspectro));
            }
            return;
        }

        // O ícone perto do relógio: ModoEstudo.exe --bandeja <porta>.
        if (args.Length >= 2 && args[0] == "--bandeja")
        {
            int portaBandeja; bool unica;
            if (!int.TryParse(args[1], out portaBandeja)) return;
            using (new Mutex(true, "ModoEstudo.Bandeja." + portaBandeja, out unica))
            {
                if (!unica) return;
                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);
                Application.Run(new Bandeja(portaBandeja));
            }
            return;
        }

        // --porta e --dados existem para testes.
        int porta = 8791;
        string dados = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "ModoEstudo");
        bool sessao = false;
        for (int i = 0; i < args.Length; i++)
        {
            if (args[i] == "--sessao") sessao = true;
            else if (args[i] == "--porta" && i + 1 < args.Length) int.TryParse(args[++i], out porta);
            else if (args[i] == "--dados" && i + 1 < args.Length) dados = args[++i];
        }

        // Uma janela só: abrir de novo traz a que já existe para a frente.
        bool primeira;
        using (var chamada = new EventWaitHandle(false, EventResetMode.AutoReset, "ModoEstudo.Mostrar." + porta, out primeira))
        {
            if (!primeira) { chamada.Set(); return; }
            if (porta == 8791) try { Encerramento.Desfazer(); } catch (Exception) { }   // sem isso, a janela só mostra "Conectando"
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            using (var encerrar = Encerramento.Sinal(porta)) Application.Run(new Janela(porta, dados, sessao, chamada, encerrar));
        }
    }
}

class Janela : Form
{
    const int BordaDeCima = 4;
    static readonly Color Fundo = Color.FromArgb(10, 10, 12);

    readonly string endereco;
    readonly string pastaDados;
    readonly WebView2 web = new WebView2();
    readonly Label espera = new Label();
    readonly System.Windows.Forms.Timer tentar = new System.Windows.Forms.Timer();
    readonly RegisteredWaitHandle registro, fim;

    bool telaCheia;
    bool acertando;
    FormWindowState estadoVisto = FormWindowState.Normal;
    Size tamanhoNormal;
    FormWindowState estadoAntes;
    Rectangle lugarAntes;

    public Janela(int porta, string dados, bool sessao, EventWaitHandle chamada, EventWaitHandle encerrar)
    {
        endereco = "http://localhost:" + porta + "/";
        pastaDados = dados;

        Text = "Modo Estudo";
        Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        BackColor = Fundo;
        StartPosition = FormStartPosition.CenterScreen;
        float escala = DeviceDpi / 96f;
        Rectangle area = Screen.PrimaryScreen.WorkingArea;
        MinimumSize = new Size((int)(420 * escala), (int)(560 * escala));
        Size = new Size(Math.Min((int)(1180 * escala), area.Width), Math.Min((int)(780 * escala), area.Height));
        Padding = new Padding(0, BordaDeCima, 0, 0);
        if (sessao) WindowState = FormWindowState.Maximized;

        espera.Text = "Iniciando…";
        espera.ForeColor = Color.FromArgb(141, 143, 150);
        espera.Font = new Font("Segoe UI", 11f);
        espera.TextAlign = ContentAlignment.MiddleCenter;
        espera.Dock = DockStyle.Fill;
        web.Dock = DockStyle.Fill;
        web.DefaultBackgroundColor = Fundo;
        web.Visible = false;
        Controls.Add(web);
        Controls.Add(espera);

        tentar.Interval = 2000;
        tentar.Tick += delegate { tentar.Stop(); web.CoreWebView2.Navigate(endereco); };

        registro = ThreadPool.RegisterWaitForSingleObject(chamada, delegate
        {
            try { BeginInvoke((Action)TrazerParaFrente); } catch (InvalidOperationException) { }
        }, null, -1, false);

        fim = ThreadPool.RegisterWaitForSingleObject(encerrar, delegate
        {
            try { BeginInvoke((Action)Close); } catch (InvalidOperationException) { }
        }, null, -1, true);

        Load += async delegate
        {
            try
            {
                var ambiente = await CoreWebView2Environment.CreateAsync(null, pastaDados, new CoreWebView2EnvironmentOptions(null, "pt-BR"));
                await web.EnsureCoreWebView2Async(ambiente);
                Configurar(web.CoreWebView2);
                web.CoreWebView2.Navigate(endereco);
            }
            catch (Exception erro)
            {
                espera.Text = Idioma.T("Não foi possível abrir a janela.") + "\n" + erro.Message;
            }
        };
        FormClosed += delegate { registro.Unregister(null); fim.Unregister(null); };
    }

    void Configurar(CoreWebView2 nucleo)
    {
        var s = nucleo.Settings;
        s.AreDefaultContextMenusEnabled = false;
        s.AreDevToolsEnabled = false;
        s.IsStatusBarEnabled = false;
        s.AreBrowserAcceleratorKeysEnabled = false;
        s.IsSwipeNavigationEnabled = false;

        // A janela só mostra o painel. Qualquer outro link abre no navegador padrão.
        nucleo.NavigationStarting += (o, e) =>
        {
            if (!e.Uri.StartsWith(endereco, StringComparison.OrdinalIgnoreCase)) { e.Cancel = true; AbrirFora(e.Uri); }
        };
        nucleo.NewWindowRequested += (o, e) => { e.Handled = true; AbrirFora(e.Uri); };
        nucleo.NavigationCompleted += (o, e) =>
        {
            if (e.IsSuccess)
            {
                web.Visible = true;
                espera.Visible = false;
                AvisarEstado();
            }
            else if (e.WebErrorStatus != CoreWebView2WebErrorStatus.OperationCanceled)
            {
                espera.Text = Idioma.T("Conectando ao Modo Estudo…") + "\n" + Idioma.T("Ele religa sozinho em até 5 minutos.");
                tentar.Start();
            }
        };
        nucleo.DocumentTitleChanged += delegate { Text = nucleo.DocumentTitle; };
        nucleo.ContainsFullScreenElementChanged += delegate { MudarTelaCheia(nucleo.ContainsFullScreenElement); };
        nucleo.WebMessageReceived += (o, e) =>
        {
            string pedido = e.TryGetWebMessageAsString();
            // Fora do evento: arrastar prende a thread até soltar o mouse.
            BeginInvoke((Action)(() => Atender(pedido)));
        };
    }

    void Atender(string pedido)
    {
        if (pedido == "minimizar") WindowState = FormWindowState.Minimized;
        else if (pedido == "fechar") Close();
        else if (pedido == "atalho:ligar")
            // Ctrl+Alt+D vale em qualquer programa, só enquanto houver sessão.
            Dizer(RegisterHotKey(Handle, 1, 0x4003, (int)Keys.D) ? "atalho:pronto" : "atalho:ocupado");
        else if (pedido == "atalho:desligar") UnregisterHotKey(Handle, 1);
        else if (pedido == "expandir" && !telaCheia)
            WindowState = WindowState == FormWindowState.Maximized ? FormWindowState.Normal : FormWindowState.Maximized;
        else if (pedido == "arrastar" && !telaCheia)
        {
            ReleaseCapture();
            SendMessage(Handle, 0xA1, (IntPtr)2, IntPtr.Zero);   // WM_NCLBUTTONDOWN na barra de título
        }
    }

    static void AbrirFora(string link)
    {
        Uri uri;
        if (Uri.TryCreate(link, UriKind.Absolute, out uri) && (uri.Scheme == "https" || uri.Scheme == "http"))
            Process.Start(uri.AbsoluteUri);
    }

    void TrazerParaFrente()
    {
        if (WindowState == FormWindowState.Minimized) ShowWindow(Handle, 9);
        TopMost = true;
        TopMost = false;
        Activate();
    }

    void MudarTelaCheia(bool ligar)
    {
        if (ligar == telaCheia) return;
        if (ligar)
        {
            estadoAntes = WindowState;
            WindowState = FormWindowState.Normal;
            lugarAntes = Bounds;
            telaCheia = true;
            Padding = Padding.Empty;
            Bounds = Screen.FromHandle(Handle).Bounds;
            RefazerMoldura();
        }
        else
        {
            telaCheia = false;
            Padding = new Padding(0, BordaDeCima, 0, 0);
            Bounds = lugarAntes;
            RefazerMoldura();
            WindowState = estadoAntes;
        }
    }

    void Dizer(string texto) { if (web.CoreWebView2 != null) web.CoreWebView2.PostWebMessageAsString(texto); }

    void AvisarEstado() { Dizer(WindowState == FormWindowState.Maximized ? "maximizada" : "normal"); }

    protected override void OnResize(EventArgs e)
    {
        base.OnResize(e);
        // Sem barra de título, o WinForms erra a altura ao restaurar: devolve o tamanho guardado.
        if (WindowState == FormWindowState.Normal && !telaCheia && !acertando)
        {
            if (estadoVisto == FormWindowState.Normal || tamanhoNormal.IsEmpty) tamanhoNormal = Size;
            else
            {
                acertando = true;
                BeginInvoke((Action)(() => { if (WindowState == FormWindowState.Normal && !telaCheia) Size = tamanhoNormal; acertando = false; }));
            }
        }
        estadoVisto = WindowState;
        if (WindowState != FormWindowState.Minimized) AvisarEstado();
    }

    protected override void OnHandleCreated(EventArgs e)
    {
        base.OnHandleCreated(e);
        int sim = 1, borda = 0x00262322;                     // cor em BGR
        DwmSetWindowAttribute(Handle, 20, ref sim, 4);       // moldura escura
        DwmSetWindowAttribute(Handle, 34, ref borda, 4);     // cor da borda no Windows 11
        RefazerMoldura();
    }

    void RefazerMoldura() { SetWindowPos(Handle, IntPtr.Zero, 0, 0, 0, 0, 0x37); }

    protected override void WndProc(ref Message m)
    {
        if (m.Msg == 0x312) { Captura.Abrir(texto => Dizer("distracao:" + texto)); return; }
        // Tira a barra de título e mantém o resto: sombra, encaixe nas bordas e redimensionar.
        if (m.Msg == 0x83 && m.WParam != IntPtr.Zero)
        {
            if (telaCheia) { m.Result = IntPtr.Zero; return; }
            int topo = Marshal.ReadInt32(m.LParam, 4);
            base.WndProc(ref m);
            if (IsZoomed(Handle)) topo += GetSystemMetrics(33) + GetSystemMetrics(92);
            Marshal.WriteInt32(m.LParam, 4, topo);
            return;
        }
        base.WndProc(ref m);
        // A faixa fina no alto serve para redimensionar por cima.
        if (m.Msg == 0x84 && (int)m.Result == 1 && !telaCheia && !IsZoomed(Handle)) m.Result = (IntPtr)12;
    }

    [DllImport("user32.dll")] static extern bool RegisterHotKey(IntPtr j, int id, int modificadores, int tecla);
    [DllImport("user32.dll")] static extern bool UnregisterHotKey(IntPtr j, int id);
    [DllImport("user32.dll")] static extern bool ReleaseCapture();
    [DllImport("user32.dll")] static extern IntPtr SendMessage(IntPtr j, int m, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr j, int modo);
    [DllImport("user32.dll")] static extern bool IsZoomed(IntPtr j);
    [DllImport("user32.dll")] static extern int GetSystemMetrics(int i);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr j, IntPtr depois, int x, int y, int l, int a, uint f);
    [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr j, int atributo, ref int valor, int tamanho);
}
