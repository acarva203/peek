using System.Runtime.InteropServices;
using System.Text;

namespace Peek;

// Receive native power broadcasts without polling hardware or reading input contents.
internal sealed class LaptopState : NativeWindow, IDisposable
{
    private static readonly Guid Lid = new("BA3E0F4D-B817-4094-A2D1-D56379E6A0F3");
    private static readonly Guid Display = new("2B84C20E-AD23-4DDF-93DB-05FFBD7EFCA5");
    private const int PowerBroadcast = 0x0218, PowerSettingChange = 0x8013;
    private const int SessionChange = 0x02B1, SessionLock = 7, SessionUnlock = 8;
    private readonly nint lidSubscription, displaySubscription;
    private readonly bool sessions;
    private bool locked;
    internal bool? Open { get; private set; }
    internal bool Awake { get; private set; }
    public event Action? Unavailable;

    internal LaptopState()
    {
        CreateHandle(new CreateParams { Caption = "Peek power events" });
        lidSubscription = RegisterPowerSettingNotification(Handle, in Lid, 0);
        displaySubscription = RegisterPowerSettingNotification(Handle, in Display, 0);
        sessions = WTSRegisterSessionNotification(Handle, 0);
    }

    protected override void WndProc(ref Message message)
    {
        if (message.Msg == PowerBroadcast && message.WParam == PowerSettingChange && message.LParam != 0)
        {
            var setting = Marshal.PtrToStructure<Guid>(message.LParam);
            if (Marshal.ReadInt32(message.LParam, 16) == 4)
            {
                var value = Marshal.ReadInt32(message.LParam, 20);
                if (setting == Lid) Open = value == 1;
                if (setting == Display) Awake = value == 1;
            }
        }
        if (message.Msg == PowerBroadcast && message.WParam == 4) Awake = false; // suspend
        if (message.Msg == SessionChange)
        {
            if (message.WParam == SessionLock) locked = true;
            if (message.WParam == SessionUnlock) locked = false;
        }
        if ((message.Msg == PowerBroadcast || message.Msg == SessionChange) &&
            (locked || !Awake || Open != true)) Unavailable?.Invoke();
        base.WndProc(ref message);
    }

    // Check the input desktop too, in case Peek started while the session was locked.
    public bool Unlocked
    {
        get
        {
            if (locked || SystemInformation.TerminalServerSession) return false;
            nint desktop = OpenInputDesktop(0, false, 0x0001); // DESKTOP_READOBJECTS
            if (desktop == 0) return false;
            try
            {
                var name = new StringBuilder(128);
                return GetUserObjectInformation(desktop, 2, name, name.Capacity * 2, out _) &&
                    name.ToString().Equals("Default", StringComparison.OrdinalIgnoreCase);
            }
            finally { CloseDesktop(desktop); }
        }
    }

    public static bool Active
    {
        get
        {
            var info = new LastInput { Size = (uint)Marshal.SizeOf<LastInput>() };
            return GetLastInputInfo(ref info) && unchecked((uint)Environment.TickCount - info.Tick) < 75_000u;
        }
    }

    public void Dispose()
    {
        if (lidSubscription != 0) UnregisterPowerSettingNotification(lidSubscription);
        if (displaySubscription != 0) UnregisterPowerSettingNotification(displaySubscription);
        if (sessions) WTSUnRegisterSessionNotification(Handle);
        DestroyHandle();
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct LastInput { public uint Size, Tick; }

    [DllImport("user32.dll")] private static extern bool GetLastInputInfo(ref LastInput info);
    [DllImport("user32.dll")] private static extern nint RegisterPowerSettingNotification(nint handle, in Guid setting, uint flags);
    [DllImport("user32.dll")] private static extern bool UnregisterPowerSettingNotification(nint handle);
    [DllImport("user32.dll")] private static extern nint OpenInputDesktop(uint flags, bool inherit, uint access);
    [DllImport("user32.dll")] private static extern bool CloseDesktop(nint handle);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern bool GetUserObjectInformation(nint handle, int index, StringBuilder text, int length, out int needed);
    [DllImport("wtsapi32.dll")] private static extern bool WTSRegisterSessionNotification(nint handle, int flags);
    [DllImport("wtsapi32.dll")] private static extern bool WTSUnRegisterSessionNotification(nint handle);
}
