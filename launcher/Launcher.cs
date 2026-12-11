// Boost Performance CS2 - lançador (.exe)
// Leva o app (Boost Performance CS2.ps1) e o LEIA-ME dentro de si, extrai para
// %LOCALAPPDATA%\BoostPerformanceCS2\app\<versão> e abre com o PowerShell do Windows.
// O próprio app pede a permissão de administrador.
// Criado por DNL - https://steamcommunity.com/id/danninu/
using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;

[assembly: AssemblyTitle("Boost Performance CS2")]
[assembly: AssemblyDescription("Assistente em etapas para otimizar o PC para o CS2")]
[assembly: AssemblyCompany("DNL")]
[assembly: AssemblyProduct("Boost Performance CS2")]
[assembly: AssemblyCopyright("DNL - steamcommunity.com/id/danninu")]
[assembly: AssemblyVersion(Launcher.VersaoNum)]
[assembly: AssemblyFileVersion(Launcher.VersaoNum)]

static class Launcher {
    public const string Versao = "__VERSAO__";        // ex.: v.20
    public const string VersaoNum = "__VERSAONUM__";  // ex.: 0.20.0.0

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern int MessageBoxW(IntPtr h, string texto, string titulo, uint tipo);

    [STAThread]
    static void Main() {
        try {
            Assembly asm = Assembly.GetExecutingAssembly();
            string exe = asm.Location;
            string pasta = Path.Combine(Path.Combine(Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "BoostPerformanceCS2"), "app"), Versao);
            Directory.CreateDirectory(pasta);
            foreach (string nome in new string[] { "Boost Performance CS2.ps1", "LEIA-ME.txt" }) {
                using (Stream s = asm.GetManifestResourceStream(nome)) {
                    if (s == null) throw new Exception("Arquivo interno não encontrado: " + nome);
                    using (FileStream f = File.Create(Path.Combine(pasta, nome))) { s.CopyTo(f); }
                }
            }
            string ps1 = Path.Combine(pasta, "Boost Performance CS2.ps1");
            string powershell = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
            ProcessStartInfo psi = new ProcessStartInfo(powershell,
                "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File \"" + ps1 + "\" -ExePath \"" + exe + "\"");
            psi.UseShellExecute = false;
            psi.CreateNoWindow = true;
            psi.WorkingDirectory = pasta;
            Process.Start(psi);
        } catch (Exception e) {
            MessageBoxW(IntPtr.Zero, "Não deu para abrir o Boost Performance CS2:\n\n" + e.Message, "Boost Performance CS2", 0x30);
        }
    }
}
