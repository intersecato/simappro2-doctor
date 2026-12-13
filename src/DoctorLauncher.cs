using System;
using System.Diagnostics;
using System.IO;

namespace SimAppPro2Doctor
{
    internal static class Program
    {
        private static int Main(string[] args)
        {
            string baseDir = AppDomain.CurrentDomain.BaseDirectory;
            string scriptPath = Path.Combine(baseDir, "doctor.ps1");

            if (!File.Exists(scriptPath))
            {
                Console.Error.WriteLine("Error: doctor.ps1 not found next to executable: " + scriptPath);
                PauseIfInteractive(args.Length == 0);
                return 1;
            }

            if (args.Length > 0)
            {
                string action = args[0].ToLowerInvariant();
                string extra = args.Length > 1 ? " " + string.Join(" ", QuoteArgs(args, 1)) : "";
                return RunDoctor(scriptPath, "-Action " + action + extra);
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
                        RunDoctor(scriptPath, "-Action check");
                        PauseIfInteractive(true);
                        break;
                    case '2':
                        RunDoctor(scriptPath, "-Action apply");
                        PauseIfInteractive(true);
                        break;
                    case '3':
                        RunDoctor(scriptPath, "-Action list");
                        Console.WriteLine();
                        Console.Write("Enter patch ID (empty to cancel): ");
                        string patchId = (Console.ReadLine() ?? string.Empty).Trim();
                        if (!string.IsNullOrEmpty(patchId))
                        {
                            RunDoctor(scriptPath, "-Action apply -Patch \"" + patchId.Replace("\"", "") + "\"");
                        }
                        PauseIfInteractive(true);
                        break;
                    case '4':
                        RunDoctor(scriptPath, "-Action restore");
                        PauseIfInteractive(true);
                        break;
                    case '5':
                        RunDoctor(scriptPath, "-Action list");
                        PauseIfInteractive(true);
                        break;
                    case '6':
                        return 0;
                }
            }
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
