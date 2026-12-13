// ignore_for_file: deprecated_member_use

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:osmium_mobile/core/theme/osmium_theme.dart';
import 'package:osmium_mobile/services/payment/payment_service.dart';
import 'package:osmium_mobile/services/rental/rental_history_service.dart';
import 'package:osmium_mobile/services/shop/shop_service.dart';
import 'package:osmium_mobile/ui/shared/osmium_ui_kit.dart';

class RentalCheckoutPage extends StatefulWidget {
  const RentalCheckoutPage({
    super.key,
    required this.game,
    required this.device,
  });

  final ShopGame game;
  final ShopDevice device;

  @override
  State<RentalCheckoutPage> createState() => _RentalCheckoutPageState();
}

class _RentalCheckoutPageState extends State<RentalCheckoutPage> {
  final _payment = PaymentService();
  final _rentalHistory = RentalHistoryService();
  final _voucher = TextEditingController();
  int _hours = 2;
  String _method = 'promptpay';
  RentalOrder? _order;
  String? _slipPath;
  bool _busy = false;
  String? _error;

  bool get _isGta6 => widget.game.id == 'gta6';

  @override
  void initState() {
    super.initState();
    if (_isGta6) _hours = 3;
  }

  int get _total => _hours * widget.device.hourlyPriceBaht;

  @override
  void dispose() {
    _voucher.dispose();
    super.dispose();
  }

  Future<void> _createOrder() async {
    if (_isGta6 && _hours < 3) {
      setState(() => _error = 'GTA6 ต้องเช่าขั้นต่ำ 3 ชั่วโมง เนื่องจากอาจใช้เวลาติดตั้งเกมถึง 2 ชั่วโมง');
      return;
    }
    if (!_payment.isConfigured) {
      setState(() => _error = 'ระบบชำระเงินยังไม่พร้อมใช้งาน กรุณาตั้งค่า payment backend ก่อน');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final order = await _payment.createOrder(
        gameId: widget.game.id,
        gameTitle: widget.game.title,
        deviceId: widget.device.id,
        deviceName: widget.game.id == 'gta6' ? 'PS5' : widget.device.name,
        hours: _hours,
        hourlyRate: widget.device.hourlyPriceBaht,
        paymentMethod: _method,
      );
      if (mounted) setState(() => _order = order);
    } on Object catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickSlip() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image, withData: false);
    final path = result?.files.single.path;
    if (path == null) return;
    setState(() => _slipPath = path);
  }

  Future<void> _submitSlip() async {
    final order = _order;
    final path = _slipPath;
    if (order == null || path == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _payment.uploadSlip(order.id, path);
      final confirmed = await _payment.confirmPromptPay(order.id);
      await _saveRentalAndReturn(confirmed);
    } on Object catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _redeemTrueMoney() async {
    final order = _order;
    if (order == null || _voucher.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final updated = await _payment.redeemTrueMoney(order.id, _voucher.text);
      if (updated.status == 'paid') {
        await _saveRentalAndReturn(updated);
      } else if (mounted) {
        setState(() => _order = updated);
      }
    } on Object catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveRentalAndReturn(RentalOrder order) async {
    await _rentalHistory.upsert(RentalRecord(
      orderId: order.id,
      gameId: order.gameId,
      gameTitle: order.gameTitle,
      deviceId: order.deviceId,
      deviceName: order.deviceName,
      hours: order.hours,
      totalBaht: order.totalBaht,
      paymentMethod: order.paymentMethod,
      startedAt: DateTime.now(),
      customerToken: order.customerToken.isNotEmpty ? order.customerToken : _order?.customerToken ?? '',
    ));
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final order = _order;
    return Scaffold(
      appBar: AppBar(title: const Text('ยืนยันการเช่า')),
      backgroundColor: OsmiumColors.pageBg(dark),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
        children: [
          MobileCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.game.title, style: _heading(context, 20)),
            const SizedBox(height: 6),
            Text(widget.game.id == 'gta6' ? 'PS5' : widget.device.name, style: _heading(context, 16)),
            const SizedBox(height: 4),
            Text('${widget.device.hourlyPriceBaht} บาท/ชั่วโมง · ${widget.device.statusLabel}', style: _muted(context)),
          ])),
          const SizedBox(height: 14),
          if (order == null) ...[
            Text('เลือกจำนวนชั่วโมง', style: _heading(context, 17)),
            if (_isGta6) ...[
              const SizedBox(height: 6),
              Text('GTA6 ต้องเช่าขั้นต่ำ 3 ชั่วโมง เพราะเครื่องอาจต้องใช้เวลาติดตั้งเกมประมาณ 2 ชั่วโมง', style: _muted(context)),
            ],
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (var hours = _isGta6 ? 3 : 2; hours <= 12; hours++)
                ChoiceChip(label: Text('$hours ชม.'), selected: _hours == hours, onSelected: (_) => setState(() => _hours = hours)),
            ]),
            const SizedBox(height: 18),
            Text('ช่องทางชำระเงิน', style: _heading(context, 17)),
            RadioListTile<String>(value: 'promptpay', groupValue: _method, onChanged: (value) => setState(() => _method = value!), title: const Text('PromptPay'), subtitle: const Text('สร้าง QR ตามยอดที่ต้องชำระ และอัปโหลดสลิป')),
            RadioListTile<String>(value: 'truemoney', groupValue: _method, onChanged: (value) => setState(() => _method = value!), title: const Text('TrueMoney Wallet'), subtitle: const Text('รับซองอั่งเปาและตรวจยอดกับคำสั่งซื้อ')),
            const SizedBox(height: 8),
            _totalBox(context, _total),
            const SizedBox(height: 14),
            if (_error != null) _errorBox(_error!),
            SizedBox(width: double.infinity, child: FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: Colors.orange.shade700), onPressed: _busy ? null : _createOrder, icon: const Icon(Icons.payment_rounded), label: Text(_busy ? 'กำลังสร้างคำสั่งซื้อ…' : 'ชำระเงิน'))),
          ] else ...[
            _statusBox(context, order),
            if (_method == 'promptpay') _promptPaySection(context, order),
            if (_method == 'truemoney') _trueMoneySection(context),
            if (_error != null) _errorBox(_error!),
          ],
        ],
      ),
    );
  }

  Widget _promptPaySection(BuildContext context, RentalOrder order) {
    final payload = order.promptPayPayload;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 14),
      Text('สแกน QR เพื่อชำระ ${order.totalBaht} บาท', style: _heading(context, 17)),
      const SizedBox(height: 10),
      if (payload == null || payload.isEmpty)
        _errorBox('backend ยังไม่ได้ส่ง PromptPay QR payload')
      else
        Center(child: QrImageView(data: payload, size: 240, backgroundColor: Colors.white)),
      const SizedBox(height: 12),
      OutlinedButton.icon(onPressed: _busy ? null : _pickSlip, icon: const Icon(Icons.upload_file_rounded), label: Text(_slipPath == null ? 'อัปโหลดสลิป' : 'เลือกสลิปแล้ว')),
      const SizedBox(height: 8),
      SizedBox(width: double.infinity, child: FilledButton(onPressed: _slipPath == null || _busy ? null : _submitSlip, child: Text(_busy ? 'กำลังส่งตรวจ…' : 'ยืนยันและส่งตรวจ'))),
      const SizedBox(height: 8),
      Text('หลังยืนยัน ระบบจะส่งคำสั่งซื้อและสลิปเข้า Osmium box admin เพื่อให้ตรวจสอบ', style: _muted(context)),
    ]);
  }

  Widget _trueMoneySection(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: 14),
        Text('รับซองอั่งเปา TrueMoney', style: _heading(context, 17)),
        const SizedBox(height: 6),
        Text('วางลิงก์ซองอั่งเปา ระบบจะตรวจยอดเงินจริง หากยอดน้อยกว่ายอดเช่า คำสั่งซื้อจะเป็นโมฆะทันที', style: _muted(context)),
        const SizedBox(height: 10),
        TextField(controller: _voucher, decoration: const InputDecoration(labelText: 'ลิงก์ซองอั่งเปา', border: OutlineInputBorder())),
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: _busy ? null : _redeemTrueMoney, child: Text(_busy ? 'กำลังตรวจยอด…' : 'รับซองและตรวจยอด'))),
      ]);

  Widget _statusBox(BuildContext context, RentalOrder order) => MobileCard(child: Row(children: [Icon(order.status == 'paid' ? Icons.check_circle : Icons.pending_rounded, color: order.status == 'paid' ? Colors.green : Colors.orange), const SizedBox(width: 10), Expanded(child: Text(order.message ?? 'คำสั่งซื้อ ${order.id} · ${order.status}'))]));

  Widget _totalBox(BuildContext context, int total) => Container(width: double.infinity, padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.orange.withValues(alpha: .12), borderRadius: BorderRadius.circular(14)), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('ยอดชำระทั้งหมด'), Text('$total บาท', style: _staticBold)]));

  Widget _errorBox(String message) => Container(width: double.infinity, padding: const EdgeInsets.all(12), margin: const EdgeInsets.only(bottom: 10), decoration: BoxDecoration(color: Colors.red.withValues(alpha: .1), borderRadius: BorderRadius.circular(12)), child: Text(message, style: const TextStyle(color: Colors.red)));

  TextStyle _heading(BuildContext context, double size) => TextStyle(fontFamily: OsmiumTheme.fontFamily, fontSize: size, fontWeight: FontWeight.w700);
  TextStyle _muted(BuildContext context) => TextStyle(fontFamily: OsmiumTheme.fontFamily, fontSize: 13, color: OsmiumColors.textSecondary(Theme.of(context).brightness == Brightness.dark));
  static const _staticBold = TextStyle(fontWeight: FontWeight.w800, fontSize: 18);
}
