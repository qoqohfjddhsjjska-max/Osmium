using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;

namespace Osmium.App.Views;

public sealed partial class CustomerShopPage : Page
{
    private sealed record Product(string Id, string Title, string Subtitle, string Availability);
    private readonly Product[] _products =
    [
        new("gta6", "GTA6", "PS5 · เลือกเครื่องอัตโนมัติ · ขั้นต่ำ 3 ชั่วโมง", "กำลังโหลดสถานะเครื่อง…"),
        new("gtav", "GTAV", "เลือกสเปคเครื่องและจำนวนชั่วโมง", "กำลังโหลดสถานะเครื่อง…"),
        new("rdr2", "Red Dead Redemption 2", "เลือกสเปคเครื่องและจำนวนชั่วโมง", "กำลังโหลดสถานะเครื่อง…"),
        new("cyberpunk2077", "Cyberpunk 2077", "เลือกสเปคเครื่องและจำนวนชั่วโมง", "กำลังโหลดสถานะเครื่อง…"),
        new("cloud-pc", "เช่าคอมอิสระ", "เลือกเครื่องตามสเปคที่ต้องการ", "กำลังโหลดสถานะเครื่อง…")
    ];

    public CustomerShopPage()
    {
        InitializeComponent();
        BuildCards();
    }

    private void BuildCards()
    {
        ProductList.Children.Clear();
        foreach (var product in _products)
        {
            var card = new Border
            {
                Width = 360,
                MinHeight = 190,
                Margin = new Thickness(0, 0, 14, 14),
                Padding = new Thickness(18),
                Style = (Style)Application.Current.Resources["OsmiumCardContainerStyle"]
            };
            var content = new StackPanel { Spacing = 10 };
            content.Children.Add(new TextBlock { Text = product.Title, FontSize = 21, FontWeight = Microsoft.UI.Text.FontWeights.SemiBold });
            content.Children.Add(new TextBlock { Text = product.Subtitle, TextWrapping = TextWrapping.Wrap, Foreground = (Brush)Application.Current.Resources["TextFillColorSecondaryBrush"] });
            content.Children.Add(new TextBlock { Text = product.Availability, Foreground = (Brush)Application.Current.Resources["OsmiumBadgeNeutralFg"] });
            var rent = new Button { Content = "เช่าเล่นเลย", HorizontalAlignment = HorizontalAlignment.Left, Padding = new Thickness(18, 8, 18, 8), Tag = product };
            rent.Click += Rent_Click;
            content.Children.Add(rent);
            card.Child = content;
            ProductList.Children.Add(card);
        }
    }

    private async void Rent_Click(object sender, RoutedEventArgs e)
    {
        if (sender is not Button { Tag: Product product }) return;
        StatusText.Text = $"เลือก {product.Title} แล้ว — ขั้นตอนเลือกเครื่องและชำระเงินจะเชื่อมกับ ZoneXz ในชุดถัดไป";
        StatusPanel.Visibility = Visibility.Visible;
        await Task.CompletedTask;
    }
}
