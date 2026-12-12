import 'dart:convert';
import 'package:dio/dio.dart';

class ShopDevice {
  const ShopDevice({
    required this.id,
    required this.name,
    required this.spec,
    required this.status,
    required this.source,
    required this.prices,
  });

  final String id;
  final String name;
  final String spec;
  final String status;
  final String source;
  final List<String> prices;

  bool get isAvailable {
    final value = status.trim().toLowerCase();
    return value == 'available' ||
        value == 'ready' ||
        value == 'idle' ||
        value.contains('ว่าง') ||
        value.contains('พร้อม');
  }

  String get statusLabel {
    final value = status.trim().toLowerCase();
    if (isAvailable) return 'พร้อมให้เช่า';
    if (value.contains('rent') || value.contains('busy') || value.contains('ใช้งาน')) {
      return 'กำลังถูกเช่า';
    }
    if (value.contains('offline') || value.contains('ปิด')) return 'ออฟไลน์';
    if (status.trim().isEmpty) return 'ไม่ทราบสถานะ';
    return status;
  }

  int get hourlyPriceBaht {
    final value = spec.toLowerCase().replaceAll(' ', '');
    final evening = DateTime.now().hour >= 16 || DateTime.now().hour < 7;
    if (value.contains('ryzen79850x3d')) return evening ? 45 : 40;
    if (value.contains('ryzen79800x3d')) return evening ? 35 : 25;
    if (value.contains('ryzen77800x3d')) return evening ? 30 : 23;
    if (value.contains('ryzen55500x3d')) return evening ? 27 : 19;
    return evening ? 25 : 17;
  }

  String get priceLabel => '${hourlyPriceBaht}฿/ชม.';

  bool get supportsGta6 {
    final value = spec.toLowerCase().replaceAll(' ', '');
    final cpu = value.contains('ryzen79800x3d');
    final gpu = value.contains('rtx5070') || value.contains('rx9060xt');
    final ssd = value.contains('ssd') && (value.contains('1tb') || value.contains('1000gb'));
    return cpu && gpu && ssd;
  }

  factory ShopDevice.fromJson(Map<String, dynamic> json, String source) {
    String read(List<String> keys, [String fallback = '']) {
      for (final key in keys) {
        final value = json[key];
        if (value != null && value.toString().trim().isNotEmpty) {
          return value.toString().trim();
        }
      }
      return fallback;
    }

    final rawPrices = json['prices'];
    final prices = rawPrices is List
        ? rawPrices.map((value) => value.toString()).toList()
        : <String>[];
    return ShopDevice(
      id: read(['id', 'device_id', 'machine_id', 'uuid'], source),
      name: read(['name', 'device_name', 'machine_name', 'title'], 'เครื่องเช่า'),
      spec: read(['spec', 'specification', 'hardware', 'description'], 'ไม่พบข้อมูลสเปค'),
      status: read(['status', 'state', 'availability', 'machine_status'], 'unknown'),
      source: source,
      prices: prices,
    );
  }
}

class ShopGame {
  const ShopGame({
    required this.id,
    required this.title,
    required this.imageUrl,
    required this.devices,
  });

  final String id;
  final String title;
  final String imageUrl;
  final List<ShopDevice> devices;

  bool get hasAvailableDevice => devices.any((device) => device.isAvailable);
}

class ShopService {
  ShopService({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  static const _fallbackDevices = <ShopDevice>[
    ShopDevice(
      id: 'demo-core-01',
      name: 'ตัวอย่างเครื่องเช่า',
      spec: 'ยังเชื่อมต่อข้อมูลร้านไม่ได้',
      status: 'unknown',
      source: 'ข้อมูลตัวอย่าง',
      prices: [],
    ),
  ];

  static const _shops = <({String host, String code, String name})>[
    (host: 'https://corestation.cusmo84.online', code: 'CASBCS811917', name: 'CoreStation'),
    (host: 'https://toolman.cusmo84.online', code: 'GKNAYJ907680', name: 'Toolman'),
    (host: 'https://franc-ddc.cusmo84.online', code: 'SHHSZU817467', name: 'Franc DDC'),
  ];

  String _stripHtml(String value) {
    var text = value
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), ' · ')
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'");
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  String _attr(String html, String attribute) {
    final match = RegExp('''$attribute\\s*=\\s*["']([^"']*)["']''', caseSensitive: false).firstMatch(html);
    return match?.group(1)?.trim() ?? '';
  }

  List<ShopDevice> _parseDeviceCards(String html, String source) {
    final cards = RegExp(
      r'''<article[^>]*class=["'][^"']*dev-card[^"']*["'][^>]*>([\s\S]*?)</article>''',
      caseSensitive: false,
    ).allMatches(html);
    final devices = <ShopDevice>[];
    for (var index = 0; index < cards.length; index++) {
      final card = cards.elementAt(index).group(0) ?? '';
      final body = cards.elementAt(index).group(1) ?? '';
      final nameMatch = RegExp(r'''class=["'][^"']*dev-name-on-photo[^"']*["'][^>]*>([\s\S]*?)</''', caseSensitive: false).firstMatch(body);
      final name = _stripHtml(nameMatch?.group(1) ?? 'เครื่อง ${index + 1}');
      final status = _attr(card, 'data-dev-status');

      final specBlock = RegExp(r'''class=["'][^"']*dev-specs[^"']*["'][^>]*>([\s\S]*?)</ul>''', caseSensitive: false).firstMatch(body)?.group(1) ?? '';
      final specs = RegExp(r'''<li[^>]*>([\s\S]*?)</li>''', caseSensitive: false)
          .allMatches(specBlock)
          .map((match) => _stripHtml(match.group(1) ?? ''))
          .where((value) => value.isNotEmpty)
          .toList();

      final prices = RegExp(r'''<div[^>]*class=["'][^"']*dev-price-box[^"']*["'][^>]*>([\s\S]*?)(?=<div[^>]*class=["'][^"']*dev-price-box|</div>\s*</div>\s*</div>)''', caseSensitive: false)
          .allMatches(body)
          .map((match) => _stripHtml(match.group(1) ?? ''))
          .where((value) => value.isNotEmpty)
          .toList();

      devices.add(ShopDevice(
        id: '$source-$index',
        name: name,
        spec: specs.isEmpty ? 'ไม่พบข้อมูลสเปค' : specs.join(' · '),
        status: status.isEmpty ? 'unknown' : status,
        source: source,
        prices: prices,
      ));
    }
    return devices;
  }

  Future<List<ShopDevice>> fetchDevices() async {
    final result = <ShopDevice>[];
    for (final shop in _shops) {
      try {
        final response = await _dio.get<String>(
          '${shop.host}/api/tenant_login_devices.php',
          queryParameters: {'shop': shop.code},
          options: Options(
            responseType: ResponseType.plain,
            headers: {'Accept': 'application/json, text/html', 'User-Agent': 'Osmium Mobile'},
            sendTimeout: const Duration(seconds: 8),
            receiveTimeout: const Duration(seconds: 8),
            validateStatus: (status) => status != null && status < 500,
          ),
        );
        final raw = response.data ?? '';
        var html = raw;
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map) {
            final embedded = decoded['html'];
            if (embedded is String) html = embedded;
          }
        } catch (_) {
          // Some tenants return the HTML fragment directly.
        }
        result.addAll(_parseDeviceCards(html, shop.name));
      } catch (_) {
        // A tenant protected by Cloudflare or requiring a browser session is skipped.
      }
    }
    return result.isEmpty ? _fallbackDevices : result;
  }

  Future<List<ShopGame>> fetchShop() async {
    final devices = await fetchDevices();
    final gta6Devices = devices.where((device) => device.supportsGta6).toList();
    return [
      ShopGame(id: 'gta6', title: 'GTA 6', imageUrl: 'https://images.unsplash.com/photo-1542751371-adc38448a05e?auto=format&fit=crop&w=1200&q=85', devices: gta6Devices),
      ShopGame(id: 'gtav', title: 'GTAV', imageUrl: 'https://cdn.cloudflare.steamstatic.com/steam/apps/271590/header.jpg', devices: devices),
      ShopGame(id: 'rdr2', title: 'Red Dead Redemption 2', imageUrl: 'https://cdn.cloudflare.steamstatic.com/steam/apps/1174180/header.jpg', devices: devices),
      ShopGame(id: 'cyberpunk2077', title: 'Cyberpunk 2077', imageUrl: 'https://cdn.cloudflare.steamstatic.com/steam/apps/1091500/header.jpg', devices: devices),
      ShopGame(id: 'free-pc', title: 'เช่าคอมอิสระ', imageUrl: 'https://images.unsplash.com/photo-1593305841991-05c297ba4575?auto=format&fit=crop&w=1200&q=85', devices: devices),
    ];
  }
}
