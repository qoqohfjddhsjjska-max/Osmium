using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Osmium.Client.Pages;

namespace Osmium.Client;

public sealed partial class MainWindow : Window
{
    public MainWindow()
    {
        InitializeComponent();
        Title = "Osmium Windows Client";
    }

    private void Shop_Click(object sender, RoutedEventArgs args)
    {
        ContentFrame.Navigate(typeof(ShopPage));
    }

    private void Run_Click(object sender, RoutedEventArgs args)
    {
        ContentFrame.Navigate(typeof(RunPage));
    }

    private void Connect_Click(object sender, RoutedEventArgs args)
    {
        ContentFrame.Navigate(typeof(ConnectPage));
    }
}
