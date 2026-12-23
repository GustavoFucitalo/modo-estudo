// O Espectro em pixel art: 64 x 64, desenhado por formas, sempre virado para a direita.
using System;
using System.Collections.Generic;

class Desenho
{
    public const int Lado = 64;
    const int Chao = 58;
    const int Manto = 0x1b1822, Luz = 0x39323f, Sombra = 0x0f0d14, Dobra = 0x282331, Vazio = 0x030205, Osso = 0xb5ab9a, OssoSombra = 0x6f675d,
        Ferro = 0x4b4853, Aco = 0x2b2830, Brasa = 0x7a0f16, Sangue = 0xe01522, Quente = 0xff6a55, Nucleo = 0xffe1d6, Fumaca = 0x4a0d1c;

    // Cada ponto guarda alfa e cor já multiplicada pelo alfa, como o Windows espera.
    int[] tela = new int[Lado * Lado];
    double alfa = 1;

    static int R(double v) { return (int)Math.Floor(v + .5); }
    static double Sen(double v) { return Math.Sin(v); }
    static double Cos(double v) { return Math.Cos(v); }
    static double[] V(params double[] v) { return v; }

    static int Sobre(int baixo, int cor, double a)
    {
        int f = (int)(Math.Max(0, Math.Min(1, a)) * 255 + .5), i = 255 - f;
        int A = f + (baixo >> 24 & 255) * i / 255, r = (cor >> 16 & 255) * f / 255 + (baixo >> 16 & 255) * i / 255,
            g = (cor >> 8 & 255) * f / 255 + (baixo >> 8 & 255) * i / 255, b = (cor & 255) * f / 255 + (baixo & 255) * i / 255;
        return A << 24 | r << 16 | g << 8 | b;
    }
    void Ponto(double x, double y, int cor, int w = 1, int h = 1)
    {
        int x0 = R(x), y0 = R(y);
        for (int j = Math.Max(0, y0); j < Math.Min(Lado, y0 + h); j++)
            for (int i = Math.Max(0, x0); i < Math.Min(Lado, x0 + w); i++) tela[j * Lado + i] = Sobre(tela[j * Lado + i], cor, alfa);
    }
    // Preenche um polígono (x, y, x, y…) sem suavizar as bordas.
    void Forma(int cor, params double[] p)
    {
        int n = p.Length / 2; double menor = p[1], maior = p[1];
        for (int i = 1; i < n; i++) { menor = Math.Min(menor, p[i * 2 + 1]); maior = Math.Max(maior, p[i * 2 + 1]); }
        var xs = new List<double>();
        for (int y = (int)Math.Floor(menor); y <= maior; y++)
        {
            xs.Clear(); double c = y + .5;
            for (int i = 0; i < n; i++)
            {
                int k = (i + 1) % n; double x1 = p[i * 2], y1 = p[i * 2 + 1], x2 = p[k * 2], y2 = p[k * 2 + 1];
                if (y1 <= c != y2 <= c) xs.Add(x1 + (c - y1) * (x2 - x1) / (y2 - y1));
            }
            xs.Sort();
            for (int i = 0; i + 1 < xs.Count; i += 2) { int a = R(xs[i]), b = R(xs[i + 1]); if (b > a) Ponto(a, y, cor, b - a); }
        }
    }
    void Elipse(int cor, double cx, double cy, double rx, double ry)
    {
        var p = new double[40];
        for (int i = 0; i < 20; i++) { p[i * 2] = cx + rx * Cos(i * Math.PI / 10); p[i * 2 + 1] = cy + ry * Sen(i * Math.PI / 10); }
        Forma(cor, p);
    }
    void Traco(int cor, double x1, double y1, double x2, double y2, int g = 1)
    {
        int n = Math.Max(1, (int)Math.Ceiling(Math.Max(Math.Abs(x2 - x1), Math.Abs(y2 - y1))));
        for (int i = 0; i <= n; i++) Ponto(x1 + (x2 - x1) * i / n, y1 + (y2 - y1) * i / n, cor, g, g);
    }
    void Traco(int cor, double[] a, double[] b, int g = 1) { Traco(cor, a[0], a[1], b[0], b[1], g); }

    // Um fio de brasa em volta da silhueta, para ela aparecer também em fundo preto.
    void Contornar()
    {
        for (int volta = 0; volta < 2; volta++)
        {
            var antes = (int[])tela.Clone();
            for (int y = 0; y < Lado; y++) for (int x = 0; x < Lado; x++)
            {
                int i = y * Lado + x; if (antes[i] != 0) continue;
                if ((x > 0 && antes[i - 1] != 0) || (x < Lado - 1 && antes[i + 1] != 0) || (y > 0 && antes[i - Lado] != 0) || (y < Lado - 1 && antes[i + Lado] != 0))
                    tela[i] = volta == 0 ? Sobre(0, 0x050308, 1) : Sobre(0, 0x961a26, .47);
            }
        }
    }

    // Capuz sem rosto: só o vazio, três olhos em brasa e uma mandíbula de osso.
    void Cabeca(double x, double y, string olhos)
    {
        Forma(Manto, x-9,y+9, x-11,y+1, x-9,y-7, x-3,y-12, x+3,y-12, x+9,y-7, x+12,y, x+9,y+3, x+9,y+9);
        Forma(Luz, x-9,y-7, x-3,y-12, x+3,y-12, x+9,y-7, x+12,y, x+9,y-2, x+5,y-7, x-2,y-8, x-6,y-3);
        Forma(Dobra, x-10,y-3, x-6,y-3, x-5,y+9, x-9,y+9); Forma(Sombra, x-7,y-1, x-4,y-3, x-3,y+9, x-6,y+9);
        Forma(Vazio, x-2,y-6, x+5,y-6, x+9,y-1, x+8,y+8, x-1,y+8, x-4,y+1);
        for (int k = 0; k <= 6; k += 2) Ponto(x + k, y + 5 + (k == 0 || k == 6 ? 0 : 1), k == 6 ? OssoSombra : Osso, 1, 3);
        if (olhos == "apagados") { Ponto(x-1, y+1, Brasa, 3); Ponto(x+5, y+1, Brasa, 3); return; }
        if (olhos == "fechados") { Ponto(x-1, y+1, Sangue, 3); Ponto(x+5, y+1, Sangue, 3); Ponto(x+3, y-3, Brasa); return; }
        Ponto(x-1, y-1, Sangue, 2); Ponto(x-1, y, Sangue, 4, 2); Ponto(x+1, y, Quente, 1, 2);
        Ponto(x+6, y-1, Sangue, 2); Ponto(x+5, y, Sangue, 4, 2); Ponto(x+6, y, Quente, 1, 2);
        Ponto(x+3, y-4, Sangue, 2, 2);
        if (olhos == "furia") { Ponto(x+1, y, Nucleo, 1, 2); Ponto(x+6, y, Nucleo, 1, 2); Ponto(x+3, y-4, Quente); }
    }
    void Halo(double x, double y, double r, double forca)
    {
        alfa = .10 * forca; Elipse(Sangue, x, y, r, r); alfa = .14 * forca; Elipse(Sangue, x, y, r * .66, r * .66); alfa = .2 * forca; Elipse(Sangue, x, y, r * .36, r * .36); alfa = 1;
    }
    // A aura: fumaça escura que nasce do manto, sobe e se desfaz, com fagulhas dentro.
    void Aura(double t, double x, double fundo, double largura, double forca)
    {
        for (int i = 0; i < 16; i++)
        {
            double k = (t / 3400 + i * .618) % 1, lado = i * 7 % 16 / 7.5 - 1, r = 3 + 5 * Sen(k * Math.PI);
            alfa = Sen(k * Math.PI) * .42 * forca;
            Elipse(i % 3 != 0 ? Fumaca : Vazio, x + lado * largura + Sen(t / 600 + i) * 2.5, fundo - k * 46, r, r * 1.25);
        }
        for (int i = 0; i < 6; i++) { double k = (t / 2300 + i * .37) % 1; alfa = (1 - k) * forca; Ponto(x + Sen(i * 5 + t / 800) * (largura + 3), fundo - k * 48, i % 2 != 0 ? Sangue : Quente); }
        alfa = 1;
    }
    static int Mistura(int a, int b, double k)
    {
        k = Math.Max(0, Math.Min(1, k)); int cor = 0;
        for (int d = 0; d <= 16; d += 8) cor |= (int)((a >> d & 255) * (1 - k) + (b >> d & 255) * k + .5) << d;
        return cor;
    }

    // Lâmina curva de aço negro com o fio aceso. O brilho vai de 0 (brasa) a 1 (incandescente). Devolve o meio dela.
    double[] Sabre(double x, double y, double a, double c, double t)
    {
        Func<double, double, double[]> em = (d, l) => V(x + Cos(a) * d - Sen(a) * l, y + Sen(a) * d + Cos(a) * l);
        Func<double, double> curva = k => -6 * k * k;
        Action<double[], int, int> p = (q, cor, w) => Ponto(q[0], q[1], cor, w, w);
        int fio = Mistura(Brasa, Sangue, Brilho * 1.5), meio = Mistura(Sangue, Quente, Brilho * 1.4), centro = Mistura(meio, Nucleo, Brilho * 1.6 - .5);
        Traco(OssoSombra, em(-7, 0), em(0, 0), 2); p(em(-8, 0), Ferro, 2);
        Traco(Ferro, em(1, 2), em(1, -2), 2); p(em(3, 3), Ferro, 1);
        for (double d = 2; d <= c; d += .5)
        {
            double k = d / c, g = 2.4 * (1 - k * k * k), l = curva(k);
            Traco(Aco, em(d, l - g), em(d, l));
            Traco(fio, em(d, l), em(d, l + g));
            p(em(d, l), meio, 1); if (k < .85) p(em(d, l + .6), centro, 1);
        }
        // Labaredas curtas e irregulares ao longo do fio.
        if (Brilho > .6) for (int i = 1; i < 5; i++) { double k = i / 5.2, f = Math.Abs(Sen(t / 110 + i * 2)) * 7 * (Brilho - .6); Traco(Sangue, em(k * c, curva(k) + 2), em(k * c - f, curva(k) + 2 + f)); }
        return em(c * .6, -2);
    }
    void Braco(double x1, double y1, double x2, double y2)
    {
        Traco(Dobra, x1-1, y1, x2-1, y2-1, 4); Traco(Luz, x1-1, y1, x2-1, y2-1);
        Ponto(x2-1, y2-1, Osso, 3, 3); Ponto(x2-2, y2+1, OssoSombra); Ponto(x2+2, y2+1, Osso, 1, 2); Ponto(x2, y2+2, OssoSombra, 1, 2);
    }
    // Manto cuja barra em farrapos está sempre se mexendo.
    void MantoRasgado(double x1, double x2, double y, double t, int n, double[] antes, double[] depois)
    {
        var p = new List<double>(antes);
        for (int i = 0; i <= n * 2; i++) { p.Add(x2 + (x1 - x2) * i / (n * 2)); p.Add(y + (i % 2 != 0 ? 0 : -5) + Sen(t / 260 + i * 1.7) * 1.3); }
        p.AddRange(depois); Forma(Manto, p.ToArray());
    }
    // Ombreira de ferro só de um lado, com a gola rasgada por cima.
    void Ombros(double x, double y)
    {
        Forma(Ferro, x-12,y+5, x-10,y, x-4,y-1, x-3,y+5, x-8,y+7); Forma(Luz, x-10,y, x-4,y-1, x-4,y+1, x-10,y+2); Ponto(x-9, y+4, Sombra, 5);
        Forma(Luz, x-5,y, x+10,y, x+11,y+4, x+8,y+3, x+6,y+6, x+3,y+3, x,y+6, x-3,y+3);
    }
    void Cinto(double x, double y, int largura) { Ponto(x, y, Ferro, largura); }
    void EmPe(double x, double r, double t, double flutua)
    {
        double b = 57 - flutua;
        MantoRasgado(x-14, x+13, b, t, 7, V(x-8,25+r, x+8,25+r, x+11,38+r, x+13,b-4), V(x-14,b-4, x-11,38+r));
        Forma(Sombra, x+1,29+r, x+5,29+r, x+7,b-6, x+4,b-3, x-1,b-6);
        Forma(Dobra, x-7,30+r, x-4,30+r, x-6,b-5, x-10,b-5); Forma(Luz, x+7,28+r, x+9,29+r, x+12,b-7, x+10,b-7);
        Ombros(x, 25+r); Cinto(x-8, 40+r, 17); Ponto(x+2, 39+r, Osso, 3, 3); Ponto(x+3, 40+r, Vazio);
    }
    void Sentado(double x, double dy, double t)
    {
        MantoRasgado(x-19, x+19, 59+dy, t, 9, V(x-8,32+dy, x+8,32+dy, x+13,45+dy, x+19,53+dy), V(x-19,53+dy, x-13,45+dy));
        Forma(Sombra, x-3,35+dy, x+4,35+dy, x+8,49+dy, x-7,49+dy);
        Forma(Dobra, x-15,50+dy, x,46+dy, x+15,50+dy, x+12,54+dy, x,52+dy, x-12,54+dy); Forma(Luz, x-13,46+dy, x-9,38+dy, x-7,38+dy, x-9,48+dy);
        Ombros(x, 31+dy);
    }

    // Junta as camadas: aura atrás, corpo contornado, efeitos na frente.
    int[] Montar(Action corpo, Action atras, Action frente)
    {
        Array.Clear(tela, 0, tela.Length); corpo(); Contornar();
        var c = tela; tela = new int[Lado * Lado]; atras();
        for (int i = 0; i < c.Length; i++)
        {
            int a = c[i] >> 24 & 255, r = 255 - a, b = tela[i]; if (a == 0) continue;
            tela[i] = a + (b >> 24 & 255) * r / 255 << 24 | (c[i] >> 16 & 255) + (b >> 16 & 255) * r / 255 << 16 | (c[i] >> 8 & 255) + (b >> 8 & 255) * r / 255 << 8 | (c[i] & 255) + (b & 255) * r / 255;
        }
        if (frente != null) frente(); alfa = 1;
        return tela;
    }

    // O brilho da lâmina sobe e desce sem parar, cada pose no seu ritmo. Começa forte, para não apagar na troca de pose.
    public double Brilho;
    void Pulsar(double t, double periodo, double fraco, double forte) { Brilho = fraco + (forte - fraco) * (.5 + .5 * Cos(t * 2 * Math.PI / periodo)); }
    void HaloSabre(double[] meio) { Halo(meio[0], meio[1], 9 + 8 * Brilho, .25 + Brilho); }

    // Com o mouse em cima, ele abre os olhos. O golpe vai de 0 a 1; negativo é a guarda. O recuo puxa a lâmina
    // antes de descer, e o retorno a leva de volta à guarda.
    public bool Olhando;
    public double Golpe = -1, Recuo, Retorno;

    public int[] Quadro(string pose, double t)
    {
        double[] fio = null;
        if (pose == "ataque") return Ataque(t);
        if (pose == "atento")
        {
            // De pé, imóvel; só a cabeça acompanha você.
            Pulsar(t, 3600, .1, .9);
            double r = R(Sen(t / 900) * .6), x = 28; int olha = new[] { 0, 0, 1, 2, 2, 0, -1 }[(int)(t / 850) % 7];
            return Montar(() => { EmPe(x, r, t, 0); Braco(x-8, 30+r, x-13, 44+r); fio = Sabre(x+14, 39+r, 1.35, 19, t); Braco(x+8, 30+r, x+14, 38+r); Cabeca(x-1+olha, 15+r, t % 3700 < 130 ? "fechados" : "abertos"); },
                () => { Aura(t * .8, x, 58, 13, 1); HaloSabre(fio); }, null);
        }
        if (pose == "resmungo")
        {
            // Encara você e balança a cabeça, em reprovação; a lâmina pulsa depressa.
            double x = 28, nega = R(Sen(t / 170) * 2), r = R(Sen(t / 240) * .6);
            Pulsar(t, 900, .3, 1);
            return Montar(() => { EmPe(x, r, t * 1.4, 0); Braco(x-8, 30+r, x-13, 44+r); fio = Sabre(x+14, 39+r, 1.35, 19, t); Braco(x+8, 30+r, x+14, 38+r); Cabeca(x-1+nega, 16+r, "furia"); },
                () => { Aura(t * 1.4, x, 58, 15, 1.3); Halo(x, 16, 13, .8); HaloSabre(fio); }, null);
        }
        if (pose == "intervalo")
        {
            // Recolhido sobre o sabre cravado no chão, que respira devagar.
            Pulsar(t, 5200, .05, .6);
            double r = R(Sen(t / 1500) * .8), x = 30;
            return Montar(() => { Sentado(x, 0, t * .3); Cabeca(x+1, 27+r, Olhando ? "abertos" : "apagados"); fio = Sabre(x+15, 36, 1.5, 21, t); Braco(x+9, 36+r, x+14, 35); Braco(x-9, 36+r, x-9, 48); },
                () => { Aura(t * .35, x, 58, 14, .55); HaloSabre(fio); }, null);
        }
        if (pose == "vitoria")
        {
            // Ergue a lâmina e a aura explode.
            Pulsar(t, 900, .6, 1);
            double f = 2 + R(Sen(t / 300) * 1.4), x = 29;
            return Montar(() => { EmPe(x, 2-f, t * 1.6, f); Sabre(x+15, 28-f, -1.45, 23, t); Braco(x+8, 32-f, x+15, 29-f); Braco(x-9, 32-f, x-15, 40-f); Cabeca(x-1, 19-f, "furia"); },
                () => { Aura(t * 1.9, x, 58, 18, 1.5); Halo(x+14, 14, 13, 1.3); },
                () => { for (int i = 0; i < 10; i++) { double k = (t / 1000 + i / 10.0) % 1, g = i * 2.4; alfa = 1 - k; Ponto(x+14 + Cos(g) * k * 17, 15 + Sen(g) * k * 15 - k * 4, i % 2 != 0 ? Sangue : Quente); } });
        }
        {
            // Paz: medita no ar, com o sabre suspenso à frente, brilhando no ritmo da respiração.
            Pulsar(t, 3600, .1, 1);
            double f = R(Sen(t / 1000) * 1.5), r = R(Sen(t / 1000 - 1) * .7), x = 32;
            return Montar(() => { Sentado(x, f-4, t * .5); Cabeca(x-1, 21+f+r, Olhando ? "abertos" : "fechados"); Braco(x-9, 34+f, x-11, 46+f); Braco(x+9, 34+f, x+11, 46+f); Sabre(20, 48-f, 0, 28, t); },
                () => { Aura(t * .6, x, 58, 15, .85); Halo(x, 47, 14 + 6 * Brilho, .15 + .75 * Brilho); }, null);
        }
    }

    // Em guarda até golpear. A cabeça vem antes da lâmina, que nunca se esconde atrás do capuz.
    int[] Ataque(double t)
    {
        double corte = Golpe;
        Pulsar(t, 500, .75, 1);
        double v = Sen(t / 150) * 2, x = 25, a = corte < 0 ? (Retorno > 0 ? .6 - 1.55 * Retorno : -.95 - .4 * Recuo) + Sen(t / 60) * .02 : -1.35 + 1.95 * Math.Pow(Math.Min(1, corte * 1.6), 1.6), mx = x + 11, my = 36;
        int treme = (int)(t / 90) % 2; double[] foco = null;
        return Montar(() =>
        {
            Forma(Sombra, x-4,26, x-13,31+v*.5, x-20,38+v, x-24,48-v, x-18,45+v, x-19,54-v, x-13,49+v, x-11,57, x-4,47);
            Forma(Dobra, x-4,26, x-12,32+v*.5, x-17,39+v, x-11,40+v, x-4,40);
            Forma(Sombra, x-5,42, x+3,42, x-6,57, x-14,57); Forma(Dobra, x+1,42, x+9,42, x+15,49, x+14,57, x+9,57, x+8,51);
            Ponto(x-15, 55, Ferro, 9, 3); Ponto(x+9, 55, Ferro, 9, 3); Ponto(x+17, 56, Osso, 1, 2);
            Forma(Manto, x-8,26, x+8,25, x+10,46, x+7,43, x+5,51, x+2,45, x-1,52, x-4,45, x-7,49); Forma(Sombra, x,30, x+4,30, x+5,43, x+1,43);
            Ombros(x, 25); Cinto(x-7, 40, 16); Ponto(x+2, 39, Osso, 3, 3); Ponto(x+3, 40, Vazio);
            Cabeca(x+3, 16 + (corte < 0 ? 0 : 2), "furia");
            foco = Sabre(mx, my, a, 24, t);
            Braco(x-5, 30, mx - Cos(a) * 6, my - Sen(a) * 6); Braco(x+8, 29, mx - Cos(a), my - Sen(a));
        }, () => { Aura(t * 1.7, x, 58, 16, 1.5); Halo(foco[0], foco[1], 15 + treme, 1.2 * Brilho); }, () =>
        {
            if (corte >= 0) for (int i = 1; i < 8; i++) { double b = a - .15 - i * .13 * (1 - corte); alfa = .5 * (1 - i / 8.0); Traco(i < 3 ? Quente : Sangue, mx + Cos(b) * 13, my + Sen(b) * 13, mx + Cos(b) * 24, my + Sen(b) * 24, 2); }
        });
    }
}
