// Aviso no centro da tela. Fica por cima de tudo, mas nunca toma o foco do teclado.
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.IO;
using System.Media;
using System.Net;
using System.Runtime.InteropServices;
using System.Windows.Forms;

class Aviso : Form
{
    const string Nome = "Modo Estudo: aviso";
    const int DuracaoMs = 7000;

    internal static readonly Color Fundo = Color.FromArgb(10, 10, 12);
    static readonly Color FundoCampo = Color.FromArgb(26, 26, 31);
    static readonly Color Claro = Color.FromArgb(233, 233, 236);
    internal static readonly Color Suave = Color.FromArgb(160, 162, 170);
    static readonly Color Sinal = Color.FromArgb(226, 194, 94);

    readonly string titulo;
    string texto;
    readonly int portaPlano, portaFechar;
    readonly TextBox campo;
    readonly bool insistente;
    readonly float escala;
    readonly Font fonteTitulo, fonteTexto, fonteBotao;
    readonly Timer relogio = new Timer();
    readonly Penumbra penumbra;
    readonly Bitmap fundoComLuz;
    Rectangle areaTitulo, areaTexto, areaCampo, areaBotao, areaDepois;
    int restanteMs = DuracaoMs;
    int ultimoTique;
    bool saindo, sobreBotao, sobreDepois, planoSalvo;

    // Insistente: escurece a tela e espera o clique. Comum: some sozinho.
    // Com portaPlano, também pergunta o plano da sessão e o entrega ao servidor local.
    // Com portaFechar, pergunta se já pode fechar os apps bloqueados que estavam abertos.
    public Aviso(string titulo, string texto, bool insistente, int portaPlano, int portaFechar = 0)
    {
        this.titulo = titulo;
        this.texto = texto;
        this.insistente = insistente;
        this.portaPlano = portaPlano;
        this.portaFechar = portaFechar;

        // Um aviso por vez: o novo substitui o anterior.
        IntPtr anterior = FindWindow(null, Nome);
        if (anterior != IntPtr.Zero) PostMessage(anterior, 0x10, IntPtr.Zero, IntPtr.Zero);

        Text = Nome;
        AccessibleName = titulo + ". " + texto;
        AccessibleRole = AccessibleRole.Alert;
        FormBorderStyle = FormBorderStyle.None;
        ShowInTaskbar = false;
        TopMost = true;
        StartPosition = FormStartPosition.Manual;
        BackColor = Fundo;
        DoubleBuffered = true;
        Opacity = 0;

        escala = DeviceDpi / 96f;
        fonteTitulo = new Font("Bahnschrift Light", Px(34), GraphicsUnit.Pixel);
        fonteTexto = new Font("Segoe UI", Px(16), GraphicsUnit.Pixel);
        fonteBotao = new Font("Segoe UI Semibold", Px(15), GraphicsUnit.Pixel);

        int largura = Px(540), margem = Px(48), util = largura - 2 * margem, y = Px(96);
        using (var g = CreateGraphics())
        {
            int alto = (int)Math.Ceiling(g.MeasureString(titulo, fonteTitulo, util, Centro).Height);
            areaTitulo = new Rectangle(margem, y, util, alto);
            y += alto + Px(8);
            alto = (int)Math.Ceiling(g.MeasureString(texto, fonteTexto, util, Centro).Height);
            areaTexto = new Rectangle(margem, y, util, alto);
            y += alto;
        }
        if (insistente && portaPlano > 0)
        {
            y += Px(26);
            areaCampo = new Rectangle(margem, y, util, Px(46));
            y += Px(46);
            campo = new TextBox();
            PrepararCampo(campo, areaCampo, fonteTexto, Idioma.T("O que você quer terminar hoje?"), Px(14));
            // O aviso não toma o teclado sozinho: só quando você clica para escrever.
            campo.MouseDown += delegate { ReceberTeclado(); };
            campo.TextChanged += delegate { Invalidate(areaBotao); };
            campo.KeyDown += (o, e) => { if (e.KeyCode == Keys.Enter) { e.SuppressKeyPress = true; Confirmar(); } };
            Controls.Add(campo);
        }
        if (insistente)
        {
            y += Px(28);
            areaBotao = new Rectangle((largura - Px(150)) / 2, y, Px(150), Px(40));
            if (portaFechar > 0)
            {
                areaBotao = new Rectangle(largura / 2 - Px(170), y, Px(150), Px(40));
                areaDepois = new Rectangle(largura / 2, y, Px(170), Px(40));
            }
            y += Px(40);
        }
        Size = new Size(largura, y + Px(40));
        fundoComLuz = Iluminar(Width, Height);

        Rectangle tela = Screen.FromPoint(Cursor.Position).Bounds;
        Location = new Point(tela.X + (tela.Width - Width) / 2, tela.Y + (tela.Height - Height) / 2);
        if (insistente) penumbra = new Penumbra(tela);

        relogio.Interval = 15;
        relogio.Tick += delegate { Avancar(); };
    }

    internal static void PrepararCampo(TextBox campo, Rectangle area, Font fonte, string pergunta, int margem)
    {
        campo.BorderStyle = BorderStyle.None;
        campo.BackColor = FundoCampo;
        campo.ForeColor = Claro;
        campo.Font = fonte;
        campo.MaxLength = 120;
        campo.AccessibleName = pergunta;
        campo.SetBounds(area.X + margem, area.Y + (area.Height - campo.PreferredHeight) / 2, area.Width - 2 * margem, campo.PreferredHeight);
        campo.HandleCreated += delegate { SendMessage(campo.Handle, 0x1501, (IntPtr)1, pergunta); };   // texto de exemplo
    }

    internal static void Moldura(IntPtr janela)
    {
        int cantos = 2, borda = 0x002C2726;
        DwmSetWindowAttribute(janela, 33, ref cantos, 4);
        DwmSetWindowAttribute(janela, 34, ref borda, 4);
    }

    void ReceberTeclado()
    {
        SetWindowLong(Handle, -20, GetWindowLong(Handle, -20) & ~0x08000000);
        Activate();
        campo.Focus();
    }

    void Confirmar()
    {
        if (portaFechar > 0 ? Enviar(portaFechar, new { acao = "fechar" }) : GuardarPlano()) { saindo = true; return; }
        texto = portaFechar > 0 ? Idioma.T("Não consegui fechar. Feche você mesmo, por favor.") : Idioma.T("Não consegui guardar o plano. Tente de novo.");
        Invalidate();
    }

    bool GuardarPlano()
    {
        if (campo == null || planoSalvo || campo.Text.Trim() == "") return true;
        return planoSalvo = Enviar(portaPlano, new { acao = "planejar", plano = campo.Text.Trim() });
    }

    static bool Enviar(int porta, object comando)
    {
        try
        {
            var json = new System.Web.Script.Serialization.JavaScriptSerializer().Serialize(comando);
            byte[] corpo = System.Text.Encoding.UTF8.GetBytes(json);
            var pedido = (HttpWebRequest)WebRequest.Create("http://localhost:" + porta + "/acao");
            pedido.Method = "POST";
            pedido.Proxy = null;
            pedido.Timeout = 4000;
            pedido.ContentType = "application/json";
            pedido.Headers["X-Modo-Estudo"] = "1";
            pedido.ContentLength = corpo.Length;
            using (var saida = pedido.GetRequestStream()) saida.Write(corpo, 0, corpo.Length);
            using (pedido.GetResponse()) { }
            return true;
        }
        catch (WebException) { return false; }
    }

    // Se a sessão começar enquanto você escreve, o que já foi escrito é guardado.
    protected override void OnFormClosing(FormClosingEventArgs e)
    {
        GuardarPlano();
        base.OnFormClosing(e);
    }

    int Px(int n) { return (int)Math.Round(n * escala); }

    static readonly StringFormat Centro = new StringFormat { Alignment = StringAlignment.Center };

    protected override bool ShowWithoutActivation { get { return true; } }

    protected override CreateParams CreateParams
    {
        get
        {
            var p = base.CreateParams;
            p.ExStyle |= 0x08000000 | 0x80;   // não ativa e não aparece no Alt+Tab
            p.ClassStyle |= 0x20000;          // sombra
            return p;
        }
    }

    protected override void OnLoad(EventArgs e)
    {
        base.OnLoad(e);
        Moldura(Handle);
        // O WinForms ignora TopMost em janelas que não tomam o foco: pede direto ao Windows.
        if (penumbra != null) { penumbra.Show(); PorCima(penumbra); }
        PorCima(this);
        ultimoTique = Environment.TickCount;
        relogio.Start();
        Tocar();
    }

    static void PorCima(Form f) { SetWindowPos(f.Handle, (IntPtr)(-1), 0, 0, 0, 0, 0x13); }

    static void Tocar()
    {
        string som = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), @"Media\Windows Notify Calendar.wav");
        try { if (File.Exists(som)) new SoundPlayer(som).Play(); }
        catch (InvalidOperationException) { }
    }

    void Avancar()
    {
        int agora = Environment.TickCount, passou = agora - ultimoTique;
        ultimoTique = agora;

        double opacidade = Math.Max(0, Math.Min(1, Opacity + (saindo ? -1 : 1) * passou / 220.0));
        if (opacidade != Opacity)
        {
            Opacity = opacidade;
            if (penumbra != null) penumbra.Opacity = opacidade * .6;
        }
        if (saindo) { if (opacidade <= 0) { relogio.Stop(); Close(); } return; }
        if (insistente) return;

        // Com o mouse em cima, espera você terminar de ler.
        if (!Bounds.Contains(Cursor.Position)) restanteMs -= passou;
        if (restanteMs <= 0) saindo = true;
        Invalidate(new Rectangle(0, Height - Px(3), Width, Px(3)));
    }

    protected override void OnMouseMove(MouseEventArgs e)
    {
        base.OnMouseMove(e);
        bool sobre = insistente && areaBotao.Contains(e.Location);
        bool depois = areaDepois.Contains(e.Location);
        if (depois != sobreDepois) { sobreDepois = depois; Invalidate(areaDepois); }
        Cursor = sobre || depois || !insistente ? Cursors.Hand : Cursors.Default;
        if (sobre != sobreBotao) { sobreBotao = sobre; Invalidate(areaBotao); }
    }

    protected override void OnMouseClick(MouseEventArgs e)
    {
        base.OnMouseClick(e);
        if (!insistente) saindo = true;
        else if (areaDepois.Contains(e.Location)) saindo = true;
        else if (areaBotao.Contains(e.Location)) Confirmar();
    }

    protected override void OnFormClosed(FormClosedEventArgs e)
    {
        if (penumbra != null) penumbra.Close();
        base.OnFormClosed(e);
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;

        g.DrawImageUnscaled(fundoComLuz, 0, 0);
        float meio = Width / 2f;
        DesenharM(g, meio, Px(38), Px(34));
        using (var claro = new SolidBrush(Claro))
        using (var suave = new SolidBrush(Suave))
        {
            g.DrawString(titulo, fonteTitulo, claro, areaTitulo, Centro);
            g.DrawString(texto, fonteTexto, suave, areaTexto, Centro);
        }

        if (campo != null)
            using (var forma = Arredondar(areaCampo, Px(4)))
            using (var cor = new SolidBrush(FundoCampo)) g.FillPath(cor, forma);

        if (insistente)
        {
            using (var forma = Arredondar(areaBotao, Px(4)))
            using (var cor = new SolidBrush(sobreBotao ? Color.White : Claro))
            using (var escuro = new SolidBrush(Fundo))
            using (var meioAMeio = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
            {
                g.FillPath(cor, forma);
                if (portaFechar > 0) using (var letra = new SolidBrush(sobreDepois ? Claro : Suave)) g.DrawString(Idioma.T("Vou salvar antes"), fonteBotao, letra, areaDepois, meioAMeio);
                g.DrawString(portaFechar > 0 ? Idioma.T("Pode fechar") : campo != null && campo.Text.Trim() != "" ? Idioma.T("Guardar plano") : Idioma.T("Entendi"), fonteBotao, escuro, areaBotao, meioAMeio);
            }
        }
        else
        {
            float resta = Width * Math.Max(0, restanteMs) / (float)DuracaoMs;
            using (var linha = new SolidBrush(Sinal)) g.FillRectangle(linha, meio - resta / 2, Height - Px(2), resta, Px(2));
        }
    }

    // O sinal: facho de borda macia, com ruído fino para o degradê não formar faixas.
    internal static Bitmap Iluminar(int largura, int altura)
    {
        var imagem = new Bitmap(largura, altura, PixelFormat.Format32bppRgb);
        var pixels = new int[largura * altura];
        var acaso = new Random(1);
        for (int y = 0; y < altura; y++)
        {
            double desce = y / (double)altura;
            double raio = largura * (.36 - .24 * desce), borda = raio * .75;
            double forca = .02 + .16 * desce * desce;
            for (int x = 0; x < largura; x++)
            {
                double dentro = Math.Max(0, Math.Min(1, (raio + borda / 2 - Math.Abs(x - largura / 2.0)) / borda));
                double luz = forca * dentro * dentro * (3 - 2 * dentro), ruido = acaso.NextDouble();
                int r = (int)(Fundo.R + (Sinal.R - Fundo.R) * luz + ruido);
                int v = (int)(Fundo.G + (Sinal.G - Fundo.G) * luz + ruido);
                int a = (int)(Fundo.B + (Sinal.B - Fundo.B) * luz + ruido);
                pixels[y * largura + x] = r << 16 | v << 8 | a;
            }
        }
        var trava = imagem.LockBits(new Rectangle(0, 0, largura, altura), ImageLockMode.WriteOnly, imagem.PixelFormat);
        Marshal.Copy(pixels, 0, trava.Scan0, pixels.Length);
        imagem.UnlockBits(trava);
        return imagem;
    }

    static void DesenharM(Graphics g, float meio, float topo, float altura)
    {
        float[] p = { 58, 44, 101, 110, 155, 110, 198, 44, 198, 208, 163, 208, 163, 151, 128, 181, 93, 151, 93, 208, 58, 208 };
        float k = altura / 164f;
        var pontos = new PointF[p.Length / 2];
        for (int i = 0; i < pontos.Length; i++) pontos[i] = new PointF(meio + (p[i * 2] - 128) * k, topo + (p[i * 2 + 1] - 44) * k);
        using (var cor = new SolidBrush(Claro)) g.FillPolygon(cor, pontos);
    }

    static GraphicsPath Arredondar(Rectangle r, int raio)
    {
        var f = new GraphicsPath();
        int d = raio * 2;
        f.AddArc(r.X, r.Y, d, d, 180, 90);
        f.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        f.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
        f.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        f.CloseFigure();
        return f;
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindow(string classe, string nome);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr SendMessage(IntPtr j, int m, IntPtr w, string l);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr j, int i);
    [DllImport("user32.dll")] static extern int SetWindowLong(IntPtr j, int i, int valor);
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr j, int m, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr j, IntPtr depois, int x, int y, int l, int a, uint f);
    [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr j, int atributo, ref int valor, int tamanho);
}

// Escurece a tela atrás do aviso. Os cliques passam por ela.
class Penumbra : Form
{
    public Penumbra(Rectangle tela)
    {
        FormBorderStyle = FormBorderStyle.None;
        ShowInTaskbar = false;
        StartPosition = FormStartPosition.Manual;
        Bounds = tela;
        BackColor = Color.Black;
        Opacity = 0;
        TopMost = true;
    }

    protected override bool ShowWithoutActivation { get { return true; } }

    protected override CreateParams CreateParams
    {
        get
        {
            var p = base.CreateParams;
            p.ExStyle |= 0x08000000 | 0x80 | 0x20 | 0x80000;
            return p;
        }
    }
}
