import 'dart:async';

import 'package:flutter/material.dart';

import 'package:osmium_mobile/core/theme/osmium_theme.dart';
import 'package:osmium_mobile/services/payment/payment_service.dart';
import 'package:osmium_mobile/services/rental/rental_history_service.dart';
import 'package:osmium_mobile/ui/shared/osmium_ui_kit.dart';

class RentalRunTab extends StatefulWidget {
  const RentalRunTab({super.key, required this.onOpenConnect, required this.bottomInset});

  final void Function(String deviceCode, String accessCode) onOpenConnect;
  final double bottomInset;

  @override
  State<RentalRunTab> createState() => _RentalRunTabState();
}

class _RentalRunTabState extends State<RentalRunTab> {
  final _history = RentalHistoryService();
  final _payment = PaymentService();
  List<RentalRecord> _records = const [];
  Timer? _ticker;
  String? _requesting;

  @override
  void initState() {
    super.initState();
    _load();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final records = await _history.load();
    if (mounted) setState(() => _records = records);
  }

  Future<void> _requestConnection(RentalRecord record) async {
    setState(() => _requesting = record.orderId);
    try {
      if (record.customerToken.isEmpty) {
        widget.onOpenConnect('', '');
        return;
      }
      await _payment.requestConnection(record.orderId, record.customerToken);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ส่งคำขอไป Telegram แล้ว กรุณารอข้อมูลจากแอดมิน แล้วกรอกในเมนู Connect')));
      widget.onOpenConnect('', '');
      for (var attempt = 0; attempt < 120 && mounted; attempt++) {
        await Future<void>.delayed(const Duration(seconds: 5));
        if (!mounted) return;
        try {
          final info = await _payment.getConnection(record.orderId, record.customerToken);
          if (!mounted) return;
          if (info.ready) {
            widget.onOpenConnect(info.deviceCode, info.accessCode);
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ได้รับข้อมูลจากแอดมินแล้ว กำลังเชื่อมเครื่องอัตโนมัติ')));
            return;
          }
        } catch (_) {
          // The customer can continue using Connect manually while polling retries.
        }
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
    } finally {
      if (mounted) setState(() => _requesting = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      color: OsmiumColors.pageBg(dark),
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.fromLTRB(18, MediaQuery.paddingOf(context).top + 18, 18, widget.bottomInset + 24),
          children: [
            Text('Run', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('ประวัติการเช่าและเครื่องที่กำลังใช้งาน', style: TextStyle(color: OsmiumColors.textSecondary(dark))),
            const SizedBox(height: 18),
            if (_records.isEmpty)
              MobileCard(child: Column(children: [const Icon(Icons.history_rounded, size: 44), const SizedBox(height: 10), const Text('ยังไม่มีประวัติการเช่า'), const SizedBox(height: 4), Text('เมื่อยืนยันการชำระเงินแล้ว รายการจะปรากฏที่นี่', style: TextStyle(color: OsmiumColors.textSecondary(dark)), textAlign: TextAlign.center)]))
            else
              for (final record in _records) _RentalCard(record: record, requesting: _requesting == record.orderId, onConnect: () => _requestConnection(record)),
          ],
        ),
      ),
    );
  }
}

class _RentalCard extends StatelessWidget {
  const _RentalCard({required this.record, required this.requesting, required this.onConnect});
  final RentalRecord record;
  final bool requesting;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final wait = record.connectAvailableAt.difference(now);
    final expired = now.isAfter(record.startedAt.add(Duration(hours: record.hours)));
    final ready = wait <= Duration.zero && !expired;
    final minutes = wait.inMinutes;
    final seconds = wait.inSeconds.remainder(60).toString().padLeft(2, '0');
    final status = expired ? 'หมดเวลาการเช่า' : ready ? 'พร้อมเชื่อมเครื่อง' : 'กำลังเตรียมเครื่อง';
    final color = expired ? Colors.grey : ready ? Colors.green : Colors.orange;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: MobileCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Icon(Icons.sports_esports_rounded, color: color), const SizedBox(width: 9), Expanded(child: Text(record.gameTitle, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))), Text(status, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700))]),
        const SizedBox(height: 12),
        Text('เครื่อง: ${record.deviceName}', style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text('เช่า ${record.hours} ชั่วโมง · ${record.totalBaht} บาท · ${record.paymentMethod == 'truemoney' ? 'TrueMoney' : 'PromptPay'}'),
        const SizedBox(height: 14),
        if (!ready && !expired) ...[
          LinearProgressIndicator(value: 1 - (wait.inSeconds / const Duration(minutes: 5).inSeconds).clamp(0.0, 1.0).toDouble(), color: Colors.orange),
          const SizedBox(height: 8),
          Text('ปุ่มเชื่อมเครื่องจะเปิดใน $minutes:$seconds นาที', style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.w600)),
        ],
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: ready && !requesting ? onConnect : null, icon: requesting ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.link_rounded), label: Text(requesting ? 'กำลังส่งคำขอ…' : ready ? 'เชื่อมเครื่อง' : expired ? 'หมดเวลาการเช่า' : 'รอให้ครบ 5 นาที'))),
      ])),
    );
  }
}
