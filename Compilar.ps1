# Gera o ModoEstudo.exe a partir dos arquivos .cs, com o compilador que vem no Windows.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\comum.ps1"
$script:Idioma = Get-IdiomaInicial
$manifesto = "$env:TEMP\ModoEstudo.manifest"
[IO.File]::WriteAllText($manifesto, @'
<?xml version="1.0" encoding="utf-8"?>
<assembly manifestVersion="1.0" xmlns="urn:schemas-microsoft-com:asm.v1">
  <trustInfo xmlns="urn:schemas-microsoft-com:asm.v3"><security><requestedPrivileges><requestedExecutionLevel level="asInvoker" uiAccess="false"/></requestedPrivileges></security></trustInfo>
  <compatibility xmlns="urn:schemas-microsoft-com:compatibility.v1"><application><supportedOS Id="{8e0f7a12-bfb3-4fe8-b9a5-48fd50a15a9a}"/></application></compatibility>
  <application xmlns="urn:schemas-microsoft-com:asm.v3"><windowsSettings><dpiAware xmlns="http://schemas.microsoft.com/SMI/2005/WindowsSettings">true</dpiAware></windowsSettings></application>
</assembly>
'@)
$sons = Get-ChildItem "$PSScriptRoot\sons\*.wav" | ForEach-Object { "/resource:$($_.FullName),$($_.Name)" }
& "$env:SystemRoot\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /platform:x64 /optimize+ /codepage:65001 `
    "/out:$PSScriptRoot\ModoEstudo.exe" "/win32icon:$PSScriptRoot\icone.ico" "/win32manifest:$manifesto" `
    $sons `
    /r:System.dll /r:System.Core.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll /r:System.Web.Extensions.dll `
    "/lib:$env:SystemRoot\Microsoft.NET\Framework64\v4.0.30319\WPF" /r:UIAutomationClient.dll /r:UIAutomationTypes.dll /r:WindowsBase.dll `
    "/r:$PSScriptRoot\Microsoft.Web.WebView2.Core.dll" "/r:$PSScriptRoot\Microsoft.Web.WebView2.WinForms.dll" "$PSScriptRoot\ModoEstudo.cs" "$PSScriptRoot\Idioma.cs" "$PSScriptRoot\Aviso.cs" "$PSScriptRoot\Captura.cs" "$PSScriptRoot\Desenho.cs" "$PSScriptRoot\Espectro.cs" "$PSScriptRoot\Uso.cs" "$PSScriptRoot\Balao.cs" "$PSScriptRoot\Som.cs" "$PSScriptRoot\Bandeja.cs"
if ($LASTEXITCODE) { throw (T 'A compilação falhou.') }
