// SPDX-License-Identifier: MPL-2.0
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Runtime.Serialization;
using System.Runtime.Serialization.Json;
using System.Runtime.InteropServices;
using System.Reflection;
using System.Threading;
using System.Windows.Forms;

[assembly: AssemblyTitle("Kat")]
[assembly: AssemblyProduct("Kat")]
[assembly: AssemblyCompany("Kat")]
[assembly: AssemblyDescription("Kat Windows profile launcher")]
[assembly: AssemblyVersion("0.1.0.0")]
[assembly: AssemblyFileVersion("0.1.0.0")]
[assembly: AssemblyInformationalVersion("0.1.0-preview")]

[DataContract]
sealed class KatProfile {
    [DataMember] public string Id;
    [DataMember] public string Name;
    public override string ToString() { return Name; }
}

sealed class ProfileStore {
    readonly string root;
    readonly string index;
    readonly DataContractJsonSerializer serializer =
        new DataContractJsonSerializer(typeof(List<KatProfile>));
    public readonly List<KatProfile> Profiles;

    public static void CheckDirectoryChain(string path) {
        for (DirectoryInfo dir = new DirectoryInfo(Path.GetFullPath(path));
             dir != null; dir = dir.Parent) {
            if (dir.Exists && (dir.Attributes & FileAttributes.ReparsePoint) != 0)
                throw new IOException("Thư mục profile không được dùng symbolic link hoặc junction.");
        }
    }

    public ProfileStore(string dataRoot) {
        root = Path.GetFullPath(dataRoot);
        CheckDirectoryChain(root);
        Directory.CreateDirectory(root);
        index = Path.Combine(root, "profiles.json");
        if (File.Exists(index)) {
            if ((File.GetAttributes(index) & FileAttributes.ReparsePoint) != 0)
                throw new IOException("Danh mục profile không được là liên kết.");
            using (var file = File.OpenRead(index))
                Profiles = (List<KatProfile>)serializer.ReadObject(file);
            if (Profiles == null) throw new IOException("Danh mục profile bị lỗi.");
        } else Profiles = new List<KatProfile>();
        var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (var profile in Profiles) {
            ProfilePath(profile);
            ValidateName(profile.Name);
            if (!seen.Add(profile.Id)) throw new IOException("Danh mục chứa profile trùng.");
        }
    }

    public string ProfilePath(KatProfile profile) {
        Guid parsed;
        if (profile == null || !Guid.TryParseExact(profile.Id, "N", out parsed))
            throw new IOException("Mã profile không hợp lệ.");
        string path = Path.Combine(root, "Profiles", parsed.ToString("N"));
        CheckDirectoryChain(path);
        return path;
    }

    static void ValidateName(string name) {
        if (String.IsNullOrWhiteSpace(name) || name.Length > 60 || name.Any(Char.IsControl))
            throw new ArgumentException("Tên profile cần có từ 1 đến 60 ký tự.");
    }

    public KatProfile Add(string name) {
        name = name.Trim();
        ValidateName(name);
        var profile = new KatProfile { Id = Guid.NewGuid().ToString("N"), Name = name };
        Profiles.Add(profile);
        string temporary = index + "." + Guid.NewGuid().ToString("N") + ".tmp";
        try {
            using (var file = new FileStream(temporary, FileMode.CreateNew, FileAccess.Write, FileShare.None)) {
                serializer.WriteObject(file, Profiles);
                file.Flush(true);
            }
            if (File.Exists(index)) File.Replace(temporary, index, null);
            else File.Move(temporary, index);
        } catch {
            Profiles.Remove(profile);
            throw;
        }
        return profile;
    }

    public void Open(KatProfile profile) {
        string engine = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "Application", "brave.exe");
        if (!File.Exists(engine)) throw new FileNotFoundException("Thiếu bộ máy trình duyệt Kat. Hãy giải nén toàn bộ bản Kat.", engine);
        string data = ProfilePath(profile);
        Directory.CreateDirectory(data);
        var start = new ProcessStartInfo(engine,
            "--user-data-dir=\"" + data + "\" --no-first-run --no-default-browser-check --new-window about:blank");
        start.UseShellExecute = false;
        start.WorkingDirectory = Path.GetDirectoryName(engine);
        Process.Start(start);
    }
}

sealed class KatWindow : Form {
    readonly ProfileStore store;
    readonly ListBox profiles = new ListBox();
    readonly TextBox name = new TextBox();

    public KatWindow(ProfileStore profileStore) {
        store = profileStore;
        Text = "Kat";
        Font = new Font("Segoe UI", 11);
        ClientSize = new Size(470, 365);
        FormBorderStyle = FormBorderStyle.FixedDialog;
        MaximizeBox = false;
        StartPosition = FormStartPosition.CenterScreen;
        Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        var title = new Label { Text = "Kat · Chọn profile", AutoSize = true, Left = 24, Top = 22, Font = new Font("Segoe UI", 18, FontStyle.Bold) };
        var hint = new Label { Text = "Mỗi profile giữ đăng nhập và dữ liệu riêng.", AutoSize = true, Left = 24, Top = 65 };
        profiles.SetBounds(24, 98, 422, 130);
        profiles.AccessibleName = "Danh sách profile";
        profiles.IntegralHeight = false;
        profiles.DoubleClick += delegate { OpenSelected(); };
        name.SetBounds(24, 261, 280, 30);
        name.AccessibleName = "Tên profile mới";
        name.MaxLength = 60;
        var nameLabel = new Label { Text = "Tên profile mới", AutoSize = true, Left = 24, Top = 236 };
        var add = new Button { Text = "Thêm profile", Left = 316, Top = 258, Width = 130, Height = 35 };
        add.Click += delegate {
            try { var item = store.Add(name.Text); RefreshProfiles(); profiles.SelectedItem = item; name.Clear(); }
            catch (Exception error) { ShowError(error); }
        };
        var open = new Button { Text = "Mở Kat", Left = 316, Top = 311, Width = 130, Height = 35 };
        open.Click += delegate { OpenSelected(); };
        AcceptButton = open;
        Controls.AddRange(new Control[] { title, hint, profiles, nameLabel, name, add, open });
        RefreshProfiles();
    }
    void RefreshProfiles() {
        profiles.Items.Clear();
        foreach (var profile in store.Profiles) profiles.Items.Add(profile);
        if (profiles.Items.Count > 0) profiles.SelectedIndex = 0;
    }
    void OpenSelected() {
        if (profiles.SelectedItem == null) return;
        try { store.Open((KatProfile)profiles.SelectedItem); }
        catch (Exception error) { ShowError(error); }
    }
    static void ShowError(Exception error) {
        MessageBox.Show(error.Message, "Kat", MessageBoxButtons.OK, MessageBoxIcon.Warning);
    }
}

static class Program {
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    [return: MarshalAs(UnmanagedType.U1)]
    static extern bool CreateSymbolicLink(string link, string target, int flags);
    [STAThread]
    static int Main(string[] args) {
        if (args.Length == 2 && args[0] == "--self-test") return SelfTest(args[1]);
        if (args.Length != 0) return 2;
        bool created;
        using (var mutex = new Mutex(true, "Local\\Kat.ProfileManager." + System.Security.Principal.WindowsIdentity.GetCurrent().User.Value, out created)) {
            if (!created) {
                MessageBox.Show("Trình quản lý profile Kat đang mở.", "Kat");
                return 0;
            }
            try {
                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);
                var store = new ProfileStore(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Kat"));
                if (store.Profiles.Count == 0) { store.Add("Cá nhân"); store.Add("Công việc"); }
                Application.Run(new KatWindow(store));
                return 0;
            } catch (Exception error) {
                MessageBox.Show(error.Message, "Kat", MessageBoxButtons.OK, MessageBoxIcon.Error);
                return 1;
            }
        }
    }

    static int SelfTest(string qaParent) {
        string qaRoot = Path.Combine(Path.GetFullPath(qaParent), "launcher-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(qaRoot);
        var results = new List<string>();
        try {
            var store = new ProfileStore(Path.Combine(qaRoot, "data"));
            var a = store.Add("Cá nhân");
            var b = store.Add("Công việc");
            if (store.ProfilePath(a) == store.ProfilePath(b)) throw new Exception("Profiles share a path");
            results.Add("PASS: distinct profile directories");
            Directory.CreateDirectory(store.ProfilePath(a));
            File.WriteAllText(Path.Combine(store.ProfilePath(a), "sentinel"), "A");
            if (File.Exists(Path.Combine(store.ProfilePath(b), "sentinel"))) throw new Exception("Sentinel leaked");
            results.Add("PASS: separate launcher storage (not a browser isolation test)");
            var reloaded = new ProfileStore(Path.Combine(qaRoot, "data"));
            if (reloaded.Profiles.Count != 2 || reloaded.Profiles[0].Id != a.Id || reloaded.Profiles[1].Name != "Công việc")
                throw new Exception("Profile persistence failed");
            results.Add("PASS: persisted names, UUIDs and UTF-8");
            bool rejected = false;
            try { store.ProfilePath(new KatProfile { Id = "../../escape", Name = "x" }); } catch (IOException) { rejected = true; }
            if (!rejected) throw new Exception("Traversal accepted");
            results.Add("PASS: path traversal rejected");
            rejected = false;
            try { store.Add("\n"); } catch (ArgumentException) { rejected = true; }
            if (!rejected) throw new Exception("Invalid name accepted");
            results.Add("PASS: invalid name rejected");
            string corruptRoot = Path.Combine(qaRoot, "corrupt");
            Directory.CreateDirectory(corruptRoot);
            string corruptIndex = Path.Combine(corruptRoot, "profiles.json");
            File.WriteAllText(corruptIndex, "not-json");
            rejected = false;
            try { new ProfileStore(corruptRoot); } catch (SerializationException) { rejected = true; }
            if (!rejected || File.ReadAllText(corruptIndex) != "not-json") throw new Exception("Corrupt index was accepted or overwritten");
            results.Add("PASS: corrupt profile index rejected without overwriting data");
            string linkedRoot = Path.Combine(qaRoot, "linked");
            if (!CreateSymbolicLink(linkedRoot, Path.Combine(qaRoot, "data"), 3))
                throw new IOException("QA symbolic link creation failed: " + Marshal.GetLastWin32Error());
            rejected = false;
            try { new ProfileStore(linkedRoot); } catch (IOException) { rejected = true; }
            if (!rejected) throw new Exception("Linked profile root accepted");
            results.Add("PASS: symbolic-link profile root rejected");
            File.WriteAllText(Path.Combine(qaRoot, "result.txt"), String.Join(Environment.NewLine, results));
            return 0;
        } catch (Exception error) {
            results.Add("FAIL: " + error);
            File.WriteAllText(Path.Combine(qaRoot, "result.txt"), String.Join(Environment.NewLine, results));
            return 1;
        }
    }
}
