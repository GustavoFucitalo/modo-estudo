// O idioma das janelas do programa. O texto em português é a chave, e ingles.json traz a tradução.
using System;
using System.Collections.Generic;
using System.IO;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;
using System.Windows.Forms;

static class Idioma
{
    static Dictionary<string, object> ingles;
    static bool emIngles;
    static DateTime olhou = DateTime.MinValue;

    public static string T(string texto)
    {
        // A escolha pode mudar com o ícone no ar: confere de novo a cada 2 segundos.
        if ((DateTime.UtcNow - olhou).TotalSeconds > 2) { emIngles = Ler(); olhou = DateTime.UtcNow; }
        object traduzido;
        return emIngles && ingles.TryGetValue(texto, out traduzido) ? (string)traduzido : texto;
    }

    static bool Ler()
    {
        try
        {
            // avisos.ps1 diz qual configuração está em uso; sem isso, vale a do app instalado.
            string config = Environment.GetEnvironmentVariable("MODO_ESTUDO_CONFIG");
            if (string.IsNullOrEmpty(config)) config = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData), @"ModoEstudo\config.json");
            if (!Regex.IsMatch(File.ReadAllText(config), "\"idioma\"\\s*:\\s*\"en\"")) return false;
            if (ingles == null) ingles = (Dictionary<string, object>)new JavaScriptSerializer().DeserializeObject(File.ReadAllText(Path.Combine(Path.GetDirectoryName(Application.ExecutablePath), "ingles.json")));
            return true;
        }
        catch (IOException) { return ingles != null && emIngles; }
        catch (UnauthorizedAccessException) { return false; }
        catch (ArgumentException) { return false; }
    }
}
