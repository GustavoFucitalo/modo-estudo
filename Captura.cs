// Campo rápido para anotar uma distração sem sair do que você está fazendo.
using System;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Windows.Forms;

class Captura : Form
{
    static Captura aberta;

    readonly TextBox campo = new TextBox();
    readonly Font fonteCampo, fonteDica;
    readonly Bitmap fundoComLuz;
    readonly Rectangle areaCampo;
    readonly float escala;
    readonly IntPtr janelaAnterior;
    readonly Action<string> guardar;

    public static void Abrir(Action<string> guardar)
    {
        if (aberta != null) { aberta.Activate(); return; }
        aberta = new Captura(guardar);
        aberta.Show();
        aberta.Activate();
        aberta.campo.Focus();
    }

    Captura(Action<string> guardar)
    {
        this.guardar = guardar;
        janelaAnterior = GetForegroundWindow();

        Text = Idioma.T("Anotar para depois");
        FormBorderStyle = FormBorderStyle.None;
        ShowInTaskbar = false;
        TopMost = true;
        StartPosition = FormStartPosition.Manual;
        BackColor = Aviso.Fundo;
        DoubleBuffered = true;

        escala = DeviceDpi / 96f;
        fonteCampo = new Font("Segoe UI", Px(17), GraphicsUnit.Pixel);
        fonteDica = new Font("Segoe UI", Px(13), GraphicsUnit.Pixel);
        Size = new Size(Px(540), Px(128));
        Rectangle tela = Screen.FromPoint(Cursor.Position).Bounds;
        Location = new Point(tela.X + (tela.Width - Width) / 2, tela.Y + (tela.Height - Height) / 2);
        fundoComLuz = Aviso.Iluminar(Width, Height);

        areaCampo = new Rectangle(Px(28), Px(28), Width - Px(56), Px(46));
        Aviso.PrepararCampo(campo, areaCampo, fonteCampo, Idioma.T("Anotar para depois"), Px(14));
        campo.KeyDown += (o, e) =>
        {
            if (e.KeyCode != Keys.Enter && e.KeyCode != Keys.Escape) return;
            e.SuppressKeyPress = true;
            if (e.KeyCode == Keys.Enter && campo.Text.Trim() != "") this.guardar(campo.Text.Trim());
            // Devolve o teclado antes de fechar: depois, o Windows escolheria outra janela.
            SetForegroundWindow(janelaAnterior);
            Close();
        };
        Controls.Add(campo);
    }

    int Px(int n) { return (int)Math.Round(n * escala); }

    protected override CreateParams CreateParams
    {
        get
        {
            var p = base.CreateParams;
            p.ExStyle |= 0x80;        // não aparece no Alt+Tab
            p.ClassStyle |= 0x20000;  // sombra
            return p;
        }
    }

    protected override void OnHandleCreated(EventArgs e)
    {
        base.OnHandleCreated(e);
        Aviso.Moldura(Handle);
    }

    protected override void OnFormClosed(FormClosedEventArgs e)
    {
        aberta = null;
        base.OnFormClosed(e);
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        e.Graphics.DrawImageUnscaled(fundoComLuz, 0, 0);
        using (var cor = new SolidBrush(campo.BackColor)) e.Graphics.FillRectangle(cor, areaCampo);
        TextRenderer.DrawText(e.Graphics, Idioma.T("Enter guarda. Esc volta sem guardar."), fonteDica, new Point(Px(26), Px(88)), Aviso.Suave);
    }

    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr j);
}
