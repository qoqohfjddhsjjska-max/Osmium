using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media.Imaging;
using Windows.Storage;
using Windows.Storage.Pickers;
using Windows.Storage.Streams;
using Osmium.App.Services;

namespace Osmium.App.Views;

public sealed partial class CustomerCheckoutPage : Page
{
    public sealed record ProductSelection(string Id, string Title, string DeviceId = "auto", string DeviceName = "PS5");
    private readonly ZoneXzClient _client = new();
    private ProductSelection _product = new("gta6", "GTA6");
    private ZoneXzOrder? _order;
    private StorageFile? _slip;

    public CustomerCheckoutPage()
    {
        InitializeComponent();
        HoursBox.ItemsSource = Enumerable.Range(2, 23).Select(h => $"{h} ชั่วโมง").ToArray();
    }

    protected override void OnNavigatedTo(Microsoft.UI.Xaml.Navigation.NavigationEventArgs e)
    {
        base.OnNavigatedTo(e);
        if (e.Parameter is ProductSelection selection) _product = selection;
        TitleText.Text = $"เช่าเล่น {_product.Title}";
        DeviceText.Text = _product.Id == "gta6" ? "ระบบจะเลือกเครื่อง PS5 ที่ตรงตามเงื่อนไขให้อัตโนมัติ" : "เลือกเครื่องอัตโนมัติในขั้นตอนตรวจสถานะเครื่อง";
    }

    private int HourlyRate
    {
        get
        {
            var h = 7 + HoursBox.SelectedIndex;
            var hour = DateTime.Now.Hour;
            return h switch
            {
                _ when _product.Id == "gta6" => hour >= 16 ? 35 : 25,
                _ when hour >= 16 => 25,
                _ => 17,
            };
        }
    }

    private async void PayButton_Click(object sender, RoutedEventArgs e)
    {
        try
        {
            PayButton.IsEnabled = false;
            var hours = 2 + Math.Max(0, HoursBox.SelectedIndex);
            var method = PaymentBox.SelectedIndex == 1 ? "truemoney" : "promptpay";
            _order = await _client.CreateOrderAsync(_product.Id, _product.Title, _product.DeviceId, _product.DeviceName, hours, HourlyRate, method);
            CustomerRentalStore.LastOrder = _order;
            PaymentPanel.Visibility = Visibility.Visible;
            AmountText.Text = $"ยอดชำระ {_order.TotalBaht:N0} บาท ({_order.Hours} ชั่วโมง × {_order.HourlyRate} บาท)";
            if (method == "promptpay")
            {
                PayloadText.Text = _order.PromptPayPayload ?? "ระบบยังไม่ได้ตั้งค่า PromptPay";
                PayloadText.Visibility = Visibility.Visible;
                if (!string.IsNullOrWhiteSpace(_order.PromptPayPayload))
                {
                    QrImage.Source = new BitmapImage(new Uri($"https://quickchart.io/qr?size=260&text={Uri.EscapeDataString(_order.PromptPayPayload)}"));
                    QrImage.Visibility = Visibility.Visible;
                }
                UploadButton.Visibility = Visibility.Visible;
                ConfirmButton.Content = "ยืนยันหลังอัปโหลดสลิป";
            }
            else
            {
                VoucherBox.Visibility = Visibility.Visible;
                ConfirmButton.Content = "รับซองและตรวจยอด";
            }
        }
        catch (Exception ex) { MessageText.Text = ex.Message; }
        finally { PayButton.IsEnabled = true; }
    }

    private async void UploadButton_Click(object sender, RoutedEventArgs e)
    {
        var picker = new FileOpenPicker();
        picker.FileTypeFilter.Add(".png"); picker.FileTypeFilter.Add(".jpg"); picker.FileTypeFilter.Add(".jpeg");
        WinRT.Interop.InitializeWithWindow.Initialize(picker, WindowNative.GetWindowHandle(App.MainWindowInstance));
        _slip = await picker.PickSingleFileAsync();
        MessageText.Text = _slip == null ? "ยังไม่ได้เลือกสลิป" : $"เลือกไฟล์ {_slip.Name} แล้ว กดปุ่มยืนยันได้เลย";
    }

    private async void ConfirmButton_Click(object sender, RoutedEventArgs e)
    {
        if (_order == null) return;
        try
        {
            ConfirmButton.IsEnabled = false;
            if (_order.PaymentMethod == "promptpay")
            {
                if (_slip == null) { MessageText.Text = "กรุณาอัปโหลดสลิปก่อนยืนยัน"; return; }
                _order = await _client.UploadSlipAsync(_order.Id, new StorageFileLike
                {
                    Name = _slip.Name,
                    ContentType = _slip.ContentType ?? "image/jpeg",
                    ReadAllBytesAsync = ct => ReadBytesAsync(_slip, ct)
                });
                _order = await _client.ConfirmPromptPayAsync(_order.Id);
            }
            else
            {
                if (string.IsNullOrWhiteSpace(VoucherBox.Text)) { MessageText.Text = "กรุณาใส่ลิงก์ซอง TrueMoney"; return; }
                _order = await _client.RedeemTrueMoneyAsync(_order.Id, VoucherBox.Text.Trim());
            }
            CustomerRentalStore.LastOrder = _order;
            MessageText.Text = _order.Status == "invalid" ? (_order.Message ?? "คำสั่งซื้อเป็นโมฆะ") : (_order.Message ?? "ส่งคำสั่งซื้อแล้ว");
        }
        catch (Exception ex) { MessageText.Text = ex.Message; }
        finally { ConfirmButton.IsEnabled = true; }
    }

    private static class WindowNative
    {
        public static nint GetWindowHandle(Window? window) => window is null ? 0 : WinRT.Interop.WindowNative.GetWindowHandle(window);
    }

    private static async Task<byte[]> ReadBytesAsync(StorageFile file, CancellationToken ct)
    {
        var buffer = await FileIO.ReadBufferAsync(file).AsTask(ct);
        var bytes = new byte[checked((int)buffer.Length)];
        using var reader = DataReader.FromBuffer(buffer);
        reader.ReadBytes(bytes);
        return bytes;
    }
}
