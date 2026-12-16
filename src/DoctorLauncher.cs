using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;

namespace SimAppPro2Doctor
{
    internal static class Program
    {
        private const string EmbeddedPrefix = "embedded/";

        private static int Main(string[] args)
        {
            string baseDir = AppDomain.CurrentDomain.BaseDirectory;
            string scriptPath = Path.Combine(baseDir, "doctor.ps1");
            string tempDir = null;
            string backupDirArg = "";
            bool isStandalone = false;

            try
            {
                if (!File.Exists(scriptPath))
                {
                    tempDir = ExtractEmbeddedPayload();
                    if (tempDir == null)
                    {
                        Console.Error.WriteLine("Error: doctor.ps1 not found next to executable: " + scriptPath);
                        PauseIfInteractive(args.Length == 0);
                        return 1;
                    }
                    scriptPath = Path.Combine(tempDir, "doctor.ps1");
                    isStandalone = true;
                    string backupDir = ResolveStandaloneBackupDir(baseDir);
                    backupDirArg = " -BackupDir \"" + backupDir.Replace("\"", "\\\"") + "\"";
                }

                if (args.Length > 0)
                {
                    string action = args[0].ToLowerInvariant();
                    string extra = args.Length > 1 ? " " + string.Join(" ", QuoteArgs(args, 1)) : "";
                    bool hasBackupArg = HasArg(args, "-backupdir");
                    string bd = (isStandalone && !hasBackupArg) ? backupDirArg : "";
                    return RunDoctor(scriptPath, "-Action " + action + bd + extra);
                }

                while (true)
                {
                    Console.Clear();
                    Console.WriteLine();
                    Console.WriteLine(" =============================================");
                    Console.WriteLine("  SimAppPro 2 Doctor (unofficial)");
                    Console.WriteLine(" =============================================");
                    Console.WriteLine();
                    Console.WriteLine("  1. Check status of all patches");
                    Console.WriteLine("  2. Apply all applicable patches");
                    Console.WriteLine("  3. Apply a single patch by ID");
                    Console.WriteLine("  4. Restore original files from backup");
                    Console.WriteLine("  5. List available patches");
                    Console.WriteLine("  6. Exit");
                    Console.WriteLine();
                    Console.Write("Select an option [1-6]: ");

                    ConsoleKeyInfo key = Console.ReadKey(true);
                    Console.WriteLine(key.KeyChar);

                    switch (key.KeyChar)
                    {
                        case '1':
                            RunDoctor(scriptPath, "-Action check" + backupDirArg);
                            PauseIfInteractive(true);
                            break;
                        case '2':
                            RunDoctor(scriptPath, "-Action apply" + backupDirArg);
                            PauseIfInteractive(true);
                            break;
                        case '3':
                            RunDoctor(scriptPath, "-Action list" + backupDirArg);
                            Console.WriteLine();
                            Console.Write("Enter patch ID (empty to cancel): ");
                            string patchId = (Console.ReadLine() ?? string.Empty).Trim();
                            if (!string.IsNullOrEmpty(patchId))
                            {
                                RunDoctor(scriptPath, "-Action apply" + backupDirArg + " -Patch \"" + patchId.Replace("\"", "") + "\"");
                            }
                            PauseIfInteractive(true);
                            break;
                        case '4':
                            RunDoctor(scriptPath, "-Action restore" + backupDirArg);
                            PauseIfInteractive(true);
                            break;
                        case '5':
                            RunDoctor(scriptPath, "-Action list" + backupDirArg);
                            PauseIfInteractive(true);
                            break;
                        case '6':
                            return 0;
                    }
                }
            }
            finally
            {
                if (tempDir != null)
                {
                    try { Directory.Delete(tempDir, true); } catch { }
                }
            }
        }

        private static string ExtractEmbeddedPayload()
        {
            Assembly asm = Assembly.GetExecutingAssembly();
            string[] names = asm.GetManifestResourceNames();
            bool foundDoctor = false;
            foreach (string n in names)
            {
                if (n == EmbeddedPrefix + "doctor.ps1")
                {
                    foundDoctor = true;
                    break;
                }
            }
            if (!foundDoctor) return null;

            string tempDir = Path.Combine(
                Path.GetTempPath(),
                "SimAppPro2-Doctor-" + Process.GetCurrentProcess().Id + "-" + Guid.NewGuid().ToString("N").Substring(0, 8)
            );
            Directory.CreateDirectory(tempDir);

            foreach (string resName in names)
            {
                if (!resName.StartsWith(EmbeddedPrefix, StringComparison.Ordinal)) continue;
                string relPath = resName.Substring(EmbeddedPrefix.Length).Replace('/', Path.DirectorySeparatorChar);
                string outPath = Path.Combine(tempDir, relPath);
                string outDir = Path.GetDirectoryName(outPath);
                if (!string.IsNullOrEmpty(outDir)) Directory.CreateDirectory(outDir);

                using (Stream src = asm.GetManifestResourceStream(resName))
                using (FileStream dst = File.Create(outPath))
                {
                    if (src != null) src.CopyTo(dst);
                }
            }

            return tempDir;
        }

        private static string ResolveStandaloneBackupDir(string baseDir)
        {
            string fullBase = Path.GetFullPath(baseDir).TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar;
            string fullTemp = Path.GetFullPath(Path.GetTempPath()).TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar;

            // If launched from a Temp folder (e.g. Chrome/ZIP preview), persist backups in LocalAppData
            if (fullBase.StartsWith(fullTemp, StringComparison.OrdinalIgnoreCase))
            {
                return Path.Combine(
                    Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                    "SimAppPro2-Doctor",
                    "backup"
                );
            }

            return Path.Combine(baseDir, "backup");
        }

        private static bool HasArg(string[] args, string nameLower)
        {
            for (int i = 0; i < args.Length; i++)
            {
                if (string.Equals(args[i], nameLower, StringComparison.OrdinalIgnoreCase))
                {
                    return true;
                }
            }
            return false;
        }

        private static string[] QuoteArgs(string[] args, int start)
        {
            string[] res = new string[args.Length - start];
            for (int i = start; i < args.Length; i++)
            {
                string a = args[i];
                res[i - start] = a.IndexOf(' ') >= 0 ? "\"" + a.Replace("\"", "\\\"") + "\"" : a;
            }
            return res;
        }

        private static int RunDoctor(string scriptPath, string doctorArgs)
        {
            Console.WriteLine();
            var psi = new ProcessStartInfo
            {
                FileName = "powershell.exe",
                Arguments = "-NoProfile -ExecutionPolicy Bypass -File \"" + scriptPath + "\" " + doctorArgs,
                UseShellExecute = false
            };

            using (Process proc = Process.Start(psi))
            {
                proc.WaitForExit();
                return proc.ExitCode;
            }
        }

        private static void PauseIfInteractive(bool pause)
        {
            if (!pause) return;
            Console.WriteLine();
            Console.Write("Press any key to continue...");
            Console.ReadKey(true);
        }
    }
}
