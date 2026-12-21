// Autonomous Windows installer for Jellybris.
//
// The release ZIP is embedded as the "JellybrisPayload.zip" managed resource
// by scripts/package_windows.ps1. The installer extracts it to the per-user
// install folder, creates Desktop/Start Menu shortcuts and optionally launches
// the application. It targets the .NET Framework 4.x included with Windows, so
// the installer itself has no external runtime dependencies.
//
// Silent/test mode:
//   Jellybris-Setup-Windows-x64.exe /silent [/dir=<path>] [/no-shortcuts]

using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Threading.Tasks;
using System.Windows.Forms;
using Microsoft.Win32;

namespace JellybrisSetup
{
    internal static class Program
    {
        private const string PayloadResource = "JellybrisPayload.zip";
        private const string AppExeName = "jellybris.exe";
        private const string UninstallerExeName = "Uninstall-Jellybris.exe";
        private const string AppDisplayName = "Jellybris";
        private const string UninstallRegistryKey =
            @"Software\Microsoft\Windows\CurrentVersion\Uninstall\Jellybris";

        [STAThread]
        private static int Main(string[] args)
        {
            bool silent = false;
            bool createShortcuts = true;
            string installDir = DefaultInstallDir();

            foreach (string rawArg in args)
            {
                string arg = (rawArg ?? "").Trim();
                if (arg.Equals("/silent", StringComparison.OrdinalIgnoreCase) ||
                    arg.Equals("/s", StringComparison.OrdinalIgnoreCase) ||
                    arg.Equals("--silent", StringComparison.OrdinalIgnoreCase))
                {
                    silent = true;
                }
                else if (arg.Equals("/no-shortcuts", StringComparison.OrdinalIgnoreCase))
                {
                    createShortcuts = false;
                }
                else if (arg.StartsWith("/dir=", StringComparison.OrdinalIgnoreCase))
                {
                    string value = arg.Substring(5).Trim().Trim('"');
                    if (value.Length > 0) installDir = Path.GetFullPath(value);
                }
            }

            if (silent)
            {
                try
                {
                    Install(installDir, createShortcuts, null);
                    return 0;
                }
                catch (Exception ex)
                {
                    try
                    {
                        File.WriteAllText(
                            Path.Combine(Path.GetTempPath(), "jellybris-installer-error.log"),
                            ex.ToString());
                    }
                    catch
                    {
                        // Best-effort diagnostics only.
                    }
                    return 1;
                }
            }

            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.Run(new InstallerForm(installDir, createShortcuts));
            return 0;
        }

        public static string DefaultInstallDir()
        {
            return Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "Programs",
                AppDisplayName);
        }

        public static void Install(string installDir, bool createShortcuts, Action<int, string> report)
        {
            string installFull = Path.GetFullPath(installDir);
            string installPrefix = installFull.TrimEnd(Path.DirectorySeparatorChar) +
                Path.DirectorySeparatorChar.ToString();
            foreach (Process process in Process.GetProcessesByName("jellybris"))
            {
                try
                {
                    string processPath = process.MainModule == null
                        ? null
                        : process.MainModule.FileName;
                    if (!string.IsNullOrEmpty(processPath) &&
                        Path.GetFullPath(processPath).StartsWith(
                            installPrefix, StringComparison.OrdinalIgnoreCase))
                    {
                        throw new InvalidOperationException(
                            "Jellybris está en ejecución. Ciérralo antes de instalar o actualizar.");
                    }
                }
                catch (InvalidOperationException)
                {
                    throw;
                }
                catch
                {
                    // If the process path cannot be read, continue; file copy errors are reported.
                }
            }

            Directory.CreateDirectory(installFull);
            string prefix = installPrefix;

            using (Stream payload = Assembly.GetExecutingAssembly()
                       .GetManifestResourceStream(PayloadResource))
            {
                if (payload == null)
                {
                    throw new InvalidOperationException(
                        "El paquete de instalación integrado no está disponible.");
                }

                using (ZipArchive archive = new ZipArchive(payload, ZipArchiveMode.Read))
                {
                    int total = Math.Max(1, archive.Entries.Count);
                    int current = 0;
                    foreach (ZipArchiveEntry entry in archive.Entries)
                    {
                        current++;
                        string relative = entry.FullName.Replace('\\', '/');
                        string destination = Path.GetFullPath(
                            Path.Combine(installFull, relative.Replace('/', Path.DirectorySeparatorChar)));
                        if (!destination.StartsWith(prefix, StringComparison.OrdinalIgnoreCase) &&
                            !destination.Equals(installFull.TrimEnd(Path.DirectorySeparatorChar),
                                StringComparison.OrdinalIgnoreCase))
                        {
                            throw new InvalidOperationException(
                                "El paquete contiene una ruta no válida: " + entry.FullName);
                        }

                        if (relative.EndsWith("/") || entry.Name.Length == 0)
                        {
                            Directory.CreateDirectory(destination);
                        }
                        else
                        {
                            string parent = Path.GetDirectoryName(destination);
                            if (!string.IsNullOrEmpty(parent)) Directory.CreateDirectory(parent);
                            entry.ExtractToFile(destination, true);
                        }

                        if (report != null)
                        {
                            int percent = (int)Math.Round((current * 100.0) / total);
                            report(Math.Min(100, percent), "Extrayendo archivos... " + entry.FullName);
                        }
                    }
                }
            }

            string exePath = Path.Combine(installFull, AppExeName);
            if (!File.Exists(exePath))
            {
                throw new InvalidOperationException(
                    "La instalación no contiene " + AppExeName + ".");
            }
            string uninstallerPath = Path.Combine(installFull, UninstallerExeName);
            if (!File.Exists(uninstallerPath))
            {
                throw new InvalidOperationException(
                    "La instalación no contiene " + UninstallerExeName + ".");
            }

            if (createShortcuts)
            {
                string desktop = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
                string startMenu = Path.Combine(
                    Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
                    "Microsoft", "Windows", "Start Menu", "Programs");
                Directory.CreateDirectory(startMenu);
                CreateShortcut(
                    Path.Combine(desktop, AppDisplayName + ".lnk"),
                    exePath, installFull);
                CreateShortcut(
                    Path.Combine(startMenu, AppDisplayName + ".lnk"),
                    exePath, installFull);
            }

            RegisterUninstallEntry(installFull, exePath, uninstallerPath);

            if (report != null)
            {
                report(100, "Instalación completada.");
            }
        }

        private static string ReadInstalledVersion(string installDir)
        {
            try
            {
                string versionFile = Path.Combine(installDir, "VERSION");
                if (File.Exists(versionFile))
                {
                    string version = File.ReadAllText(versionFile).Trim();
                    if (version.Length > 0) return version;
                }
            }
            catch
            {
                // Fall back to a neutral version below.
            }
            return "1.0.0";
        }

        private static long GetDirectorySize(string directory)
        {
            long total = 0;
            try
            {
                foreach (string file in Directory.GetFiles(directory, "*", SearchOption.AllDirectories))
                {
                    try { total += new FileInfo(file).Length; }
                    catch { }
                }
            }
            catch
            {
                // EstimatedSize is informational only.
            }
            return total;
        }

        private static void RegisterUninstallEntry(
            string installDir,
            string exePath,
            string uninstallerPath)
        {
            using (RegistryKey key = Registry.CurrentUser.CreateSubKey(UninstallRegistryKey))
            {
                if (key == null) return;
                key.SetValue("DisplayName", AppDisplayName, RegistryValueKind.String);
                key.SetValue("DisplayVersion", ReadInstalledVersion(installDir),
                    RegistryValueKind.String);
                key.SetValue("Publisher", "Amaru221", RegistryValueKind.String);
                key.SetValue("DisplayIcon", "\"" + exePath + "\",0",
                    RegistryValueKind.String);
                key.SetValue("InstallLocation", installDir, RegistryValueKind.String);
                string uninstallCommand = "\"" + uninstallerPath + "\"";
                key.SetValue("UninstallString", uninstallCommand, RegistryValueKind.String);
                key.SetValue("QuietUninstallString", uninstallCommand + " /silent",
                    RegistryValueKind.String);
                object existingDate = key.GetValue("InstallDate");
                if (existingDate == null ||
                    string.IsNullOrEmpty(existingDate.ToString()))
                {
                    key.SetValue("InstallDate", DateTime.Now.ToString("yyyyMMdd"),
                        RegistryValueKind.String);
                }
                long sizeKb = Math.Max(1L, (GetDirectorySize(installDir) + 1023L) / 1024L);
                if (sizeKb <= int.MaxValue)
                {
                    key.SetValue("EstimatedSize", (int)sizeKb, RegistryValueKind.DWord);
                }
                key.SetValue("NoModify", 1, RegistryValueKind.DWord);
                key.SetValue("NoRepair", 1, RegistryValueKind.DWord);
                key.SetValue("URLInfoAbout", "https://github.com/Amaru221/Jellybris",
                    RegistryValueKind.String);
                key.SetValue("URLUpdateInfo",
                    "https://github.com/Amaru221/Jellybris/releases/latest",
                    RegistryValueKind.String);
            }
        }

        private static void CreateShortcut(string linkPath, string targetPath, string workingDir)
        {
            Type shellType = Type.GetTypeFromProgID("WScript.Shell");
            if (shellType == null)
            {
                throw new InvalidOperationException(
                    "No se pudo crear el acceso directo (WScript.Shell no disponible).");
            }
            dynamic shell = Activator.CreateInstance(shellType);
            dynamic shortcut = shell.CreateShortcut(linkPath);
            shortcut.TargetPath = targetPath;
            shortcut.WorkingDirectory = workingDir;
            shortcut.IconLocation = targetPath + ",0";
            shortcut.Description = "Jellybris - libros, cómics, PDFs y audiolibros desde Jellyfin";
            shortcut.Save();
        }
    }

    internal sealed class InstallerForm : Form
    {
        private readonly string _installDir;
        private readonly bool _createShortcuts;
        private readonly Label _pathLabel;
        private readonly Label _statusLabel;
        private readonly ProgressBar _progress;
        private readonly Button _installButton;
        private readonly Button _closeButton;
        private readonly CheckBox _launchCheck;
        private bool _installed;
        private bool _busy;

        public InstallerForm(string installDir, bool createShortcuts)
        {
            _installDir = installDir;
            _createShortcuts = createShortcuts;

            Text = "Instalador de Jellybris";
            ClientSize = new Size(540, 310);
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

            PictureBox logo = new PictureBox();
            logo.Location = new Point(24, 22);
            logo.Size = new Size(56, 56);
            logo.SizeMode = PictureBoxSizeMode.Zoom;
            try
            {
                logo.Image = Icon.ExtractAssociatedIcon(Application.ExecutablePath).ToBitmap();
            }
            catch
            {
                logo.Visible = false;
            }
            Controls.Add(logo);

            Label title = new Label();
            title.Text = "Jellybris";
            title.Font = new Font("Segoe UI", 18f, FontStyle.Bold);
            title.AutoSize = true;
            title.Location = new Point(96, 20);
            Controls.Add(title);

            Label subtitle = new Label();
            subtitle.Text = "Instalador autónomo para Windows x64";
            subtitle.AutoSize = true;
            subtitle.Location = new Point(99, 52);
            Controls.Add(subtitle);

            Label description = new Label();
            description.Text =
                "Instala Jellybris para tu usuario y crea accesos directos en el Escritorio y el menú Inicio. " +
                "Podrás desinstalarlo desde Configuración → Aplicaciones o con el desinstalador incluido. " +
                "No requiere permisos de administrador.";
            description.AutoSize = false;
            description.Location = new Point(28, 96);
            description.Size = new Size(484, 52);
            Controls.Add(description);

            _pathLabel = new Label();
            _pathLabel.Text = "Carpeta de instalación: " + _installDir;
            _pathLabel.AutoSize = false;
            _pathLabel.AutoEllipsis = true;
            _pathLabel.Location = new Point(28, 142);
            _pathLabel.Size = new Size(484, 22);
            Controls.Add(_pathLabel);

            _progress = new ProgressBar();
            _progress.Location = new Point(28, 174);
            _progress.Size = new Size(484, 20);
            _progress.Minimum = 0;
            _progress.Maximum = 100;
            _progress.Style = ProgressBarStyle.Continuous;
            Controls.Add(_progress);

            _statusLabel = new Label();
            _statusLabel.Text = "Listo para instalar.";
            _statusLabel.AutoSize = false;
            _statusLabel.AutoEllipsis = true;
            _statusLabel.Location = new Point(28, 200);
            _statusLabel.Size = new Size(484, 22);
            Controls.Add(_statusLabel);

            _launchCheck = new CheckBox();
            _launchCheck.Text = "Abrir Jellybris al finalizar";
            _launchCheck.Checked = true;
            _launchCheck.AutoSize = true;
            _launchCheck.Location = new Point(28, 232);
            Controls.Add(_launchCheck);

            _installButton = new Button();
            _installButton.Text = "Instalar";
            _installButton.Location = new Point(332, 264);
            _installButton.Size = new Size(90, 30);
            _installButton.Click += InstallButtonClick;
            Controls.Add(_installButton);

            _closeButton = new Button();
            _closeButton.Text = "Cerrar";
            _closeButton.Location = new Point(428, 264);
            _closeButton.Size = new Size(84, 30);
            _closeButton.Click += CloseButtonClick;
            Controls.Add(_closeButton);

            AcceptButton = _installButton;
            CancelButton = _closeButton;
            FormClosing += FormClosingHandler;
        }

        private void InstallButtonClick(object sender, EventArgs e)
        {
            if (_busy || _installed) return;
            _busy = true;
            _installButton.Enabled = false;
            _closeButton.Enabled = false;
            _launchCheck.Enabled = false;
            _progress.Value = 0;
            _statusLabel.Text = "Preparando la instalación...";

            Task.Run(() => Program.Install(_installDir, _createShortcuts, (percent, status) =>
            {
                if (IsDisposed) return;
                try
                {
                    BeginInvoke(new Action(() =>
                    {
                        if (IsDisposed) return;
                        _progress.Value = Math.Max(0, Math.Min(100, percent));
                        _statusLabel.Text = status;
                    }));
                }
                catch
                {
                    // The form may be closing while the background task finishes.
                }
            })).ContinueWith(task =>
            {
                try
                {
                    if (IsDisposed) return;
                    BeginInvoke(new Action(() => InstallFinished(task)));
                }
                catch
                {
                    // Ignore UI updates after closing.
                }
            });
        }

        private void InstallFinished(Task task)
        {
            _busy = false;
            _closeButton.Enabled = true;
            if (task.IsFaulted)
            {
                Exception error = task.Exception == null
                    ? null
                    : task.Exception.GetBaseException();
                _statusLabel.Text = "No se pudo completar la instalación.";
                _installButton.Enabled = true;
                _launchCheck.Enabled = true;
                MessageBox.Show(this,
                    error == null ? "Error desconocido." : error.Message,
                    "Jellybris", MessageBoxButtons.OK, MessageBoxIcon.Error);
                return;
            }

            _installed = true;
            _progress.Value = 100;
            _statusLabel.Text = "Jellybris se instaló correctamente.";
            _closeButton.Text = "Finalizar";
            AcceptButton = _closeButton;
        }

        private void CloseButtonClick(object sender, EventArgs e)
        {
            Close();
        }

        private void FormClosingHandler(object sender, FormClosingEventArgs e)
        {
            if (_busy)
            {
                e.Cancel = true;
                return;
            }
            if (_installed && _launchCheck.Checked)
            {
                _launchCheck.Checked = false;
                try
                {
                    string exe = Path.Combine(_installDir, "jellybris.exe");
                    if (File.Exists(exe))
                    {
                        Process.Start(new ProcessStartInfo
                        {
                            FileName = exe,
                            WorkingDirectory = _installDir,
                            UseShellExecute = true
                        });
                    }
                }
                catch
                {
                    // Installation already succeeded; launching is best effort.
                }
            }
        }
    }
}
