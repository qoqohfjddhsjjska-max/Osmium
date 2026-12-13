using Microsoft.UI.Dispatching;
using Microsoft.UI.Xaml;
using System.Runtime.InteropServices;

namespace Osmium.Client;

public static class Program
{
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern int MessageBoxW(IntPtr hWnd, string text, string caption, uint type);

    internal static void ReportStartupError(Exception error)
    {
        var logPath = Path.Combine(Path.GetTempPath(), "Osmium.Client-startup.log");
        var message = $"Osmium Windows Client เปิดไม่สำเร็จ\n\n{error.GetType().Name}: {error.Message}\n\nLog: {logPath}";
        try
        {
            File.AppendAllText(logPath, $"[{DateTimeOffset.Now:O}]\n{error}\n\n");
        }
        catch
        {
        }

        try
        {
            MessageBoxW(IntPtr.Zero, message, "Osmium Windows Client", 0x10);
        }
        catch
        {
        }
    }

    [STAThread]
    public static void Main(string[] args)
    {
        try
        {
            WinRT.ComWrappersSupport.InitializeComWrappers();
            Application.Start(_ =>
            {
                var context = new DispatcherQueueSynchronizationContext(
                    DispatcherQueue.GetForCurrentThread());
                SynchronizationContext.SetSynchronizationContext(context);
                new App();
            });
        }
        catch (Exception error)
        {
            ReportStartupError(error);
        }
    }
}
