// Os sons do Espectro. O zumbido do sabre fica por baixo, sem parar, e as falas e os golpes tocam por cima.
using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;

class Som
{
    const int Taxa = 44100, Blocos = 4, Quadros = Taxa / 50;
    // Do pedido até sair na caixa de som, em milésimos: a imagem espera este tempo.
    public const int Atraso = 50;

    class Trecho { public short[] Dados; public int Onde; public double Volume = 1; public bool Saindo; }

    // O zumbido: quem anima diz a força e o tom, e aqui eles mudam aos poucos, sem estalos.
    public volatile float Forca, Tom = 1;

    readonly Dictionary<string, short[]> guardados = new Dictionary<string, short[]>();
    readonly List<Trecho> tocando = new List<Trecho>();
    readonly AutoResetEvent acorda = new AutoResetEvent(false);
    readonly short[] fundo;
    readonly IntPtr[] cabecas = new IntPtr[Blocos], areas = new IntPtr[Blocos];
    readonly short[] bloco = new short[Quadros * 2];
    IntPtr saida;
    double posicao, forca, tom = 1, abafa = 1;

    public Som()
    {
        fundo = Dados("descanso.wav");
        for (int i = 0; i < Blocos; i++) { cabecas[i] = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(Cabeca))); areas[i] = Marshal.AllocHGlobal(bloco.Length * 2); }
        new Thread(Girar) { IsBackground = true, Priority = ThreadPriority.Highest }.Start();
    }

    // Todos os arquivos são estéreo, 16 bits, 44100 Hz, e vão dentro do programa.
    short[] Dados(string nome)
    {
        short[] d;
        if (guardados.TryGetValue(nome, out d)) return d;
        using (Stream s = typeof(Som).Assembly.GetManifestResourceStream(nome))
        {
            var b = new byte[s.Length]; int lido = 0, n; while ((n = s.Read(b, lido, b.Length - lido)) > 0) lido += n;
            d = new short[(b.Length - 44) / 4 * 2]; Buffer.BlockCopy(b, 44, d, 0, d.Length * 2);
        }
        return guardados[nome] = d;
    }

    // De 0 a 100 para a força do som, numa curva que o ouvido sente como regular.
    public static double Ganho(int volume) { return Math.Pow(volume / 100.0, 1.5); }

    public int Duracao(string nome) { return (int)(Dados(nome).Length / 2 * 1000L / Taxa); }

    // Uma fala ou golpe por vez: o anterior some depressa, sem corte seco.
    public void Tocar(string nome, double volume)
    {
        var d = Dados(nome);
        lock (tocando) { foreach (var t in tocando) t.Saindo = true; tocando.Add(new Trecho { Dados = d, Volume = volume }); }
        acorda.Set();
    }

    public void Calar() { lock (tocando) foreach (var t in tocando) t.Saindo = true; }

    void Girar()
    {
        while (true)
        {
            bool quieto; lock (tocando) quieto = tocando.Count == 0 && Forca == 0 && forca < .0005;
            // Sem nada para tocar, devolve a placa de som.
            if (quieto) { Fechar(); acorda.WaitOne(100); continue; }
            if (saida == IntPtr.Zero && !Abrir()) { lock (tocando) tocando.Clear(); Thread.Sleep(2000); continue; }
            for (int i = 0; i < Blocos; i++)
            {
                var c = (Cabeca)Marshal.PtrToStructure(cabecas[i], typeof(Cabeca));
                if ((c.Estado & 1) == 0) continue;
                Misturar(); Marshal.Copy(bloco, 0, areas[i], bloco.Length);
                c.Estado &= ~1; Marshal.StructureToPtr(c, cabecas[i], false);
                // A saída de som mudou ou sumiu: fecha e tenta de novo.
                if (waveOutWrite(saida, cabecas[i], Marshal.SizeOf(typeof(Cabeca))) != 0) { Fechar(); Thread.Sleep(500); break; }
            }
            if (saida != IntPtr.Zero) acorda.WaitOne(100);
        }
    }

    void Misturar()
    {
        lock (tocando)
        {
            double alvoForca = Forca, alvoTom = Tom, alvoAbafa = tocando.Exists(t => !t.Saindo) ? .45 : 1;
            int n = fundo.Length / 2;
            for (int i = 0; i < Quadros; i++)
            {
                forca += (alvoForca - forca) * .00025; tom += (alvoTom - tom) * .0005; abafa += (alvoAbafa - abafa) * .0004;
                int j = (int)posicao, k = j + 1 == n ? 0 : j + 1; double f = posicao - j, v = forca * abafa;
                double e = (fundo[j * 2] * (1 - f) + fundo[k * 2] * f) * v, d = (fundo[j * 2 + 1] * (1 - f) + fundo[k * 2 + 1] * f) * v;
                posicao += tom; if (posicao >= n) posicao -= n;
                foreach (var t in tocando)
                {
                    if (t.Onde >= t.Dados.Length) continue;
                    e += t.Dados[t.Onde] * t.Volume; d += t.Dados[t.Onde + 1] * t.Volume; t.Onde += 2;
                    if (t.Saindo) t.Volume *= .998;
                }
                bloco[i * 2] = Limitar(e); bloco[i * 2 + 1] = Limitar(d);
            }
            tocando.RemoveAll(t => t.Onde >= t.Dados.Length || t.Volume < .001);
        }
    }

    // Perto do máximo, arredonda em vez de estourar.
    static short Limitar(double v)
    {
        double a = Math.Abs(v); if (a > 28000) a = 28000 + 4700 * Math.Tanh((a - 28000) / 4700);
        return (short)(v < 0 ? -a : a);
    }

    bool Abrir()
    {
        var f = new Formato { Tipo = 1, Canais = 2, Taxa = Taxa, PorSegundo = Taxa * 4, Alinhamento = 4, Bits = 16 };
        if (waveOutOpen(out saida, -1, ref f, acorda.SafeWaitHandle.DangerousGetHandle(), IntPtr.Zero, 0x50000) != 0) { saida = IntPtr.Zero; return false; }
        for (int i = 0; i < Blocos; i++)
        {
            Marshal.StructureToPtr(new Cabeca { Dados = areas[i], Tamanho = bloco.Length * 2 }, cabecas[i], false);
            waveOutPrepareHeader(saida, cabecas[i], Marshal.SizeOf(typeof(Cabeca)));
            var c = (Cabeca)Marshal.PtrToStructure(cabecas[i], typeof(Cabeca)); c.Estado |= 1; Marshal.StructureToPtr(c, cabecas[i], false);
        }
        return true;
    }

    void Fechar()
    {
        if (saida == IntPtr.Zero) return;
        waveOutReset(saida); foreach (var c in cabecas) waveOutUnprepareHeader(saida, c, Marshal.SizeOf(typeof(Cabeca)));
        waveOutClose(saida); saida = IntPtr.Zero;
    }

    [StructLayout(LayoutKind.Sequential, Pack = 2)] struct Formato { public short Tipo, Canais; public int Taxa, PorSegundo; public short Alinhamento, Bits, Extra; }
    [StructLayout(LayoutKind.Sequential)] struct Cabeca { public IntPtr Dados; public int Tamanho, Gravado; public IntPtr Meu; public int Estado, Voltas; public IntPtr Proxima, Reserva; }
    [DllImport("winmm.dll")] static extern int waveOutOpen(out IntPtr s, int aparelho, ref Formato f, IntPtr aviso, IntPtr dado, int modo);
    [DllImport("winmm.dll")] static extern int waveOutPrepareHeader(IntPtr s, IntPtr c, int t);
    [DllImport("winmm.dll")] static extern int waveOutUnprepareHeader(IntPtr s, IntPtr c, int t);
    [DllImport("winmm.dll")] static extern int waveOutWrite(IntPtr s, IntPtr c, int t);
    [DllImport("winmm.dll")] static extern int waveOutReset(IntPtr s);
    [DllImport("winmm.dll")] static extern int waveOutClose(IntPtr s);
}
