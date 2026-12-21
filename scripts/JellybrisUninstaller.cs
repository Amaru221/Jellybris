// Per-user uninstaller for Jellybris on Windows.
//
// It removes shortcuts, the Add/Remove Programs entry, the installation
// folder and (optionally) local app data. The running executable is copied to
// a temporary folder first so the installation folder itself can be deleted.

using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Reflection;
using System.Text;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

namespace JellybrisUninstaller
{
    internal static class Program
    {
        private const string AppDisplayName = "Jellybris";
        private const string UninstallerExeName = "Uninstall-Jellybris.exe";
        private const string RegistryKeyPath =
            @"Software\Microsoft\Windows\CurrentVersion\Uninstall\Jellybris";
        private const string AppDataSubfolder = @"Amaru221\Jellybris";

        [STAThread]
        private static int Main(string[] args)
        {
            bool silent = false;
            bool purge = false;
            bool cleanupMode = false;
            int waitPid = 0;
            string requestedDir = null;

            foreach (string rawArg in args)
            {
                string arg = (rawArg ?? "").Trim();
                if (arg.Equals("/silent", StringComparison.OrdinalIgnoreCase) ||
                    arg.Equals("/s", StringComparison.OrdinalIgnoreCase) ||
                    arg.Equals("--silent", StringComparison.OrdinalIgnoreCase))
                {
                    silent = true;
                }
                else if (arg.Equals("/purge", StringComparison.OrdinalIgnoreCase) ||
                         arg.Equals("--purge", StringComparison.OrdinalIgnoreCase))
                {
                    purge = true;
                }
                else if (arg.Equals("/cleanup", StringComparison.OrdinalIgnoreCase) ||
                         arg.Equals("--cleanup", StringComparison.OrdinalIgnoreCase))
                {
                    cleanupMode = true;
                }
                else if (arg.StartsWith("/waitpid=", StringComparison.OrdinalIgnoreCase))
                {
                    int.TryParse(arg.Substring(9).Trim(), out waitPid);
                }
                else if (arg.StartsWith("/dir=", StringComparison.OrdinalIgnoreCase))
                {
                    string value = arg.Substring(5).Trim().Trim('"');
                    if (value.Length > 0) requestedDir = value;
                }
            }

            try
            {
                if (cleanupMode)
                {
                    return RunCleanup(requestedDir, purge, silent, waitPid);
                }
                return PrepareAndSpawn(requestedDir, silent, purge);
            }
            catch (Exception ex)
            {
                WriteErrorLog(ex);
                if (!silent)
                {
                    MessageBox.Show(
                        "No se pudo desinstalar Jellybris:\r\n" + ex.Message,
                        AppDisplayName,
                        MessageBoxButtons.OK,
                        MessageBoxIcon.Error);
                }
                return 1;
            }
        }

        private static string DefaultInstallDir()
        {
            return Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "Programs",
                AppDisplayName);
        }

        private static bool PathsEqual(string a, string b)
        {
            return string.Equals(
                Path.GetFullPath(a).TrimEnd('\\'),
                Path.GetFullPath(b).TrimEnd('\\'),
                StringComparison.OrdinalIgnoreCase);
        }

        private static bool IsSafeInstallDir(string path)
        {
            if (string.IsNullOrEmpty(path)) return false;
            string full = Path.GetFullPath(path).TrimEnd('\\');
            string root = Path.GetPathRoot(full);
            if (string.IsNullOrEmpty(root)) return false;
            if (string.Equals(full, root.TrimEnd('\\'), StringComparison.OrdinalIgnoreCase)) return false;
            if (full.Length < 4) return false;
            return true;
        }

        private static int PrepareAndSpawn(string requestedDir, bool silent, bool purge)
        {
            string defaultDir = Path.GetFullPath(DefaultInstallDir()).TrimEnd('\\');
            string currentDir = Path.GetFullPath(
                Path.GetDirectoryName(Assembly.GetExecutingAssembly().Location))
                .TrimEnd('\\');
            string targetDir = requestedDir != null
                ? Path.GetFullPath(requestedDir).TrimEnd('\\')
                : (PathsEqual(currentDir, defaultDir) ? currentDir : defaultDir);

            if (!IsSafeInstallDir(targetDir))
            {
                throw new InvalidOperationException(
                    "La ruta de instalación no es válida: " + targetDir);
            }

            if (!silent)
            {
                bool hasInstallation = Directory.Exists(targetDir) || RegistryKeyExists();
                using (UninstallForm form = new UninstallForm(targetDir, hasInstallation))
                {
                    if (form.ShowDialog() != DialogResult.OK) return 0;
                    purge = form.PurgeData;
                }
            }

            if (!Directory.Exists(targetDir) && !RegistryKeyExists())
            {
                return 0;
            }

            string tempDir = Path.Combine(
                Path.GetTempPath(),
                "Jellybris-Uninstall-" + Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(tempDir);
            string tempExe = Path.Combine(tempDir, UninstallerExeName);
            File.Copy(Assembly.GetExecutingAssembly().Location, tempExe, true);

            StringBuilder arguments = new StringBuilder();
            arguments.Append("/cleanup /dir=\"");
            arguments.Append(targetDir);
            arguments.Append("\"");
            if (purge) arguments.Append(" /purge");
            if (silent) arguments.Append(" /silent");
            arguments.Append(" /waitpid=");
            arguments.Append(Process.GetCurrentProcess().Id.ToString());

            ProcessStartInfo info = new ProcessStartInfo(tempExe, arguments.ToString());
            info.UseShellExecute = false;
            info.WorkingDirectory = tempDir;
            Process.Start(info);
            return 0;
        }

        private static bool RegistryKeyExists()
        {
            try
            {
                using (RegistryKey key = Registry.CurrentUser.OpenSubKey(RegistryKeyPath))
                {
                    return key != null;
                }
            }
            catch
            {
                return false;
            }
        }

        private static int RunCleanup(string requestedDir, bool purge, bool silent, int waitPid)
        {
            if (waitPid > 0)
            {
                try
                {
                    Process parent = Process.GetProcessById(waitPid);
                    parent.WaitForExit(10000);
                }
                catch
                {
                    // Parent already exited.
                }
            }

            string targetDir = string.IsNullOrEmpty(requestedDir)
                ? DefaultInstallDir()
                : requestedDir;
            if (!IsSafeInstallDir(targetDir))
            {
                throw new InvalidOperationException(
                    "La ruta de instalación no es válida: " + targetDir);
            }
            targetDir = Path.GetFullPath(targetDir).TrimEnd('\\');

            KillAppProcesses();
            Thread.Sleep(350);
            RemoveShortcuts();
            RemoveRegistryEntry();

            bool removed = DeleteDirectoryWithRetries(targetDir, 12, 250);
            if (!removed)
            {
                try
                {
                    RunHidden("cmd.exe", "/c rmdir /s /q \"" + targetDir + "\"");
                    Thread.Sleep(300);
                    removed = !Directory.Exists(targetDir);
                }
                catch
                {
                    // Keep removed=false; the warning is shown below.
                }
            }

            if (purge)
            {
                string appData = Path.Combine(
                    Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
                    AppDataSubfolder);
                DeleteDirectoryWithRetries(appData, 6, 200);
            }

            if (!silent)
            {
                if (removed)
                {
                    MessageBox.Show(
                        "Jellybris se desinstaló correctamente.",
                        AppDisplayName,
                        MessageBoxButtons.OK,
                        MessageBoxIcon.Information);
                }
                else
                {
                    MessageBox.Show(
                        "No se pudieron eliminar algunos archivos de Jellybris. " +
                        "Cierra la aplicación e inténtalo de nuevo.",
                        AppDisplayName,
                        MessageBoxButtons.OK,
                        MessageBoxIcon.Warning);
                }
            }

            ScheduleSelfCleanup(targetDir);
            return removed ? 0 : 1;
        }

        private static void KillAppProcesses()
        {
            foreach (Process process in Process.GetProcessesByName("jellybris"))
            {
                try
                {
                    process.Kill();
                    process.WaitForExit(3000);
                }
                catch
                {
                    // Process may have already exited.
                }
            }
        }

        private static void RemoveShortcuts()
        {
            string desktop = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
            string startMenu = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
                "Microsoft", "Windows", "Start Menu", "Programs");
            string[] shortcuts = new string[]
            {
                Path.Combine(desktop, AppDisplayName + ".lnk"),
                Path.Combine(startMenu, AppDisplayName + ".lnk")
            };
            foreach (string shortcut in shortcuts)
            {
                try
                {
                    if (File.Exists(shortcut)) File.Delete(shortcut);
                }
                catch
                {
                    // Best-effort cleanup.
                }
            }
        }

        private static void RemoveRegistryEntry()
        {
            try
            {
                Registry.CurrentUser.DeleteSubKeyTree(RegistryKeyPath, false);
            }
            catch
            {
                // Best-effort cleanup.
            }
        }

        private static bool DeleteDirectoryWithRetries(string path, int attempts, int delayMs)
        {
            if (string.IsNullOrEmpty(path)) return true;
            for (int i = 0; i < attempts; i++)
            {
                try
                {
                    if (Directory.Exists(path)) Directory.Delete(path, true);
                    else if (File.Exists(path)) File.Delete(path);
                    return true;
                }
                catch
                {
                    Thread.Sleep(delayMs);
                }
            }
            return !Directory.Exists(path) && !File.Exists(path);
        }

        private static void ScheduleSelfCleanup(string targetDir)
        {
            try
            {
                string currentExe = Assembly.GetExecutingAssembly().Location;
                string currentDir = Path.GetFullPath(Path.GetDirectoryName(currentExe)).TrimEnd('\\');
                string tempRoot = Path.GetFullPath(Path.GetTempPath()).TrimEnd('\\');
                bool insideTemp = currentDir.StartsWith(
                    tempRoot + Path.DirectorySeparatorChar,
                    StringComparison.OrdinalIgnoreCase);
                bool sameAsTarget = string.Equals(
                    currentDir, targetDir, StringComparison.OrdinalIgnoreCase);
                if (!insideTemp && !sameAsTarget) return;
                RunHidden(
                    "cmd.exe",
                    "/c ping 127.0.0.1 -n 2 > nul & rmdir /s /q \"" + currentDir + "\"");
            }
            catch
            {
                // The temporary copy can stay in %TEMP% if cleanup scheduling fails.
            }
        }

        private static void RunHidden(string fileName, string arguments)
        {
            ProcessStartInfo info = new ProcessStartInfo(fileName, arguments);
            info.UseShellExecute = false;
            info.CreateNoWindow = true;
            info.WindowStyle = ProcessWindowStyle.Hidden;
            Process.Start(info);
        }

        private static void WriteErrorLog(Exception ex)
        {
            try
            {
                File.WriteAllText(
                    Path.Combine(Path.GetTempPath(), "jellybris-uninstaller-error.log"),
                    ex.ToString());
            }
            catch
            {
                // Diagnostics are best-effort only.
            }
        }
    }

    internal sealed class UninstallForm : Form
    {
        private readonly CheckBox _purgeCheck;
        private readonly Button _uninstallButton;
        private readonly Button _cancelButton;

        public bool PurgeData
        {
            get { return _purgeCheck.Checked; }
        }

        public UninstallForm(string installDir, bool hasInstallation)
        {
            Text = "Desinstalar Jellybris";
            ClientSize = new Size(540, 265);
            FormBorderStyle = FormBorderStyle.FixedDialog;
            MaximizeBox = false;
            MinimizeBox = false;
            StartPosition = FormStartPosition.CenterScreen;
            BackColor = Color.FromArgb(246, 247, 251);
            Font = new Font("Segoe UI", 9.5f);
            try
            {
                Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
            }
            catch
            {
                // Keep the default icon if extraction is not possible.
            }

            Label title = new Label();
            title.Text = "Desinstalar Jellybris";
            title.Font = new Font("Segoe UI", 16f, FontStyle.Bold);
            title.AutoSize = true;
            title.Location = new Point(24, 20);
            Controls.Add(title);

            Label description = new Label();
            description.Text = hasInstallation
                ? "Se eliminará Jellybris, sus accesos directos y el registro de Aplicaciones. " +
                  "Tus libros descargados no se eliminarán."
                : "No se encontró una instalación de Jellybris, pero se limpiarán los accesos directos y el registro.";
            description.AutoSize = false;
            description.Location = new Point(28, 62);
            description.Size = new Size(484, 44);
            Controls.Add(description);

            Label pathLabel = new Label();
            pathLabel.Text = "Carpeta de instalación: " + installDir;
            pathLabel.AutoSize = false;
            pathLabel.AutoEllipsis = true;
            pathLabel.Location = new Point(28, 114);
            pathLabel.Size = new Size(484, 22);
            Controls.Add(pathLabel);

            _purgeCheck = new CheckBox();
            _purgeCheck.Text =
                "Eliminar también los datos locales y la sesión (no borra tus libros descargados)";
            _purgeCheck.AutoSize = false;
            _purgeCheck.Location = new Point(28, 150);
            _purgeCheck.Size = new Size(484, 24);
            Controls.Add(_purgeCheck);

            _uninstallButton = new Button();
            _uninstallButton.Text = "Desinstalar";
            _uninstallButton.Location = new Point(316, 211);
            _uninstallButton.Size = new Size(100, 30);
            _uninstallButton.DialogResult = DialogResult.OK;
            Controls.Add(_uninstallButton);

            _cancelButton = new Button();
            _cancelButton.Text = "Cancelar";
            _cancelButton.Location = new Point(422, 211);
            _cancelButton.Size = new Size(90, 30);
            _cancelButton.DialogResult = DialogResult.Cancel;
            Controls.Add(_cancelButton);

            AcceptButton = _uninstallButton;
            CancelButton = _cancelButton;
        }
    }
}
