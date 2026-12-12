using System;
using System.Drawing;
using System.IO;
using System.Security.Cryptography;
using System.Security.Principal;
using System.Text;
using System.Windows.Forms;
using Microsoft.Win32;

public sealed class ProfilePad : Form
{
    private readonly TextBox note = new TextBox();
    private readonly Label receipt = new Label();
    private readonly string file;

    public ProfilePad() : this(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData)) { }

    public ProfilePad(string applicationData)
    {
        string folder = Path.Combine(applicationData, "AvdPilot");
        file = Path.Combine(folder, "profile-note.txt");
        Text = "Profile Pad";
        ClientSize = new Size(560, 310);
        MinimumSize = new Size(450, 290);
        var panel = new TableLayoutPanel { Dock = DockStyle.Fill, Padding = new Padding(12), ColumnCount = 1, RowCount = 4 };
        panel.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        panel.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        panel.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        panel.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        var session = new Label { AutoSize = true, Text = String.Format("{0} on {1}   |   {2}",
            WindowsIdentity.GetCurrent().Name, Environment.MachineName, ProfileStatus()) };
        note.Name = "Note";
        note.Multiline = true;
        note.ScrollBars = ScrollBars.Vertical;
        note.Dock = DockStyle.Fill;
        var save = new Button { Name = "Save", Text = "Save note", AutoSize = true };
        save.Click += delegate {
            try { SaveNote(); } catch (Exception error) { receipt.Text = "Save failed: " + error.Message; }
        };
        receipt.Name = "Receipt";
        receipt.AutoSize = true;
        receipt.MaximumSize = new Size(490, 0);
        panel.Controls.Add(session, 0, 0);
        panel.Controls.Add(note, 0, 1);
        panel.Controls.Add(save, 0, 2);
        panel.Controls.Add(receipt, 0, 3);
        Controls.Add(panel);
        if (File.Exists(file)) {
            note.Text = File.ReadAllText(file, Encoding.UTF8);
            receipt.Text = "Opened " + Digest(file);
        }
    }

    private static string ProfileStatus()
    {
        string sid = WindowsIdentity.GetCurrent().User.Value;
        using (var key = Registry.LocalMachine.OpenSubKey(@"SOFTWARE\FSLogix\Profiles\Sessions\" + sid)) {
            if (key != null && Convert.ToInt32(key.GetValue("Status", -1)) == 0 && Convert.ToInt32(key.GetValue("Error", 0)) == 0)
                return "FSLogix profile attached";
        }
        return "FSLogix attachment unconfirmed";
    }

    private void SaveNote()
    {
        Directory.CreateDirectory(Path.GetDirectoryName(file));
        string temporary = file + "." + Guid.NewGuid().ToString("N") + ".tmp";
        try {
            File.WriteAllText(temporary, note.Text, new UTF8Encoding(false));
            if (File.Exists(file)) File.Replace(temporary, file, null);
            else File.Move(temporary, file);
            receipt.Text = "Saved " + Digest(file);
        } finally {
            if (File.Exists(temporary)) File.Delete(temporary);
        }
    }

    private static string Digest(string path)
    {
        using (var input = File.OpenRead(path))
        using (var sha = SHA256.Create()) {
            return BitConverter.ToString(sha.ComputeHash(input)).Replace("-", "");
        }
    }

    [STAThread]
    public static void Main()
    {
        Application.EnableVisualStyles();
        Application.Run(new ProfilePad());
    }
}
