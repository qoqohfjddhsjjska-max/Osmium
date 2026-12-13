using System.Collections.ObjectModel;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Osmium.Client.Models;
using Osmium.Client.Services;

namespace Osmium.Client.Pages;

public sealed partial class ShopPage : Page
{
    private readonly ZoneXzApiClient _api = new();
    public ObservableCollection<ShopCard> Games { get; } = new();

    public ShopPage()
    {
        InitializeComponent();
        GamesRepeater.ItemsSource = Games;
        _ = LoadAsync();
    }

    private async Task LoadAsync()
    {
        try
        {
            var healthy = await _api.CheckHealthAsync();
            HealthBar.Severity = healthy ? InfoBarSeverity.Success : InfoBarSeverity.Warning;
            HealthBar.Message = healthy ? "ZoneXz พร้อมใช้งาน" : "ZoneXz ยังไม่ตอบสนอง";
        }
        catch (Exception error)
        {
            HealthBar.Severity = InfoBarSeverity.Warning;
            HealthBar.Message = $"เชื่อมต่อ ZoneXz ไม่สำเร็จ: {error.Message}";
        }

        Games.Clear();
        Games.Add(new ShopCard("GTA6", "GTA6", "ต้องใช้เครื่องในรายชื่อที่กำหนด และเช่าขั้นต่ำ 3 ชั่วโมง"));
        Games.Add(new ShopCard("GTAV", "GTAV", "ตรวจสอบสถานะเครื่องล่าสุดก่อนเช่า"));
        Games.Add(new ShopCard("rdr2", "Red Dead Redemption 2", "ตรวจสอบสถานะเครื่องล่าสุดก่อนเช่า"));
        Games.Add(new ShopCard("cyberpunk2077", "Cyberpunk 2077", "ตรวจสอบสถานะเครื่องล่าสุดก่อนเช่า"));
        Games.Add(new ShopCard("free-pc", "เช่าคอมอิสระ", "เลือกเครื่องตามสเปกและราคา"));
    }

    private async void RentButton_Click(object sender, RoutedEventArgs e)
    {
        if (sender is not Button { DataContext: ShopCard card }) return;
        var dialog = new ContentDialog
        {
            Title = $"{card.Title} พร้อมสำหรับเฟสถัดไป",
            Content = card.Description,
            CloseButtonText = "ปิด",
            XamlRoot = XamlRoot,
        };
        await dialog.ShowAsync();
    }

    public sealed class ShopCard
    {
        public ShopCard(string id, string title, string description)
        {
            Id = id;
            Title = title;
            Description = description;
        }

        public string Id { get; set; }
        public string Title { get; set; }
        public string Description { get; set; }
        public string AvailableText => Description;
    }
}
