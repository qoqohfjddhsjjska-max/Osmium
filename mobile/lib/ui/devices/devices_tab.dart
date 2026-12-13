import 'dart:async';

import 'package:flutter/material.dart';

import 'package:osmium_mobile/core/theme/osmium_theme.dart';
import 'package:osmium_mobile/services/shop/shop_service.dart';
import 'package:osmium_mobile/ui/devices/rental_checkout_page.dart';
import 'package:osmium_mobile/ui/shared/home_widgets.dart';
import 'package:osmium_mobile/ui/shared/osmium_ui_kit.dart';
import 'package:osmium_mobile/ui/shared/session_launcher.dart';

class DevicesTab extends StatefulWidget {
  const DevicesTab({
    super.key,
    required this.onConnect,
    required this.onOpenConnect,
    required this.onRentalConfirmed,
    this.onOpenMe,
    this.messageEntry,
    required this.bottomInset,
  });

  final SessionLauncher onConnect;
  final VoidCallback onOpenConnect;
  final VoidCallback onRentalConfirmed;
  final VoidCallback? onOpenMe;
  final Widget? messageEntry;
  final double bottomInset;

  @override
  State<DevicesTab> createState() => _DevicesTabState();
}

class _DevicesTabState extends State<DevicesTab> with WidgetsBindingObserver {
  final _service = ShopService();
  late Future<List<ShopGame>> _shopFuture;
  Timer? _refreshTimer;
  bool _refreshInFlight = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _shopFuture = _service.fetchShop();
    _refreshTimer = Timer.periodic(const Duration(seconds: 15), (_) => _refresh(silent: true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh(silent: true);
  }

  Future<void> _refresh({bool silent = false}) async {
    if (!mounted || _refreshInFlight) return;
    _refreshInFlight = true;
    setState(() => _shopFuture = _service.fetchShop());
    try {
      await _shopFuture;
    } catch (_) {
      if (!silent && mounted) rethrow;
    } finally {
      _refreshInFlight = false;
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _chooseDevice(ShopGame game) async {
    final available = game.devices.where((device) => device.isAvailable).toList();
    if (game.id == 'gta6') {
      if (!mounted) return;
      if (available.isEmpty) {
        _showMessage('ยังไม่มีเครื่องในรายการ GTA6 ที่ว่างสำหรับเช่า');
      } else {
        await _openCheckout(game, available.first);
      }
      return;
    }
    final selected = await showModalBottomSheet<ShopDevice>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: OsmiumColors.cardBg(Theme.of(context).brightness == Brightness.dark),
      builder: (context) => SafeArea(
        child: FractionallySizedBox(
          heightFactor: 0.82,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('เลือกเครื่องสำหรับ ${game.title}', style: _titleStyle(context, 19)),
                const SizedBox(height: 5),
                Text('ตรวจสอบสเปค ราคา และสถานะจากร้านก่อนเช่า', style: _mutedStyle(context)),
                const SizedBox(height: 12),
                Expanded(
                  child: ListView.separated(
                    itemCount: game.devices.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final device = game.devices[index];
                      final color = device.isAvailable ? OsmiumColors.onlineDot : OsmiumColors.busyDot;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.computer_rounded, color: color),
                        title: Row(children: [
                          Expanded(child: Text(device.name, style: _titleStyle(context, 15))),
                          Text(device.statusLabel, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w700)),
                        ]),
                        subtitle: Padding(padding: const EdgeInsets.only(top: 4), child: Text('${device.spec}\n${device.priceLabel}', maxLines: 3, overflow: TextOverflow.ellipsis)),
                        enabled: device.isAvailable,
                        onTap: device.isAvailable ? () => Navigator.pop(context, device) : null,
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: OutlinedButton.icon(onPressed: available.isEmpty ? null : () => Navigator.pop(context, available.first), icon: const Icon(Icons.auto_awesome_rounded, size: 18), label: const Text('เลือกอัตโนมัติ'))),
                  const SizedBox(width: 10),
                  Expanded(child: FilledButton.icon(onPressed: available.isEmpty ? null : () => _showMessage('แตะเครื่องที่ต้องการจากรายการด้านบนเพื่อเลือกเอง'), icon: const Icon(Icons.touch_app_rounded, size: 18), label: const Text('เลือกด้วยตัวเอง'))),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted || selected == null) return;
    await _openCheckout(game, selected);
  }

  Future<void> _openCheckout(ShopGame game, ShopDevice device) async {
    final confirmed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => RentalCheckoutPage(game: game, device: device),
      ),
    );
    if (confirmed == true && mounted) widget.onRentalConfirmed();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  TextStyle _titleStyle(BuildContext context, double size) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return TextStyle(fontFamily: OsmiumTheme.fontFamily, fontSize: size, fontWeight: FontWeight.w700, color: OsmiumColors.textPrimary(dark));
  }

  TextStyle _mutedStyle(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return TextStyle(fontFamily: OsmiumTheme.fontFamily, fontSize: 13, color: OsmiumColors.textSecondary(dark));
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      color: OsmiumColors.pageBg(dark),
      child: MobilePullToRefresh(
        topInset: top,
        onRefresh: _refresh,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontal = responsiveHorizontalPadding(constraints.maxWidth);
            return ListView(
              physics: MobilePullToRefresh.physics,
              padding: EdgeInsets.fromLTRB(horizontal, top + 8, horizontal, widget.bottomInset + 24),
              children: [
                MobilePageHeader(
                  title: 'Shop',
                  padding: const EdgeInsets.fromLTRB(0, 10, 0, 6),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (widget.messageEntry != null) widget.messageEntry!,
                    IconButton(onPressed: _refresh, tooltip: 'รีเฟรช', icon: const Icon(Icons.refresh_rounded)),
                  ]),
                ),
                Text('เลือกเกมที่ต้องการเช่าเล่น หรือเช่าคอมอิสระ', style: _mutedStyle(context)),
                const SizedBox(height: 18),
                FutureBuilder<List<ShopGame>>(
                  future: _shopFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const _ShopLoading();
                    }
                    if (snapshot.hasError) {
                      return _ErrorCard(onRetry: _refresh);
                    }
                    final games = snapshot.data ?? const <ShopGame>[];
                    return Column(children: [for (final game in games) _GameCard(game: game, onChoose: _chooseDevice)]);
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({required this.game, required this.onChoose});

  final ShopGame game;
  final Future<void> Function(ShopGame) onChoose;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final available = game.devices.where((device) => device.isAvailable).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: MobileCard(
        padding: EdgeInsets.zero,
        radius: 18,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Column(
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(fit: StackFit.expand, children: [
                  game.imageUrl.startsWith('assets/')
                      ? Image.asset(game.imageUrl, fit: BoxFit.cover, errorBuilder: (_, _, _) => _ImageFallback(title: game.title))
                      : Image.network(game.imageUrl, fit: BoxFit.cover, errorBuilder: (_, _, _) => _ImageFallback(title: game.title)),
                  const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xD9000000)]))),
                  Positioned(left: 16, right: 16, bottom: 14, child: Text(game.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800))),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 13, 16, 15),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(width: 9, height: 9, decoration: BoxDecoration(color: available > 0 ? OsmiumColors.onlineDot : OsmiumColors.busyDot, shape: BoxShape.circle)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(game.id == 'gta6' ? (available > 0 ? 'มีเครื่อง GTA6 พร้อมให้เช่า $available เครื่อง' : 'ยังไม่มีเครื่อง GTA6 ในรายการที่ว่าง') : (available > 0 ? 'มีเครื่องพร้อมให้เช่า $available จาก ${game.devices.length} เครื่อง' : 'ยังไม่มีเครื่องว่างจากข้อมูลล่าสุด'), style: TextStyle(fontFamily: OsmiumTheme.fontFamily, fontWeight: FontWeight.w600, color: OsmiumColors.textPrimary(dark)))),
                  ]),
                  const SizedBox(height: 12),
                  SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: () => onChoose(game), icon: const Icon(Icons.play_circle_fill_rounded, size: 19), label: const Text('เช่าเล่นเลย'))),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ImageFallback extends StatelessWidget {
  const _ImageFallback({required this.title});
  final String title;
  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF172033), Color(0xFF3FDEB8)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
    alignment: Alignment.center,
    child: Text(title, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
  );
}

class _ShopLoading extends StatelessWidget {
  const _ShopLoading();
  @override
  Widget build(BuildContext context) => Column(children: [for (var i = 0; i < 3; i++) Padding(padding: const EdgeInsets.only(bottom: 16), child: MobileCard(padding: EdgeInsets.zero, child: AspectRatio(aspectRatio: 16 / 9, child: Container(color: OsmiumColors.inputFill(Theme.of(context).brightness == Brightness.dark)))))]);
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => MobileCard(child: Column(children: [const Icon(Icons.cloud_off_rounded, size: 38), const SizedBox(height: 8), const Text('โหลดข้อมูลร้านไม่สำเร็จ'), const SizedBox(height: 12), OutlinedButton(onPressed: onRetry, child: const Text('ลองอีกครั้ง'))]));
}
