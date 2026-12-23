// O Espectro no canto da tela: transparente e sem roubar o teclado. Só o corpo dele recebe cliques.
// Pergunta ao servidor local em que momento a sessão está e sai sozinho quando ela acaba.
using System;
using System.Collections;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Net;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Web.Script.Serialization;
using System.Windows.Forms;

class Espectro : Form
{
    const int Quadro = 83, Cabeca = 28;
    // O ataque, em milésimos: vai ao centro, fala, golpeia e volta. A fala entra quando a transição acaba.
    const int Ida = 700, Fala = 900, Volta = 700, GolpeNoSom = 140 + Som.Atraso, DuraGolpe = 420, Guarda = 350, DepoisDoSom = 1000, Descanso = 8000, DescansoSite = 1500, Inicio = 5000;
    // No som da espada, o impacto vem aos 400 ms: a lâmina desce por 260 ms e chega junto com ele.
    // O resmungo: começa depois de 3 segundos usando algo desbloqueado e se repete a cada minuto de uso.
    const int Percebe = 3000, Repete = 60000, EntreResmungos = 10000;

    // O que ele diz em cada som, para o balão.
    const string FraseAtaque = "Go back to work!", FraseVitoria = "Yes! HAHAHA!", FraseVolta = "Back to work. Stay focused, Fella.", FraseAdeus = "Finally, goodbye. HAHAHA...";
    // A despedida: depois da fala, atravessa a tela até sumir do outro lado.
    const int Voo = 2000;
    static readonly string[] FrasesResmungo = { "Hmm... This should be blocked.", "Why are you here? Go study.", "Hmm... You are wasting time again." };

    // O que o servidor respondeu por último.
    class Situacao { public string Pose = "", Ataque = "", Festa = "", Volta = ""; public bool Direita = true; public int Tamanho = 3; public bool Som = true, Efeitos = true; public string Voz = "abismo"; public Dictionary<string, object> Volumes; public double Volume(string de) { return global::Som.Ganho(Convert.ToInt32(Volumes["geral"])) * global::Som.Ganho(Convert.ToInt32(Volumes[de])); } public string[] Sites = new string[0], Programas = new string[0]; public Item[] Livres = new Item[0]; }

    readonly string endereco;
    readonly Desenho desenho = new Desenho();
    readonly System.Windows.Forms.Timer relogio = new System.Windows.Forms.Timer { Interval = 30 };
    readonly Stopwatch tempo = Stopwatch.StartNew();
    readonly bool parado;
    readonly int porta;
    readonly Som som = new Som();
    bool comSom, comEfeitos, falando;
    int espada, fimAtaque;
    double corrida;
    readonly Uso uso = new Uso();
    readonly Balao balao = new Balao();
    readonly Dictionary<string, long> resmungou = new Dictionary<string, long>();
    volatile Situacao situacao;
    volatile bool acabou, foi;
    readonly EventWaitHandle encerrar;
    string festaVista, voltaVista;
    bool festejar, voltar, voando;
    long festaAte = -1, voltaAte = -1, adeusDesde = -1, falaAdeus;

    string poseVista = "", ataqueVisto, proibidoVisto = "";
    long poseDesde, pazDesde = -1, ataqueDesde = -1, ataqueFim = -100000, quadroVisto = -1, olhou = -1000, afastadoEm, antes;
    double margem = double.NaN, altura, opacidade;
    bool afastado, clicavel, pendente;
    int etapaSom, resmungo = -1, barradas;
    string usoVisto = "";
    long usoDesde, resmungoAte = -1, resmungoFim = -100000;
    Rectangle obstaculo;
    Bitmap imagem;
    int[] pontos;
    Rectangle ocupado;   // onde ele está de fato: o WinForms não acompanha estes movimentos

    public Espectro(int porta)
    {
        this.porta = porta;
        uso.Iniciar();
        Cursor = Cursors.Hand;
        endereco = "http://localhost:" + porta + "/espectro";
        Text = "Espectro";
        FormBorderStyle = FormBorderStyle.None;
        ShowInTaskbar = false;
        StartPosition = FormStartPosition.Manual;
        Location = new Point(-1000, -1000);
        // Quem desligou as animações do Windows vê o Espectro parado.
        bool animar = true; SystemParametersInfo(0x1042, 0, ref animar, 0); parado = !animar;
        relogio.Tick += delegate { Passo(); };
        Load += delegate { relogio.Start(); balao.Show(); };
        new Thread(Consultar) { IsBackground = true }.Start();
        // O app foi encerrado por completo: sai sem despedida.
        encerrar = Encerramento.Sinal(porta);
        ThreadPool.RegisterWaitForSingleObject(encerrar, delegate { foi = acabou = true; }, null, -1, true);
    }

    protected override bool ShowWithoutActivation { get { return true; } }
    protected override CreateParams CreateParams
    {
        // Em camadas, atravessada pelo mouse, sem foco, fora do Alt+Tab e sempre no alto.
        get { var p = base.CreateParams; p.ExStyle |= 0x80000 | 0x20 | 0x8000000 | 0x80 | 0x8; return p; }
    }

    static string[] Lista(object valores)
    {
        var l = new List<string>(); foreach (object v in (IEnumerable)valores) l.Add(Convert.ToString(v)); return l.ToArray();
    }

    static Item[] Itens(object valores)
    {
        var l = new List<Item>();
        foreach (Dictionary<string, object> v in (IEnumerable)valores) l.Add(new Item { Nome = Convert.ToString(v["nome"]), Programas = Lista(v["programas"]), Sites = Lista(v["sites"]) });
        return l.ToArray();
    }

    void Consultar()
    {
        int falhas = 0;
        while (true)
        {
            try
            {
                string texto;
                using (var web = new WebClient { Encoding = Encoding.UTF8, Proxy = null }) texto = web.DownloadString(endereco);
                var d = (Dictionary<string, object>)new JavaScriptSerializer().DeserializeObject(texto);
                situacao = new Situacao { Pose = Convert.ToString(d["pose"]), Ataque = Convert.ToString(d["ataque"]), Festa = Convert.ToString(d["festa"]), Volta = Convert.ToString(d["volta"]), Direita = Convert.ToString(d["canto"]) != "esquerdo", Tamanho = Convert.ToInt32(d["tamanho"]), Som = !false.Equals(d["som"]), Efeitos = !false.Equals(d["efeitos"]), Volumes = (Dictionary<string, object>)d["volumes"], Voz = Convert.ToString(d["voz"]), Sites = Lista(d["sites"]), Programas = Lista(d["programas"]), Livres = Itens(d["livres"]) };
                uso.Navegador = true.Equals(d["navegador"]); uso.Livres = situacao.Livres; uso.Proibidos = Itens(d["proibidos"]);
                falhas = 0;
                if (situacao.Pose == "") { acabou = true; return; }
            }
            catch { if (++falhas > 15) { acabou = true; return; } }
            Thread.Sleep(1000);
        }
    }

    void Passo()
    {
        long n = tempo.ElapsedMilliseconds;
        var s = situacao;
        // Silenciado no meio de um som: ele some na hora. Sem os efeitos, a fala vai até o fim.
        if (s != null && (comSom && !s.Som || comEfeitos && !s.Efeitos && !falando)) som.Calar();
        comSom = s != null && s.Som; comEfeitos = s != null && s.Efeitos;
        // Entra e sai aos poucos. Oculto, ele só cuida dos sites bloqueados.
        bool oculto = s != null && s.Pose == "oculto", sumido = opacidade == 0;
        opacidade = Math.Max(0, Math.Min(1, opacidade + (n - antes) / (acabou && (adeusDesde < 0 || foi) || s == null || oculto ? -500.0 : 900.0)));
        if (acabou && opacidade == 0) { Close(); return; }
        if (s == null || oculto && sumido) { som.Forca = 0; balao.Falar("", Point.Empty, 1, Rectangle.Empty, Rectangle.Empty, true, 0, n - antes); antes = n; return; }

        long a = ataqueDesde < 0 ? -1 : n - ataqueDesde;
        if (a > fimAtaque) { ataqueDesde = -1; ataqueFim = n; a = -1; }
        if (n - olhou >= 200) { olhou = n; obstaculo = Obstaculo(); VerFrente(s, n); }
        VerRegistro(s, n);
        if (a >= 0) Soar(s, a);
        VerUso(s, n);
        Celebrar(s, n, a, oculto);

        string pose = a >= 0 ? "ataque" : festaAte >= 0 || adeusDesde >= 0 ? "vitoria" : voltaAte >= 0 || resmungoAte >= 0 ? "resmungo" : s.Pose == "" || s.Pose == "adeus" || oculto ? poseVista : s.Pose;
        if (pose != poseVista) { poseVista = pose; poseDesde = n; quadroVisto = -1; }

        int menor = Math.Max(1, (int)Math.Round(s.Tamanho * DeviceDpi / 96.0)), escala = menor, lado = Desenho.Lado * menor;
        Point lugar = Posicionar(n, s.Direita, escala, lado);
        VerMouse(a < 0 && !voando, menor, s.Direita, n);
        bool golpeando = false;
        if (a >= 0)
        {
            // Vai até o centro crescendo, até o dobro do tamanho, e volta encolhendo.
            double p = Suave(Math.Min(a / (double)Ida, (fimAtaque - a) / (double)Volta));
            Rectangle tela = Screen.PrimaryScreen.Bounds;
            double cx = lugar.X + lado / 2.0, cy = lugar.Y + lado / 2.0;
            cx += (tela.Left + tela.Width / 2.0 - cx) * p; cy += (tela.Top + tela.Height / 2.0 - cy) * p;
            escala = (int)Math.Round(menor * (1 + p)); lado = Desenho.Lado * escala;
            lugar = new Point((int)Math.Round(cx - lado / 2.0), (int)Math.Round(cy - lado / 2.0));
            double g = (a - espada - GolpeNoSom) / (double)DuraGolpe;
            desenho.Golpe = g >= 0 && g <= 1 ? g : -1;
            // Antes de descer, puxa a lâmina para trás.
            desenho.Recuo = Suave((a - espada) / (double)GolpeNoSom);
            double fim = (a - espada - GolpeNoSom - DuraGolpe) / (double)Guarda;
            desenho.Retorno = fim > 0 ? Math.Max(.001, Suave(fim)) : 0;
            golpeando = a >= espada && fim <= 1;
        }
        double visivel = opacidade;
        if (voando)
        {
            // Recua um pouco, dispara para o lado oposto subindo e se desfaz na borda.
            double p = Math.Min(1, (n - adeusDesde - falaAdeus) / (double)Voo), x = 1.2 * p * p * p - .2 * p * (1 - p);
            Rectangle tela = Screen.PrimaryScreen.Bounds;
            lugar = new Point((int)Math.Round(lugar.X + ((s.Direita ? tela.Left - lado : tela.Right) - lugar.X) * Math.Min(1, x)), (int)Math.Round(lugar.Y - tela.Height * .3 * Suave(p)));
            visivel *= Math.Min(1, (1 - x) / .12);
            if (x >= 1) { foi = acabou = true; opacidade = visivel = 0; }
        }
        // O balão acompanha a cabeça enquanto a frase toca, mesmo com o som desligado.
        string frase = a >= Fala && a < espada + GolpeNoSom ? FraseAtaque : a < 0 && adeusDesde >= 0 ? (voando ? "" : FraseAdeus) : a < 0 && festaAte >= 0 ? FraseVitoria : a < 0 && voltaAte >= 0 ? FraseVolta : a < 0 && resmungoAte >= 0 ? FrasesResmungo[resmungo] : "";
        balao.Falar(frase, new Point(lugar.X + (s.Direita ? Desenho.Lado - Cabeca : Cabeca) * escala, lugar.Y + 2 * escala), escala, Screen.PrimaryScreen.WorkingArea, obstaculo, s.Direita, opacidade, n - antes);
        Zumbir(s, pose, a, n, lugar, oculto);
        antes = n;

        long quadro = parado && a < 0 ? 12 : (n - poseDesde) / Quadro;
        if (quadro != quadroVisto || golpeando || imagem == null || imagem.Width != lado) { quadroVisto = quadro; pontos = desenho.Quadro(pose, quadro * Quadro); Pintar(pontos, escala, s.Direita); }
        else if (lugar == ocupado.Location && visivel == 1) return;
        ocupado = new Rectangle(lugar, imagem.Size);
        Camada.Mostrar(Handle, imagem, lugar, Math.Max(0, visivel));
    }

    static double Suave(double x) { x = Math.Max(0, Math.Min(1, x)); return x * x * (3 - 2 * x); }

    void Soar(Situacao s, long a)
    {
        int etapa = a >= espada ? 3 : a >= Fala ? 2 : 1;
        if (etapa == etapaSom) return;
        etapaSom = etapa;
        if (etapa == 2 ? !s.Som : !s.Efeitos) return;
        falando = etapa == 2;
        som.Tocar(etapa == 3 ? "espada.wav" : etapa == 2 ? s.Voz + "-voz.wav" : "transicao.wav", s.Volume(etapa == 3 ? "golpe" : etapa == 2 ? "voz" : "avanco"));
    }

    // O sabre nunca fica mudo: descansa num zumbido baixo e reage ao que ele faz e à velocidade com que se move.
    void Zumbir(Situacao s, string pose, long a, long n, Point lugar, bool oculto)
    {
        double passou = Math.Max(1, n - antes), dx = lugar.X - ocupado.X, dy = lugar.Y - ocupado.Y;
        double anda = ocupado.IsEmpty ? 0 : Math.Min(1, Math.Sqrt(dx * dx + dy * dy) / passou / 2);
        corrida += (anda - corrida) * Math.Min(1, passou / 90);
        double onda = desenho.Brilho * 2 - 1, forca, tom;   // o zumbido respira junto com o brilho
        if (a >= espada && a < espada + 1000) { forca = .1; tom = 1; }   // o som do golpe já traz o zumbido dele
        else if (a >= 0) { forca = .6; tom = 1.12; }
        else if (voltaAte >= 0 || resmungoAte >= 0) { forca = .42; tom = 1.05 + .05 * Math.Sin(n / 130.0); }
        else if (pose == "vitoria") { forca = .55; tom = 1.15 + .04 * Math.Sin(n / 300.0); }
        else if (s.Pose == "intervalo") { forca = .12 + .03 * onda; tom = .92; }
        else { forca = (s.Pose == "atento" ? .18 : .22) + .05 * onda + (desenho.Olhando ? .15 : 0); tom = 1 + .02 * onda; }
        som.Forca = s.Efeitos && !oculto ? (float)Math.Min(1, (forca + .3 * corrida) * opacidade * 2.83 * s.Volume("zumbido")) : 0; som.Tom = (float)(tom + .3 * corrida);
    }

    // Abrir um site é sempre um gesto seu: se ele estiver ocupado, ataca assim que voltar.
    void AtacarSite(long n)
    {
        if (ataqueDesde < 0 && n - ataqueFim >= DescansoSite) { ataqueFim = -100000; Atacar(n); pendente = false; }
        else if (ataqueDesde < 0 || n - ataqueDesde > DescansoSite) pendente = true;
    }

    // Um ataque por vez, com um respiro depois: um programa que insiste em abrir não o prende no centro.
    void Atacar(long n) { if (ataqueDesde >= 0 || n - ataqueFim < Descanso) return; ataqueDesde = n; etapaSom = 0; afastado = false; resmungoAte = -1; espada = Fala + som.Duracao(situacao.Voz + "-voz.wav") - 100; fimAtaque = espada + DepoisDoSom + Volta; }

    // Resmunga no próprio canto enquanto você usa algo da lista que está desbloqueado. As frases se revezam.
    void VerUso(Situacao s, long n)
    {
        if (resmungoAte >= 0 && n > resmungoAte) { resmungoAte = -1; resmungoFim = n; }
        string u = uso.Atual;
        if (u != usoVisto) { usoVisto = u; usoDesde = n; }
        if (u == "" || s.Livres.Length == 0 || ataqueDesde >= 0 || resmungoAte >= 0 || festaAte >= 0 || voltaAte >= 0 || adeusDesde >= 0 || n - usoDesde < Percebe || n - resmungoFim < EntreResmungos || n - ataqueFim < 1500) return;
        long ultimo;
        if (resmungou.TryGetValue(u, out ultimo) && n - ultimo < Repete) return;
        resmungou[u] = n; resmungo = (resmungo + 1) % 3; string fala = s.Voz + "-resmungo" + (resmungo + 1) + ".wav"; resmungoAte = n + Math.Max(3000, som.Duracao(fala));
        if (s.Som) { falando = true; som.Tocar(fala, s.Volume("voz")); }
    }

    // Um bloco de foco terminou: comemora no canto. O intervalo terminou: chama de volta ao trabalho. A sessão terminou: despede-se e vai embora voando.
    void Celebrar(Situacao s, long n, long a, bool oculto)
    {
        if (s.Festa != festaVista) { festejar = festaVista != null && s.Festa != ""; festaVista = s.Festa; }
        if (festaAte >= 0 && n > festaAte) festaAte = -1;
        if (s.Volta != voltaVista) { voltar = voltaVista != null && s.Volta != ""; voltaVista = s.Volta; }
        if (voltaAte >= 0 && (n > voltaAte || s.Pose != "paz")) voltaAte = -1;
        if (s.Pose != "intervalo") festejar = false;
        if (s.Pose != "paz") voltar = false;
        if (a >= 0 || oculto) return;   // no meio de um ataque, espera ele voltar
        if (festejar) { festejar = false; resmungoAte = -1; voltaAte = -1; festaAte = n + Dizer(s, "vitoria"); }
        if (voltar) { voltar = false; festaAte = resmungoAte = -1; voltaAte = n + Dizer(s, "volta"); }
        if (s.Pose == "adeus" && adeusDesde < 0) { festaAte = resmungoAte = -1; afastado = false; adeusDesde = n; falaAdeus = Dizer(s, "adeus"); }
        if (adeusDesde < 0 || voando || foi || n - adeusDesde < falaAdeus) return;
        // Quem desligou as animações do Windows só o vê sumir.
        if (parado) { foi = acabou = true; return; }
        voando = true;
        if (s.Efeitos) { falando = false; som.Tocar("transicao.wav", s.Volume("avanco")); }
    }

    // Fala e devolve por quanto tempo, com um respiro no fim.
    int Dizer(Situacao s, string qual)
    {
        string fala = s.Voz + "-" + qual + ".wav";
        if (s.Som) { falando = true; som.Tocar(fala, s.Volume("voz")); }
        return Math.Max(2500, som.Duracao(fala));
    }

    // O registro do bloqueio muda quando ele fecha um programa.
    void VerRegistro(Situacao s, long n)
    {
        if (s.Pose != "paz") { pazDesde = -1; ataqueVisto = s.Ataque; proibidoVisto = ""; return; }
        if (pazDesde < 0) { pazDesde = n; ataqueVisto = s.Ataque; }
        if (s.Ataque == ataqueVisto) return;
        ataqueVisto = s.Ataque;
        // No começo do foco, o bloqueio fecha o que já estava aberto: isso não é uma tentativa.
        if (n - pazDesde > Inicio) Atacar(n);
    }

    // A janela da frente é de um programa bloqueado, ou de um site que o bloqueio não deixou carregar?
    void VerFrente(Situacao s, long n)
    {
        int b = uso.Barradas; bool barrou = b != barradas; barradas = b;
        if (s.Pose != "paz") { pendente = false; return; }
        if (barrou || pendente && ataqueDesde < 0) AtacarSite(n);
        if (pazDesde < 0) return;
        IntPtr j = GetForegroundWindow();
        string achado = "";
        if (s.Programas.Length > 0 && n - pazDesde > Inicio)
        {
            uint id; GetWindowThreadProcessId(j, out id);
            try { using (var p = Process.GetProcessById((int)id)) if (Array.Exists(s.Programas, x => x.Equals(p.ProcessName, StringComparison.OrdinalIgnoreCase))) achado = p.ProcessName; } catch { }
        }
        // Site bloqueado não carrega, e o navegador põe só o endereço no título da janela.
        string titulo = "";
        if (s.Sites.Length > 0) { var t = new StringBuilder(300); GetWindowText(j, t, 300); titulo = t.ToString(); }
        foreach (string site in s.Sites) if (achado == "" && TituloDoSite(titulo, site)) achado = site;
        if (achado != "" && achado != proibidoVisto) Atacar(n);
        proibidoVisto = achado;
    }

    // Só o corpo recebe o mouse; a fumaça e o vazio em volta deixam passar.
    void VerMouse(bool livre, int escala, bool espelhado, long n)
    {
        if (afastado && n - afastadoEm > 10000) afastado = false;
        bool sobre = false; Point m = Cursor.Position;
        if (livre && pontos != null && ocupado.Contains(m))
        {
            int x = (m.X - ocupado.X) / escala, y = (m.Y - ocupado.Y) / escala;
            if (espelhado) x = Desenho.Lado - 1 - x;
            sobre = x >= 0 && y >= 0 && x < Desenho.Lado && y < Desenho.Lado && (pontos[y * Desenho.Lado + x] >> 24 & 255) > 250;
        }
        if (sobre == clicavel) return;
        clicavel = sobre; desenho.Olhando = sobre; quadroVisto = -1;
        int estilo = GetWindowLong(Handle, -20);
        SetWindowLong(Handle, -20, sobre ? estilo & ~0x20 : estilo | 0x20);
    }

    // Clique abre o Modo Estudo. Com o botão direito, ele sai da frente por 10 segundos.
    protected override void OnMouseClick(MouseEventArgs e)
    {
        base.OnMouseClick(e);
        if (e.Button == MouseButtons.Right) { afastado = true; afastadoEm = tempo.ElapsedMilliseconds; return; }
        if (e.Button != MouseButtons.Left) return;
        AllowSetForegroundWindow(-1);
        try { Process.Start(Application.ExecutablePath, porta == 8791 ? "" : "--porta " + porta); } catch { }
    }

    public static bool TituloDoSite(string titulo, string site)
    {
        // "exemplo.com - Pesquisa Google" é só uma busca.
        return Regex.IsMatch(titulo, "^(https?://)?(www\\.)?" + Regex.Escape(site) + "/?($|\\s)", RegexOptions.IgnoreCase) && !Regex.IsMatch(titulo, "pesquis|search|buscar", RegexOptions.IgnoreCase);
    }

    Point Posicionar(long n, bool direita, int escala, int lado)
    {
        Rectangle area = Screen.PrimaryScreen.WorkingArea;
        double dpi = DeviceDpi / 96.0;
        int casa = (int)((direita ? 104 : 16) * dpi), alto = 0;
        Rectangle o = obstaculo;
        if (!o.IsEmpty && (direita ? o.Right > area.Right - casa - lado : o.Left < area.Left + casa + lado))
        {
            // Cabe acima? Sobe. Senão, vai para o lado do painel que abriu.
            if (o.Top - lado - 8 >= area.Top) alto = area.Bottom - o.Top + (int)(8 * dpi);
            else casa = (direita ? area.Right - o.Left : o.Right - area.Left) + (int)(12 * dpi);
        }
        int outro = casa + lado + (int)(70 * dpi);
        double alvo = afastado ? outro : casa, k = 1 - Math.Exp(-(n - antes) / 120.0);
        margem = double.IsNaN(margem) || Math.Abs(alvo - margem) < .5 ? alvo : margem + (alvo - margem) * k;
        altura = Math.Abs(alto - altura) < .5 ? alto : altura + (alto - altura) * k;
        // Os pés ficam rentes à barra de tarefas: sobram algumas linhas vazias embaixo do desenho.
        int y = (int)Math.Round(area.Bottom - lado - altura) + 3 * escala - 4;
        return new Point((int)Math.Round(direita ? area.Right - margem - lado : area.Left + margem), y);
    }

    // Notificação, central, calendário ou ajustes rápidos do Windows abertos agora.
    static Rectangle Obstaculo()
    {
        Rectangle area = Screen.PrimaryScreen.WorkingArea, tudo = Rectangle.Empty;
        IntPtr j = IntPtr.Zero;
        var classe = new StringBuilder(80);
        while ((j = FindWindowEx(IntPtr.Zero, j, null, null)) != IntPtr.Zero)
        {
            if (!IsWindowVisible(j)) continue;
            classe.Length = 0; GetClassName(j, classe, 80);
            string c = classe.ToString();
            if (c != "Windows.UI.Core.CoreWindow" && c != "ControlCenterWindow") continue;
            int oculta; DwmGetWindowAttribute(j, 14, out oculta, 4);
            if (oculta != 0) continue;
            Retangulo r; GetWindowRect(j, out r);
            var q = Rectangle.Intersect(area, Rectangle.FromLTRB(r.E, r.T, r.D, r.B));
            // Só painéis encostados numa lateral: menu Iniciar e telas inteiras não contam.
            if (q.Width < 100 || q.Height < 30 || q.Width > area.Width / 2 || q.Bottom < area.Bottom - 200) continue;
            uint p; GetWindowThreadProcessId(j, out p);
            string nome; try { using (var x = Process.GetProcessById((int)p)) nome = x.ProcessName; } catch { continue; }
            if (nome != "ShellExperienceHost" && nome != "ShellHost") continue;
            tudo = tudo.IsEmpty ? q : Rectangle.Union(tudo, q);
        }
        return tudo;
    }

    // Amplia sem suavizar e espelha, para ele olhar sempre para o meio da tela.
    void Pintar(int[] pontos, int escala, bool espelhar)
    {
        int lado = Desenho.Lado * escala;
        if (imagem == null || imagem.Width != lado) { if (imagem != null) imagem.Dispose(); imagem = new Bitmap(lado, lado, PixelFormat.Format32bppPArgb); }
        var d = imagem.LockBits(new Rectangle(0, 0, lado, lado), ImageLockMode.WriteOnly, PixelFormat.Format32bppPArgb);
        var linha = new int[lado];
        for (int y = 0; y < Desenho.Lado; y++)
        {
            for (int x = 0; x < lado; x++) linha[x] = pontos[y * Desenho.Lado + (espelhar ? Desenho.Lado - 1 - x / escala : x / escala)];
            for (int i = 0; i < escala; i++) Marshal.Copy(linha, 0, d.Scan0 + (y * escala + i) * d.Stride, lado);
        }
        imagem.UnlockBits(d);
    }

    [StructLayout(LayoutKind.Sequential)] struct Retangulo { public int E, T, D, B; }
    [DllImport("user32.dll")] static extern bool SystemParametersInfo(int acao, int x, ref bool valor, int y);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindowEx(IntPtr pai, IntPtr depois, string classe, string titulo);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr j, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr j, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr j, int i);
    [DllImport("user32.dll")] static extern int SetWindowLong(IntPtr j, int i, int v);
    [DllImport("user32.dll")] static extern bool AllowSetForegroundWindow(int p);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr j);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr j, out Retangulo r);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr j, out uint p);
    [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr j, int a, out int v, int n);
}
