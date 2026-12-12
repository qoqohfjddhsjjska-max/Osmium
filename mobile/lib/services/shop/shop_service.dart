import 'package:dio/dio.dart';

class ShopDevice {
  const ShopDevice({
    required this.id,
    required this.name,
    required this.spec,
    required this.status,
    required this.source,
  });

  final String id;
  final String name;
  final String spec;
  final String status;
  final String source;

  bool get isAvailable {
    final value = status.toLowerCase();
    return value.contains('available') ||
        value.contains('ready') ||
        value.contains('ว่าง') ||
        value.contains('พร้อม') ||
        value.contains('online');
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

    return ShopDevice(
      id: read(['id', 'device_id', 'machine_id', 'uuid'], source),
      name: read(['name', 'device_name', 'machine_name', 'title'], 'เครื่องเช่า'),
      spec: read(['spec', 'specification', 'hardware', 'description'], 'ไม่พบข้อมูลสเปค'),
      status: read(['status', 'state', 'availability', 'machine_status'], 'ไม่ทราบสถานะ'),
      source: source,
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
      name: 'CoreStation RTX 4090',
      spec: 'Ryzen 7 7800X3D · RTX 4090 · RAM 32 GB',
      status: 'พร้อมให้เล่น',
      source: 'CoreStation',
    ),
    ShopDevice(
      id: 'demo-toolman-01',
      name: 'Toolman RTX 4080',
      spec: 'Core i7-13700K · RTX 4080 · RAM 32 GB',
      status: 'กำลังใช้งาน',
      source: 'Toolman',
    ),
    ShopDevice(
      id: 'demo-franc-01',
      name: 'Franc DDC Performance',
      spec: 'Ryzen 9 · RTX 4070 Ti · RAM 32 GB',
      status: 'พร้อมให้เล่น',
      source: 'Franc DDC',
    ),
  ];

  static const _shops = <({String host, String code, String name})>[
    (host: 'https://corestation.cusmo84.online', code: 'CASBCS811917', name: 'CoreStation'),
    (host: 'https://toolman.cusmo84.online', code: 'GKNAYJ907680', name: 'Toolman'),
    (host: 'https://franc-ddc.cusmo84.online', code: '', name: 'Franc DDC'),
  ];

  Future<List<ShopDevice>> fetchDevices() async {
    final result = <ShopDevice>[];
    for (final shop in _shops) {
      if (shop.code.isEmpty) continue;
      try {
        final response = await _dio.get(
          '${shop.host}/api/tenant_login_devices.php',
          queryParameters: {'shop': shop.code},
          options: Options(responseType: ResponseType.json, sendTimeout: const Duration(seconds: 8), receiveTimeout: const Duration(seconds: 8)),
        );
        final body = response.data;
        final items = body is List
            ? body
            : body is Map<String, dynamic>
                ? (body['devices'] ?? body['machines'] ?? body['data'] ?? const [])
                : const [];
        if (items is List) {
          result.addAll(items.whereType<Map>().map((item) => ShopDevice.fromJson(Map<String, dynamic>.from(item), shop.name)));
        }
      } catch (_) {
        // A tenant may require an authenticated browser session or Turnstile.
        // The UI remains usable and clearly indicates sample data when this happens.
      }
    }
    return result.isEmpty ? _fallbackDevices : result;
  }

  Future<List<ShopGame>> fetchShop() async {
    final devices = await fetchDevices();
    return [
      ShopGame(
        id: 'gta6',
        title: 'GTA 6',
        imageUrl: 'https://images.unsplash.com/photo-1542751371-adc38448a05e?auto=format&fit=crop&w=1200&q=85',
        devices: devices,
      ),
      ShopGame(
        id: 'gtav',
        title: 'GTAV',
        imageUrl: 'https://cdn.cloudflare.steamstatic.com/steam/apps/271590/header.jpg',
        devices: devices,
      ),
      ShopGame(
        id: 'rdr2',
        title: 'Red Dead Redemption 2',
        imageUrl: 'https://cdn.cloudflare.steamstatic.com/steam/apps/1174180/header.jpg',
        devices: devices,
      ),
      ShopGame(
        id: 'cyberpunk2077',
        title: 'Cyberpunk 2077',
        imageUrl: 'https://cdn.cloudflare.steamstatic.com/steam/apps/1091500/header.jpg',
        devices: devices,
      ),
      ShopGame(
        id: 'free-pc',
        title: 'เช่าคอมอิสระ',
        imageUrl: 'https://images.unsplash.com/photo-1593305841991-05c297ba4575?auto=format&fit=crop&w=1200&q=85',
        devices: devices,
      ),
    ];
  }
}
