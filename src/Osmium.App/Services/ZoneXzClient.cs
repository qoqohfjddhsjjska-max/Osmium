using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;

namespace Osmium.App.Services;

public sealed record ZoneXzOrder(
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
    string CustomerToken,
    string? PromptPayPayload,
    string? Message,
    string ConnectionStatus);

public sealed record ZoneXzConnection(string Status, string DeviceCode = "", string AccessCode = "")
{
    public bool Ready => Status == "ready" && DeviceCode.Length == 9 && !string.IsNullOrWhiteSpace(AccessCode);
}

public sealed class ZoneXzException(string message) : Exception(message);

public sealed class ZoneXzClient
{
    public const string DefaultBaseUrl = "https://zonexzpay-rfksgqt2.manus.space";
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private readonly HttpClient _http;

    public ZoneXzClient(HttpClient? http = null)
    {
        _http = http ?? new HttpClient { Timeout = TimeSpan.FromSeconds(30) };
        _http.BaseAddress ??= new Uri(DefaultBaseUrl);
    }

    public async Task<ZoneXzOrder> CreateOrderAsync(string gameId, string gameTitle, string deviceId,
        string deviceName, int hours, int hourlyRate, string paymentMethod, CancellationToken ct = default)
    {
        using var response = await _http.PostAsync("/api/orders", Json(new
        {
            gameId, gameTitle, deviceId, deviceName, hours, hourlyRate, paymentMethod
        }), ct);
        return await ReadOrderAsync(response, ct);
    }

    public async Task<ZoneXzOrder> UploadSlipAsync(string orderId, StorageFileLike file, CancellationToken ct = default)
    {
        using var form = new MultipartFormDataContent();
        using var content = new ByteArrayContent(await file.ReadAllBytesAsync(ct));
        content.Headers.ContentType = new MediaTypeHeaderValue(file.ContentType);
        form.Add(content, "slip", file.Name);
        using var response = await _http.PostAsync($"/api/orders/{Uri.EscapeDataString(orderId)}/slip", form, ct);
        return await ReadOrderAsync(response, ct);
    }

    public async Task<ZoneXzOrder> ConfirmPromptPayAsync(string orderId, CancellationToken ct = default) =>
        await ReadOrderAsync(await _http.PostAsync($"/api/orders/{Uri.EscapeDataString(orderId)}/confirm", null, ct), ct);

    public async Task<ZoneXzOrder> RedeemTrueMoneyAsync(string orderId, string voucherUrl, CancellationToken ct = default)
    {
        using var response = await _http.PostAsync($"/api/orders/{Uri.EscapeDataString(orderId)}/truemoney", Json(new { voucherUrl }), ct);
        return await ReadOrderAsync(response, ct);
    }

    public async Task RequestConnectionAsync(string orderId, string customerToken, CancellationToken ct = default)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, $"/api/orders/{Uri.EscapeDataString(orderId)}/connection-request");
        request.Headers.Add("x-customer-token", customerToken);
        using var response = await _http.SendAsync(request, ct);
        await ReadDataAsync(response, ct);
    }

    public async Task<ZoneXzConnection> GetConnectionAsync(string orderId, string customerToken, CancellationToken ct = default)
    {
        using var request = new HttpRequestMessage(HttpMethod.Get, $"/api/orders/{Uri.EscapeDataString(orderId)}/connection");
        request.Headers.Add("x-customer-token", customerToken);
        using var response = await _http.SendAsync(request, ct);
        var data = await ReadDataAsync(response, ct);
        return new ZoneXzConnection(
            String(data, "status", "none"), String(data, "deviceCode"), String(data, "accessCode"));
    }

    private HttpContent Json(object value) => new StringContent(JsonSerializer.Serialize(value, JsonOptions), Encoding.UTF8, "application/json");

    private async Task<ZoneXzOrder> ReadOrderAsync(HttpResponseMessage response, CancellationToken ct)
    {
        var data = await ReadDataAsync(response, ct);
        return new ZoneXzOrder(
            String(data, "id"), String(data, "gameId"), String(data, "gameTitle"), String(data, "deviceId"),
            String(data, "deviceName"), Number(data, "hours"), Number(data, "hourlyRate"), Number(data, "totalBaht"),
            String(data, "paymentMethod"), String(data, "status", "pending"), String(data, "customerToken"),
            NullableString(data, "promptPayPayload"), NullableString(data, "message"), String(data, "connectionStatus", "none"));
    }

    private static async Task<JsonElement> ReadDataAsync(HttpResponseMessage response, CancellationToken ct)
    {
        var raw = await response.Content.ReadAsStringAsync(ct);
        using var doc = JsonDocument.Parse(raw);
        if (!response.IsSuccessStatusCode || doc.RootElement.TryGetProperty("ok", out var ok) && !ok.GetBoolean())
            throw new ZoneXzException(doc.RootElement.TryGetProperty("error", out var error) ? error.GetString() ?? "ZoneXz request failed" : $"ZoneXz HTTP {(int)response.StatusCode}");
        return doc.RootElement.TryGetProperty("data", out var data) ? data.Clone() : doc.RootElement.Clone();
    }

    private static string String(JsonElement e, string name, string fallback = "") => e.TryGetProperty(name, out var v) && v.ValueKind == JsonValueKind.String ? v.GetString() ?? fallback : fallback;
    private static string? NullableString(JsonElement e, string name) => e.TryGetProperty(name, out var v) && v.ValueKind == JsonValueKind.String ? v.GetString() : null;
    private static int Number(JsonElement e, string name) => e.TryGetProperty(name, out var v) && v.TryGetInt32(out var n) ? n : 0;
}

public sealed class StorageFileLike
{
    public required string Name { get; init; }
    public required string ContentType { get; init; }
    public required Func<CancellationToken, Task<byte[]>> ReadAllBytesAsync { get; init; }
}
