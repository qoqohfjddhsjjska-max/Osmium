using System.Diagnostics;

namespace Osmium.App;

internal static class CustomerMode
{
    public static bool IsEnabled { get; } =
        Environment.GetCommandLineArgs().Any(a => string.Equals(a, "--customer", StringComparison.OrdinalIgnoreCase)) ||
        string.Equals(Environment.GetEnvironmentVariable("OSMIUM_MODE"), "customer", StringComparison.OrdinalIgnoreCase) ||
        string.Equals(Path.GetFileNameWithoutExtension(Environment.ProcessPath), "Osmium.Windows.Client", StringComparison.OrdinalIgnoreCase);
}
