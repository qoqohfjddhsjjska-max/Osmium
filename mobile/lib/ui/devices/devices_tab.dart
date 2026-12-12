import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import 'package:osmium_mobile/core/theme/osmium_theme.dart';
import 'package:osmium_mobile/services/shop/shop_service.dart';
import 'package:osmium_mobile/ui/shared/home_widgets.dart';
import 'package:osmium_mobile/ui/shared/osmium_ui_kit.dart';
import 'package:osmium_mobile/ui/shared/session_launcher.dart';

class DevicesTab extends StatefulWidget {
  const DevicesTab({
    super.key,
    required this.onConnect,
    required this.onOpenConnect,
    this.onOpenMe,
    this.messageEntry,
    required this.bottomInset,
  });

  final SessionLauncher onConnect;
  final VoidCallback onOpenConnect;
  final VoidCallback? onOpenMe;
  final Widget? messageEntry;
  final double bottomInset;

  @override
  State<DevicesTab> createState() => _DevicesTabState();
}

class _DevicesTabState extends State<DevicesTab> {
  final _service = ShopService();
  late Future<List<ShopGame>> _shopFuture;

  @override
  void initState() {
    super.initState();
    _shopFuture = _service.fetchShop();
  }

  Future<void> _refresh() async {
    setState(() => _shopFuture = _service.fetchShop());
    await _shopFuture;
  }

  Future<void> _chooseDevice(ShopGame game, bool automatic) async {
    final available = game.devices.where((device) => device.isAvailable).toList();
    if (available.isEmpty) {
      if (mounted) _showMessage('ขณะนี้ยังไม่มีเครื่องว่างสำหรับ ${game.title}');
      return;
    }

    ShopDevice? selected;
    if (automatic) {
      selected = available.first;
    } else {
      selected = await showModalBottomSheet<ShopDevice>(
        context: context,
        showDragHandle: true,
        backgroundColor: OsmiumColors.cardBg(Theme.of(context).brightness == Brightness.dark),
        builder: (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('เลือกเครื่องสำหรับ ${game.title}', style: _titleStyle(context, 19)),
                const SizedBox(height: 6),
                Text('แสดงเฉพาะเครื่องที่พร้อมให้เล่น', style: _mutedStyle(context)),
                const SizedBox(height: 12),
                for (final device in available)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.computer_rounded),
                    title: Text(device.name, style: _titleStyle(context, 15)),
                    subtitle: Text(device.spec, maxLines: 2, overflow: TextOverflow.ellipsis),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.pop(context, device),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    if (!mounted || selected == null) return;
    _showMessage('${automatic ? 'เลือกเครื่องอัตโนมัติ' : 'เลือกเครื่องแล้ว'}: ${selected.name}');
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
  final Future<void> Function(ShopGame, bool) onChoose;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final available = game.devices.where((device) => device.isAvailable).length;
    final hasAvailable = available > 0;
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
                  Image.network(game.imageUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _ImageFallback(title: game.title)),
                  const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xD9000000)]))),
                  Positioned(left: 16, right: 16, bottom: 14, child: Text(game.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800))),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 13, 16, 15),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(width: 9, height: 9, decoration: BoxDecoration(color: hasAvailable ? OsmiumColors.onlineDot : OsmiumColors.busyDot, shape: BoxShape.circle)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(hasAvailable ? 'มีเครื่องพร้อมให้เล่น $available เครื่อง' : 'ยังไม่มีเครื่องว่าง', style: TextStyle(fontFamily: OsmiumTheme.fontFamily, fontWeight: FontWeight.w600, color: OsmiumColors.textPrimary(dark)))),
                  ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: FilledButton.icon(onPressed: hasAvailable ? () => onChoose(game, false) : null, icon: const Icon(Icons.list_alt_rounded, size: 18), label: const Text('เลือกเครื่องเอง'))),
                    const SizedBox(width: 9),
                    Expanded(child: OutlinedButton.icon(onPressed: hasAvailable ? () => onChoose(game, true) : null, icon: const Icon(Icons.auto_awesome_rounded, size: 18), label: const Text('อัตโนมัติ'))),
                  ]),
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
