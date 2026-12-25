using System.Diagnostics;
using Microsoft.Win32;

namespace Peek;

internal static class Program
{
    [STAThread]
    public static int Main(string[] args)
    {
        var test = args.Contains("--self-test");
        var login = args.Contains("--login");
        var www = Path.Combine(AppContext.BaseDirectory, "www");
        LocalSite? server = null;
        try
        {
            if (test) Checks.Run(www).GetAwaiter().GetResult();
            ApplicationConfiguration.Initialize();
            using var icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath) ?? SystemIcons.Application;
            if (test)
            {
                using var panel = new Reminder(icon, () => { });
                panel.SetRemaining(120);
                using var bitmap = new Bitmap(panel.Width, panel.Height);
                panel.DrawToBitmap(bitmap, panel.ClientRectangle);
                var actions = panel.Controls.OfType<Button>().ToArray();
                if (actions.Length != 2 || actions.Any(b => Math.Abs(b.ForeColor.GetBrightness() - b.BackColor.GetBrightness()) < .65))
                    throw new InvalidOperationException("Check the reminder buttons.");
                using var power = new LaptopState();
                using var tray = new NotifyIcon { Icon = icon, Text = "Peek test" };
                Console.WriteLine("Passed native reminder, tray and power listener initialization.");
                return 0;
            }

            using var reopen = new EventWaitHandle(false, EventResetMode.AutoReset, @"Local\Peek.Desktop.Open");
            using var single = new Mutex(true, @"Local\Peek.Desktop.Instance", out bool first);
            if (!first)
            {
                if (!login) reopen.Set();
                return 0;
            }

            var root = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Peek");
            var archive = new Journal(root);
            server = new LocalSite(archive, www);
            Task.Run(() => server.StartAsync()).GetAwaiter().GetResult();
            using var context = new TrayApp(archive, server, icon, reopen);
            if (!login) context.Open();
            Application.Run(context);
            return 0;
        }
        catch (Exception e)
        {
            if (test) Console.Error.WriteLine(e);
            else MessageBox.Show("Peek couldn’t start. Check access to your local storage and try again.",
                "Peek", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
        finally
        {
            if (server != null) Task.Run(async () => await server.DisposeAsync()).GetAwaiter().GetResult();
        }
    }
}

internal sealed class TrayApp : ApplicationContext
{
    private readonly Journal journal;
    private readonly LocalSite site;
    private readonly Icon icon;
    private readonly EventWaitHandle reopen;
    private readonly LaptopState laptop = new();
    private readonly ContextMenuStrip menu = new();
    private readonly NotifyIcon tray;
    private readonly System.Windows.Forms.Timer timer = new() { Interval = 1000 };
    private Reminder? reminder;
    private bool paused, reportedError;
    private const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run";
    private const string StartupName = "PeekDesktop";
    private static string LoginCommand => "\"" + Application.ExecutablePath + "\" --login";

    public TrayApp(Journal journal, LocalSite site, Icon icon, EventWaitHandle reopen)
    {
        this.journal = journal;
        this.site = site;
        this.icon = icon;
        this.reopen = reopen;
        tray = new NotifyIcon { Text = "Peek", Icon = icon, ContextMenuStrip = menu, Visible = true };
        tray.MouseClick += (_, e) => { if (e.Button == MouseButtons.Left) Open(); };
        var status = new ToolStripMenuItem("Peek") { Enabled = false };
        menu.Items.Add(status);
        menu.Items.Add("Open Peek", null, (_, _) => Open());
        menu.Items.Add("View Memories", null, (_, _) => Open(true));
        menu.Items.Add("Show Archive in File Explorer", null, (_, _) => Launch(journal.Folder));
        menu.Items.Add(new ToolStripSeparator());
        var pause = menu.Items.Add("Pause Reminders", null, (_, _) => {
            paused = !paused;
            if (paused) HideReminder();
            else Tick();
        });
        var startup = new ToolStripMenuItem("Open at Login");
        menu.Items.Add(startup);
        startup.Click += (_, _) => {
            try
            {
                using var key = Registry.CurrentUser.CreateSubKey(RunKey);
                if (startup.Checked) key.DeleteValue(StartupName, false);
                else key.SetValue(StartupName, LoginCommand);
            }
            catch (Exception) { Warn("Windows couldn’t change Open at Login."); }
        };
        menu.Items.Add("Quit Peek", null, (_, _) => ExitThread());
        menu.Opening += (_, _) => {
            pause.Text = paused ? "Resume Reminders" : "Pause Reminders";
            try
            {
                using var registry = Registry.CurrentUser.OpenSubKey(RunKey);
                startup.Checked = registry?.GetValue(StartupName) as string == LoginCommand;
            }
            catch (Exception) { startup.Enabled = false; }
            var state = journal.State(DateTimeOffset.Now);
            status.Text = state.Saved ? "Today’s Peek is saved" : paused ? "Reminders paused" :
                state.Ring > 0 ? "Today’s reminder has started" :
                laptop.Open == null ? "Lid state unavailable · Start manually" : "Waiting for today’s surprise";
        };
        laptop.Unavailable += () => { site.Revoke(); HideReminder(); };
        timer.Tick += (_, _) => Tick();
        timer.Start();
    }

    private void Warn(string message) => tray.ShowBalloonTip(5000, "Peek", message, ToolTipIcon.Warning);

    private void Launch(string uri)
    {
        try { Process.Start(new ProcessStartInfo(uri) { UseShellExecute = true }); }
        catch (Exception) { Warn("Windows couldn’t open Peek. Check your default browser or File Explorer."); }
    }

    public void Open(bool memories = false)
    {
        HideReminder();
        Launch(site.LaunchUrl + (memories ? "&view=memories" : ""));
    }

    private void HideReminder()
    {
        reminder?.Close();
        reminder = null;
    }

    private void Tick()
    {
        if (!laptop.Unlocked || laptop.Open == false) site.Revoke();
        if (reopen.WaitOne(0) && laptop.Unlocked) Open();
        var now = DateTimeOffset.Now;
        var state = journal.State(now);
        if (paused || state.Saved || state.Ring != 0)
        {
            int remaining = DailyPrompt.Remaining(now.ToUnixTimeMilliseconds(), state.Ring);
            if (paused || state.Saved || remaining == 0 || !laptop.Awake || laptop.Open != true || !laptop.Unlocked)
                HideReminder();
            else reminder?.SetRemaining(remaining);
            return;
        }
        HideReminder();
        if (!DailyPrompt.Due(now, laptop.Open, laptop.Awake, laptop.Unlocked, LaptopState.Active)) return;
        try
        {
            if (!journal.TryRing(now)) return;
            var window = new Reminder(icon, () => Open());
            window.FormClosed += (_, _) => reminder = null;
            reminder = window;
            window.SetRemaining(120);
            window.Show();
        }
        catch (Exception e) when (e is IOException || e is UnauthorizedAccessException)
        {
            if (!reportedError) Warn("Couldn’t save your reminder. Check free space and file permissions.");
            reportedError = true;
        }
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            timer.Stop();
            timer.Dispose();
            HideReminder();
            laptop.Dispose();
            tray.Visible = false;
            tray.Dispose();
            menu.Dispose();
        }
        base.Dispose(disposing);
    }
}
