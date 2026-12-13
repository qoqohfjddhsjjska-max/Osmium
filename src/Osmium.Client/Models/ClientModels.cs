namespace Osmium.Client.Models;

public sealed record ClientDevice(
    string Id,
    string Name,
    string Spec,
    string Status,
    string Source,
    int HourlyRate)
{
    public bool IsAvailable => Status.Trim().ToLowerInvariant() switch
    {
        "available" or "ready" or "idle" => true,
        _ => Status.Contains("ว่าง", StringComparison.OrdinalIgnoreCase) ||
             Status.Contains("พร้อม", StringComparison.OrdinalIgnoreCase),
    };

    public string StatusLabel => IsAvailable ? "พร้อมให้เช่า" : "ไม่ว่าง";
}

public sealed record ClientGame(string Id, string Title, string ImageUrl, IReadOnlyList<ClientDevice> Devices)
{
    public bool HasAvailableDevice => Devices.Any(device => device.IsAvailable);
}

public sealed record ClientOrder(
    string Id,
    string GameId,
    string GameTitle,
    string DeviceId,
    string DeviceName,
    int Hours,
    int HourlyRate,
    int TotalBaht,
    string PaymentMethod,
    string Status,
    string? Message,
    string CustomerToken);
