using System.Net.Http.Json;
using System.Text.Json;
using Osmium.Client.Models;

namespace Osmium.Client.Services;

public sealed class ZoneXzApiClient(HttpClient? httpClient = null)
{
    public const string ProductionBaseUrl = "https://zonexzpay-rfksgqt2.manus.space";
    private readonly HttpClient _http = httpClient ?? new HttpClient();
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);

    public async Task<bool> CheckHealthAsync(CancellationToken cancellationToken = default)
    {
        using var response = await _http.GetAsync($"{ProductionBaseUrl}/api/health", cancellationToken);
        return response.IsSuccessStatusCode;
    }

    public async Task<ClientOrder> CreateOrderAsync(
        string gameId,
        string gameTitle,
        string deviceId,
        string deviceName,
        int hours,
        int hourlyRate,
        string paymentMethod,
        CancellationToken cancellationToken = default)
    {
        if (gameId == "gta6" && hours < 3)
            throw new ArgumentOutOfRangeException(nameof(hours), "GTA6 ต้องเช่าขั้นต่ำ 3 ชั่วโมง");

        var payload = new
        {
            gameId,
            gameTitle,
            deviceId,
            deviceName,
            hours,
            hourlyRate,
            paymentMethod,
        };
        using var response = await _http.PostAsJsonAsync(
            $"{ProductionBaseUrl}/api/orders", payload, JsonOptions, cancellationToken);
        response.EnsureSuccessStatusCode();
        using var stream = await response.Content.ReadAsStreamAsync(cancellationToken);
        using var document = await JsonDocument.ParseAsync(stream, cancellationToken: cancellationToken);
        var data = document.RootElement.GetProperty("data");
        return data.Deserialize<ClientOrder>(JsonOptions)
            ?? throw new InvalidOperationException("ZoneXz returned an empty order");
    }
}
