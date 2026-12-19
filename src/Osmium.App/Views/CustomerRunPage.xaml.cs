using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Osmium.App.Services;

namespace Osmium.App.Views;

public sealed partial class CustomerRunPage : Page
{
    private readonly ZoneXzClient _client = new();
    private CancellationTokenSource? _connectCts;

    public CustomerRunPage()
    {
        InitializeComponent();
        Loaded += (_, _) => RefreshOrder();
        Unloaded += (_, _) => _connectCts?.Cancel();
    }

    private void RefreshOrder()
    {
        var order = CustomerRentalStore.LastOrder;
        if (order == null) return;
        RentalTitle.Text = $"{order.GameTitle} · {order.Hours} ชั่วโมง · {order.TotalBaht:N0} บาท";
        RentalStatus.Text = $"สถานะคำสั่งซื้อ: {order.Status} — {order.Message ?? "รอข้อมูลเชื่อมต่อจากผู้ดูแล"}";
        ConnectButton.Visibility = order.Status is "paid" or "awaiting_review" ? Visibility.Visible : Visibility.Collapsed;
    }

    private async void ConnectButton_Click(object sender, RoutedEventArgs e)
    {
        var order = CustomerRentalStore.LastOrder;
        if (order == null) return;
        if (!App.Engine.AccountService.IsLoggedIn)
        {
            App.MainWindowInstance?.NavigateToAccount();
            return;
        }

        _connectCts?.Cancel();
        _connectCts = new CancellationTokenSource(TimeSpan.FromMinutes(5));
        var ct = _connectCts.Token;
        ConnectButton.IsEnabled = false;
        try
        {
            RentalStatus.Text = "กำลังส่งคำขอข้อมูลเชื่อมต่อไปยังผู้ดูแล…";
            await _client.RequestConnectionAsync(order.Id, order.CustomerToken, ct);
            RentalStatus.Text = "ส่งคำขอแล้ว กำลังรอ 9-digit device code และ Access password…";
            while (!ct.IsCancellationRequested)
            {
                var info = await _client.GetConnectionAsync(order.Id, order.CustomerToken, ct);
                if (info.Ready)
                {
                    RentalStatus.Text = "ได้รับข้อมูลแล้ว กำลังเชื่อมต่อเครื่อง…";
                    var result = await App.Engine.Coordinator.ConnectToRemoteAsync(info.DeviceCode, info.AccessCode, ct);
                    RentalStatus.Text = result.success ? "เชื่อมต่อสำเร็จ" : $"เชื่อมต่อไม่สำเร็จ: {result.message}";
                    return;
                }
                await Task.Delay(TimeSpan.FromSeconds(5), ct);
            }
        }
        catch (OperationCanceledException)
        {
            RentalStatus.Text = "หมดเวลารอข้อมูลเชื่อมต่อ กรุณากดใหม่อีกครั้ง";
        }
        catch (Exception ex)
        {
            RentalStatus.Text = ex.Message;
        }
        finally
        {
            ConnectButton.IsEnabled = true;
        }
    }
}
