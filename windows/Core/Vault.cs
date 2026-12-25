using System.Security.AccessControl;
using System.Security.Cryptography;
using System.Security.Principal;
using System.Text;

namespace Peek;

// DPAPI wraps and authenticates each record with the current Windows profile.
// The extra entropy binds the bytes to their day and role in the archive.
internal static class Vault
{
    private static byte[] Purpose(string day, string name) =>
        Encoding.UTF8.GetBytes("Peek/v1/" + day + "/" + name);
    public static byte[] Protect(byte[] bytes, string day, string name) =>
        ProtectedData.Protect(bytes, Purpose(day, name), DataProtectionScope.CurrentUser);
    public static byte[] Open(byte[] bytes, string day, string name) =>
        ProtectedData.Unprotect(bytes, Purpose(day, name), DataProtectionScope.CurrentUser);

    public static void CreatePrivate(string path)
    {
        using var identity = WindowsIdentity.GetCurrent();
        var owner = identity.User ?? throw new UnauthorizedAccessException();
        var permissions = new DirectorySecurity();
        permissions.SetAccessRuleProtection(true, false);
        foreach (var sid in new[] {owner, new SecurityIdentifier(WellKnownSidType.LocalSystemSid, null)})
            permissions.AddAccessRule(new FileSystemAccessRule(sid, FileSystemRights.FullControl,
                InheritanceFlags.ContainerInherit | InheritanceFlags.ObjectInherit, PropagationFlags.None, AccessControlType.Allow));
        new DirectoryInfo(path).Create(permissions);
    }
}
