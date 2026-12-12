using System;
using System.IO;
using System.Windows.Forms;

class AppTest
{
    [STAThread]
    static int Main(string[] args)
    {
        Application.EnableVisualStyles();
        using (var app = new ProfilePad(args[0])) {
            app.ShowInTaskbar = false;
            app.Opacity = 0;
            app.Show();
            Application.DoEvents();
            var note = (TextBox)app.Controls.Find("Note", true)[0];
            var receipt = (Label)app.Controls.Find("Receipt", true)[0];
            if (args[1] == "save") {
                note.Text = args[2];
                ((Button)app.Controls.Find("Save", true)[0]).PerformClick();
                if (!receipt.Text.StartsWith("Saved ")) return 2;
            } else if (note.Text != args[2] || !receipt.Text.StartsWith("Opened ")) {
                return 3;
            }
            Console.WriteLine(receipt.Text.Substring(receipt.Text.IndexOf(' ') + 1));
        }
        return 0;
    }
}
