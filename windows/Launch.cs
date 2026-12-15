using System;
using System.IO;
using System.Diagnostics;
using System.Collections.Generic;
using System.Threading;
using System.Windows.Forms;

internal static class Launch {
    private static void Move(string from, string to) {
        for (int i = 0; ; i++) {
            try {
                if (Directory.Exists(from)) Directory.Move(from, to);
                else File.Move(from, to);
                return;
            } catch (IOException) {
                if (i >= 15) throw;
            } catch (UnauthorizedAccessException) {
                if (i >= 15) throw;
            }
            Thread.Sleep(350);
        }
    }

    // Apply.exe runs from an isolated staging directory on the same volume.
    // Replace only the portable distribution. User preferences live in AppData.
    private static void Apply(string staging, int pid) {
        DirectoryInfo stage = new DirectoryInfo(staging);
        if (!stage.Name.StartsWith(".tryvoha-") || stage.Parent == null ||
            Path.GetFileName(Application.ExecutablePath) != "Apply.exe")
            throw new InvalidOperationException();
        string root = stage.Parent.FullName;
        string fresh = Path.Combine(staging, "new");
        string backup = Path.Combine(staging, "old");
        string exe = Path.Combine(root, "Tryvoha.exe");
        if (!File.Exists(exe) || !File.Exists(Path.Combine(fresh,"app","metadata.json")))
            throw new IOException("Неповне оновлення.");
        try {
            using (Process app = Process.GetProcessById(pid)) {
                if (!app.WaitForExit(30000)) throw new IOException("Програма все ще працює.");
            }
        } catch (ArgumentException) { /* already exited */ }
        Directory.CreateDirectory(backup);
        string[] names = {"runtime", "app", "Tryvoha.exe", "README.md", "LICENSE",
                          "MAP-LICENSE.txt", "POWER-LICENSES.txt", "QT.md", "LGPL-3.txt", "GPL-3.txt"};
        var undo = new Stack<Action>();
        try {
            foreach (string name in names) {
                string src = Path.Combine(fresh, name);
                string dst = Path.Combine(root, name);
                string saved = Path.Combine(backup, name);
                if (File.Exists(dst) || Directory.Exists(dst)) {
                    Move(dst, saved);
                    undo.Push(delegate { Move(saved, dst); });
                }
                Move(src, dst);
                undo.Push(delegate { Move(dst, src); });
            }
            Start(exe, root);
        } catch {
            while (undo.Count != 0) undo.Pop()();
            Start(exe, root);
            throw;
        }
        try { Directory.Delete(backup, true); } catch (IOException) { }
        catch (UnauthorizedAccessException) { }
        // The replacement launcher can remove the now-unused helper after exit.
        File.WriteAllText(Path.Combine(staging, "finished"), "ok");
    }

    private static void Start(string exe, string root) {
        var proc = new ProcessStartInfo(exe);
        proc.WorkingDirectory = root;
        proc.UseShellExecute = false;
        Process.Start(proc);
    }

    [STAThread]
    private static void Main(string[] args) {
        string root = AppDomain.CurrentDomain.BaseDirectory;
        try {
            if (args.Length == 2 && args[0] == "--apply") {
                Apply(root, Int32.Parse(args[1]));
                return;
            }
            var proc = new ProcessStartInfo(
                Path.Combine(root, @"runtime\pythonw.exe"),
                "-B \"" + Path.Combine(root, @"app\desktop.py") + "\"");
            proc.WorkingDirectory = root;
            proc.UseShellExecute = false;
            Process.Start(proc);
        } catch (Exception e) {
            MessageBox.Show((args.Length > 0 ? "Оновлення не завершено.\n" :
                              "Розпакуйте архів повністю.\n") + e.Message, "Тривога");
        }
    }
}
