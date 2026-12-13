import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class RentalRecord {
  const RentalRecord({
    required this.orderId,
    required this.gameId,
    required this.gameTitle,
    required this.deviceId,
    required this.deviceName,
    required this.hours,
    required this.totalBaht,
    required this.paymentMethod,
    required this.startedAt,
    this.customerToken = '',
  });

  final String orderId;
  final String gameId;
  final String gameTitle;
  final String deviceId;
  final String deviceName;
  final int hours;
  final int totalBaht;
  final String paymentMethod;
  final DateTime startedAt;
  final String customerToken;

  DateTime get connectAvailableAt => startedAt.add(const Duration(minutes: 5));

  Map<String, dynamic> toJson() => {
        'orderId': orderId,
        'gameId': gameId,
        'gameTitle': gameTitle,
        'deviceId': deviceId,
        'deviceName': deviceName,
        'hours': hours,
        'totalBaht': totalBaht,
        'paymentMethod': paymentMethod,
        'startedAt': startedAt.toIso8601String(),
        'customerToken': customerToken,
      };

  factory RentalRecord.fromJson(Map<String, dynamic> json) => RentalRecord(
        orderId: '${json['orderId'] ?? ''}',
        gameId: '${json['gameId'] ?? ''}',
        gameTitle: '${json['gameTitle'] ?? ''}',
        deviceId: '${json['deviceId'] ?? ''}',
        deviceName: '${json['deviceName'] ?? ''}',
        hours: (json['hours'] as num?)?.toInt() ?? 0,
        totalBaht: (json['totalBaht'] as num?)?.toInt() ?? 0,
        paymentMethod: '${json['paymentMethod'] ?? ''}',
        startedAt: DateTime.tryParse('${json['startedAt'] ?? ''}') ?? DateTime.now(),
        customerToken: '${json['customerToken'] ?? ''}',
      );
}

class RentalHistoryService {
  static const _key = 'osmium_rental_history_v1';
  SharedPreferences? _prefs;

  Future<SharedPreferences> _ensurePrefs() async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<List<RentalRecord>> load() async {
    final raw = (await _ensurePrefs()).getString(_key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(RentalRecord.fromJson)
          .where((item) => item.orderId.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> upsert(RentalRecord record) async {
    final records = List<RentalRecord>.from(await load())
      ..removeWhere((item) => item.orderId == record.orderId)
      ..insert(0, record);
    if (records.length > 50) records.removeRange(50, records.length);
    await (await _ensurePrefs()).setString(
      _key,
      jsonEncode(records.map((item) => item.toJson()).toList()),
    );
  }
}
