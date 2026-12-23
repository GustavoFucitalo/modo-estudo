// O balão de fala do Espectro: uma segunda janela em camadas, que nunca recebe cliques.
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Windows.Forms;

// Entrega ao Windows uma imagem com transparência como sendo a janela inteira.
static class Camada
{
    public static void Mostrar(IntPtr janela, Bitmap imagem, Point lugar, double opacidade)
    {
        IntPtr tela = GetDC(IntPtr.Zero), memoria = CreateCompatibleDC(tela), mapa = imagem.GetHbitmap(Color.FromArgb(0)), velho = SelectObject(memoria, mapa);
        try
        {
            var tamanho = new Size(imagem.Width, imagem.Height); var origem = Point.Empty;
            var mistura = new Mistura { Alfa = (byte)(opacidade * 255), Formato = 1 };
            UpdateLayeredWindow(janela, tela, ref lugar, ref tamanho, memoria, ref origem, 0, ref mistura, 2);
        }
        finally { SelectObject(memoria, velho); DeleteObject(mapa); DeleteDC(memoria); ReleaseDC(IntPtr.Zero, tela); }
    }

    [StructLayout(LayoutKind.Sequential, Pack = 1)] struct Mistura { public byte Operacao, Opcoes, Alfa, Formato; }
    [DllImport("user32.dll")] static extern bool UpdateLayeredWindow(IntPtr j, IntPtr tela, ref Point lugar, ref Size tamanho, IntPtr memoria, ref Point origem, int cor, ref Mistura m, int modo);
    [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr j);
    [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr j, IntPtr dc);
    [DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleDC(IntPtr dc);
    [DllImport("gdi32.dll")] static extern bool DeleteDC(IntPtr dc);
    [DllImport("gdi32.dll")] static extern IntPtr SelectObject(IntPtr dc, IntPtr o);
    [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr o);
}

class Balao : Form
{
    // As mesmas cores do manto, da brasa e do osso dele.
    const int Manto = 0x1b1822, Luz = 0x39323f, Contorno = 0x050308, Brasa = 0x961a26, Osso = 0xd2c8b6;
    const int LetrasPorLinha = 14, Bico = 5;

    // Letras de 5 x 7: cada número é uma linha.
    static readonly Dictionary<char, string> Letras = new Dictionary<char, string>
    {
        {'A',"0E11111F111111"},{'B',"1E11111E11111E"},{'C',"0E11101010110E"},{'D',"1E11111111111E"},{'E',"1F10101E10101F"},{'F',"1F10101E101010"},{'G',"0E11101711110E"},
        {'H',"1111111F111111"},{'I',"0E04040404040E"},{'J',"0702020202120C"},{'K',"11121418141211"},{'L',"1010101010101F"},{'M',"111B1515111111"},{'N',"11191513111111"},
        {'O',"0E11111111110E"},{'P',"1E11111E101010"},{'Q',"0E11111115120D"},{'R',"1E11111E141211"},{'S',"0F10100E01011E"},{'T',"1F040404040404"},{'U',"1111111111110E"},
        {'V',"11111111110A04"},{'W',"11111115151B11"},{'X',"11110A040A1111"},{'Y',"11110A04040404"},{'Z',"1F01020408101F"},{'.',"00000000000C0C"},{',',"000000000C0408"},
        {'?',"0E110102040004"},{'!',"04040404040004"}
    };

    Bitmap imagem;
    string desenhado = "";
    Point lugarVisto;
    double opacidade, vista;

    public Balao()
    {
        Text = "Fala do Espectro"; FormBorderStyle = FormBorderStyle.None; ShowInTaskbar = false; StartPosition = FormStartPosition.Manual; Location = new Point(-1000, -1000);
    }
    protected override bool ShowWithoutActivation { get { return true; } }
    protected override CreateParams CreateParams { get { var p = base.CreateParams; p.ExStyle |= 0x80000 | 0x20 | 0x8000000 | 0x80 | 0x8; return p; } }

    // A ponta do bico fica em "boca". Sem frase, some aos poucos no lugar.
    public void Falar(string frase, Point boca, int escala, Rectangle area, Rectangle evitar, bool direita, double dono, long passou)
    {
        opacidade = Math.Max(0, Math.Min(1, opacidade + passou / (frase == "" ? -160.0 : 140.0)));
        if (frase == "" && opacidade == 0 && vista == 0) return;
        Point lugar = lugarVisto;
        if (frase != "")
        {
            int u = Math.Max(2, (int)Math.Round(escala * .67));
            var linhas = Quebrar(frase);
            int largura = 0; foreach (string l in linhas) largura = Math.Max(largura, l.Length * 6 - 1);
            largura = (largura + 16) * u; int altura = (linhas.Count * 9 + 11 + Bico) * u;
            lugar = new Point(boca.X - largura / 2, boca.Y - altura);
            // Não cobre a notificação nem sai da tela; o bico continua apontando para ele.
            var r = new Rectangle(lugar, new Size(largura, altura));
            if (!evitar.IsEmpty && r.IntersectsWith(evitar)) lugar.X = direita ? evitar.Left - largura - 8 : evitar.Right + 8;
            lugar.X = Math.Max(area.Left + 8, Math.Min(area.Right - largura - 8, lugar.X)); lugar.Y = Math.Max(area.Top + 8, lugar.Y);
            int ponta = Math.Max(9, Math.Min(largura / u - 10, (boca.X - lugar.X) / u));
            string chave = frase + "|" + u + "|" + ponta;
            if (chave != desenhado) { desenhado = chave; Desenhar(linhas, largura / u, altura / u, u, ponta); vista = -1; }
        }
        double alfa = opacidade * dono;
        if (imagem == null || alfa == vista && lugar == lugarVisto) return;
        vista = alfa; lugarVisto = lugar;
        Camada.Mostrar(Handle, imagem, lugar, alfa);
    }

    // Depois de achar quantas linhas são, estreita até onde der, para elas ficarem parelhas.
    static List<string> Quebrar(string frase)
    {
        var certo = Quebrar(frase, LetrasPorLinha);
        for (int l = LetrasPorLinha - 1; l > 4; l--) { var menor = Quebrar(frase, l); if (menor.Count > certo.Count) break; certo = menor; }
        return certo;
    }

    static List<string> Quebrar(string frase, int limite)
    {
        var linhas = new List<string>();
        foreach (string p in frase.ToUpperInvariant().Split(' '))
            if (linhas.Count > 0 && linhas[linhas.Count - 1].Length + 1 + p.Length <= limite) linhas[linhas.Count - 1] += " " + p; else linhas.Add(p);
        return linhas;
    }

    void Desenhar(List<string> linhas, int l, int a, int u, int ponta)
    {
        if (imagem != null) imagem.Dispose();
        imagem = new Bitmap(l * u, a * u, PixelFormat.Format32bppPArgb);
        using (var g = Graphics.FromImage(imagem))
        {
            Action<int, int, int, int, int> bloco = (cor, x, y, w, h) => { using (var b = new SolidBrush(Color.FromArgb(255, Color.FromArgb(cor)))) g.FillRectangle(b, x * u, y * u, w * u, h * u); };
            int c = a - Bico;
            // De fora para dentro: brasa, contorno preto e manto, com os cantos em degraus.
            int[] cores = { Brasa, Contorno, Manto };
            for (int i = 0; i < 3; i++)
            {
                bloco(cores[i], i + 2, i, l - 2 * i - 4, c - 2 * i); bloco(cores[i], i, i + 2, l - 2 * i, c - 2 * i - 4); bloco(cores[i], i + 1, i + 1, l - 2 * i - 2, c - 2 * i - 2);
                for (int y = 0; y < Bico + 2 - i; y++) { int meia = Bico + 1 - i - y; if (meia > 0 && c - 2 + y < a) bloco(cores[i], ponta - meia + 1, c - 2 + y - (i == 2 ? 1 : 0), meia * 2 - 1, 1); }
            }
            bloco(Luz, 5, 3, l - 10, 1);
            for (int n = 0; n < linhas.Count; n++)
            {
                int x = (l - (linhas[n].Length * 6 - 1)) / 2, y = 6 + n * 9;
                foreach (char letra in linhas[n])
                {
                    string d;
                    if (Letras.TryGetValue(letra, out d))
                        for (int j = 0; j < 7; j++) { int bits = Convert.ToInt32(d.Substring(j * 2, 2), 16); for (int k = 0; k < 5; k++) if ((bits >> (4 - k) & 1) == 1) bloco(Osso, x + k, y + j, 1, 1); }
                    x += 6;
                }
            }
        }
    }
}
