// Silver Daggers launcher: runs silverdaggers-patcher.ps1 (update, then start EverQuest) from the folder this program is in.
// Same as "Play Silver Daggers.bat", but with the Silver Daggers icon. Build: build-launcher.bat
using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;

[assembly: System.Reflection.AssemblyTitle("Silver Daggers - Update & Play")]
[assembly: System.Reflection.AssemblyProduct("Silver Daggers")]
[assembly: System.Reflection.AssemblyVersion("1.0.0.0")]

static class SilverDaggers {
    [STAThread]
    static void Main() {
        string dir = AppDomain.CurrentDomain.BaseDirectory;
        string script = Path.Combine(dir, "silverdaggers-patcher.ps1");
        if (!File.Exists(script)) {
            MessageBox.Show("silverdaggers-patcher.ps1 is missing. Keep this program in your EverQuest folder.",
                "Silver Daggers", MessageBoxButtons.OK, MessageBoxIcon.Warning);
            return;
        }
        var psi = new ProcessStartInfo("powershell.exe",
            "-NoProfile -ExecutionPolicy Bypass -File \"" + script + "\"");
        psi.WorkingDirectory = dir;
        psi.UseShellExecute = false;
        Process.Start(psi);
    }
}
