import 'dart:convert';

import 'package:dio/dio.dart';

const _publishedPaymentApi = 'https://zonexzpay-rfksgqt2.manus.space';

class RentalOrder {
  const RentalOrder({
    required this.id,
    required this.gameId,
    required this.gameTitle,
    required this.deviceId,
    required this.deviceName,
    required this.hours,
    required this.hourlyRate,
    required this.totalBaht,
    required this.paymentMethod,
    required this.status,
    this.promptPayPayload,
    this.message,
    this.customerToken = '',
  });

  final String id;
  final String gameId;
  final String gameTitle;
  final String deviceId;
  final String deviceName;
  final int hours;
  final int hourlyRate;
  final int totalBaht;
  final String paymentMethod;
  final String status;
  final String? promptPayPayload;
  final String? message;
  final String customerToken;

  factory RentalOrder.fromJson(Map<String, dynamic> json) => RentalOrder(
        id: '${json['id'] ?? ''}',
        gameId: '${json['gameId'] ?? ''}',
        gameTitle: '${json['gameTitle'] ?? ''}',
        deviceId: '${json['deviceId'] ?? ''}',
        deviceName: '${json['deviceName'] ?? ''}',
        hours: (json['hours'] as num?)?.toInt() ?? 0,
        hourlyRate: (json['hourlyRate'] as num?)?.toInt() ?? 0,
        totalBaht: (json['totalBaht'] as num?)?.toInt() ?? 0,
        paymentMethod: '${json['paymentMethod'] ?? ''}',
        status: '${json['status'] ?? 'pending'}',
        promptPayPayload: json['promptPayPayload'] as String?,
        message: json['message'] as String?,
        customerToken: '${json['customerToken'] ?? ''}',
      );
}

class PaymentService {
  PaymentService({Dio? dio, String? baseUrl})
      : _dio = dio ?? Dio(),
        _baseUrl = baseUrl ?? const String.fromEnvironment('OSMIUM_PAYMENT_API', defaultValue: _publishedPaymentApi);

  final Dio _dio;
  final String _baseUrl;

  bool get isConfigured => _baseUrl.trim().isNotEmpty;

  Uri _uri(String path) => Uri.parse('${_baseUrl.replaceFirst(RegExp(r'/$'), '')}$path');

  Future<RentalOrder> createOrder({
    required String gameId,
    required String gameTitle,
    required String deviceId,
    required String deviceName,
    required int hours,
    required int hourlyRate,
    required String paymentMethod,
  }) async {
    if (!isConfigured) throw const PaymentException('ยังไม่ได้ตั้งค่า backend สำหรับการชำระเงิน');
    final response = await _dio.postUri(
      _uri('/api/orders'),
      data: {
        'gameId': gameId,
        'gameTitle': gameTitle,
        'deviceId': deviceId,
        'deviceName': deviceName,
        'hours': hours,
        'hourlyRate': hourlyRate,
        'paymentMethod': paymentMethod,
      },
      options: Options(headers: {'Accept': 'application/json'}),
    );
    return RentalOrder.fromJson(_data(response));
  }

  Future<RentalOrder> uploadSlip(String orderId, String path) async {
    if (!isConfigured) throw const PaymentException('ยังไม่ได้ตั้งค่า backend สำหรับการชำระเงิน');
    final form = FormData.fromMap({'slip': await MultipartFile.fromFile(path)});
    final response = await _dio.postUri(_uri('/api/orders/$orderId/slip'), data: form);
    return RentalOrder.fromJson(_data(response));
  }

  Future<RentalOrder> confirmPromptPay(String orderId) async {
    if (!isConfigured) throw const PaymentException('ยังไม่ได้ตั้งค่า backend สำหรับการชำระเงิน');
    final response = await _dio.postUri(_uri('/api/orders/$orderId/confirm'));
    return RentalOrder.fromJson(_data(response));
  }

  Future<RentalOrder> redeemTrueMoney(String orderId, String voucherUrl) async {
    if (!isConfigured) throw const PaymentException('ยังไม่ได้ตั้งค่า backend สำหรับการชำระเงิน');
    final response = await _dio.postUri(
      _uri('/api/orders/$orderId/truemoney'),
      data: {'voucherUrl': voucherUrl.trim()},
    );
    return RentalOrder.fromJson(_data(response));
  }

  Future<void> requestConnection(String orderId, String customerToken) async {
    if (!isConfigured) {
      throw const PaymentException('ยังไม่ได้ตั้งค่า backend สำหรับการชำระเงิน');
    }
    final response = await _dio.postUri(
      _uri('/api/orders/$orderId/connection-request'),
      options: Options(headers: {'x-customer-token': customerToken}),
    );
    final raw = response.data;
    if (raw is Map && raw['ok'] == true) return;
    throw PaymentException(
      raw is Map && raw['error'] is String
          ? raw['error'] as String
          : 'ส่งคำขอข้อมูลเชื่อมต่อไม่สำเร็จ',
    );
  }

  Future<ConnectionInfo> getConnection(String orderId, String customerToken) async {
    if (!isConfigured) throw const PaymentException('ยังไม่ได้ตั้งค่า backend สำหรับการชำระเงิน');
    final response = await _dio.getUri(
      _uri('/api/orders/$orderId/connection'),
      options: Options(headers: {'x-customer-token': customerToken}),
    );
    final data = _data(response);
    return ConnectionInfo(
      status: '${data['status'] ?? 'none'}',
      deviceCode: '${data['deviceCode'] ?? ''}',
      accessCode: '${data['accessCode'] ?? ''}',
    );
  }

  Map<String, dynamic> _data(Response response) {
    final raw = response.data;
    if (raw is Map && raw['ok'] == true && raw['data'] is Map) {
      return Map<String, dynamic>.from(raw['data'] as Map);
    }
    if (raw is Map) return Map<String, dynamic>.from(raw);
    try {
      return Map<String, dynamic>.from(jsonDecode('$raw') as Map);
    } catch (_) {
      throw const PaymentException('รูปแบบข้อมูลจาก payment backend ไม่ถูกต้อง');
    }
  }
}

class ConnectionInfo {
  const ConnectionInfo({required this.status, this.deviceCode = '', this.accessCode = ''});
  final String status;
  final String deviceCode;
  final String accessCode;
  bool get ready => status == 'ready' && deviceCode.length == 9 && accessCode.isNotEmpty;
}

class PaymentException implements Exception {
  const PaymentException(this.message);
  final String message;
  @override
  String toString() => message;
}
