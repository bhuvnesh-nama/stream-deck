import 'dart:async';
import 'dart:convert';
import 'dart:io';

class DiscoveredHost {
  const DiscoveredHost({
    required this.hostName,
    required this.address,
  });

  final String hostName;
  final String address; // e.g. "192.168.43.120:8765"
}

class AuthResult {
  const AuthResult({
    required this.ok,
    this.hostName,
    this.message,
  });

  final bool ok;
  final String? hostName;
  final String? message;
}

/// Real WebSocket + UDP/Subnet Auto-Discovery client that finds the Desktop
/// Companion on Same Wi-Fi, Phone Hotspot, or USB Cable.
class DeckConnectionService {
  WebSocket? _socket;
  StreamSubscription<dynamic>? _subscription;
  bool _authenticated = false;

  final _telemetryController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _layoutController =
      StreamController<List<Map<String, dynamic>>>.broadcast();
  final _authController = StreamController<AuthResult>.broadcast();
  final _ackController = StreamController<String>.broadcast();
  final _statusController = StreamController<bool>.broadcast();

  Stream<Map<String, dynamic>> get telemetryStream =>
      _telemetryController.stream;
  Stream<List<Map<String, dynamic>>> get layoutStream =>
      _layoutController.stream;
  Stream<AuthResult> get authResultStream => _authController.stream;
  Stream<String> get ackStream => _ackController.stream;
  Stream<bool> get statusStream => _statusController.stream;

  bool get isSocketOpen =>
      _socket != null && _socket!.readyState == WebSocket.open;
  bool get isConnected => isSocketOpen && _authenticated;

  /// Scans via:
  /// 1) Passive UDP listener on port 8766 (catches Desktop's 1.5s beacon)
  /// 2) Active UDP probe to 255.255.255.255 + subnet broadcasts
  /// 3) Parallel WebSocket hello-probe across local & common Hotspot /24 subnets
  Future<List<DiscoveredHost>> discoverHosts({
    int wsPort = 8765,
    int discoveryPort = 8766,
  }) async {
    final found = <String, DiscoveredHost>{};

    final localIps = <String>[];
    final subnetPrefixes = <String>{
      '192.168.43', // Android Hotspot default
      '192.168.137', // Windows Mobile Hotspot default
      '172.20.10', // iOS Hotspot default
    };
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          final ip = addr.address;
          localIps.add(ip);
          final parts = ip.split('.');
          if (parts.length == 4) {
            subnetPrefixes.add('${parts[0]}.${parts[1]}.${parts[2]}');
          }
        }
      }
    } catch (_) {}

    // 1. Listen on UDP 8766 for Desktop beacons + send active probes
    Future<void> runUdp() async {
      RawDatagramSocket? listener;
      RawDatagramSocket? sender;
      try {
        listener = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4,
          discoveryPort,
          reuseAddress: true,
        );
        listener.broadcastEnabled = true;

        void handleDatagram(Datagram dg) {
          try {
            final json =
                jsonDecode(utf8.decode(dg.data)) as Map<String, dynamic>;
            if (json['service'] != 'stream_desk_desktop') return;
            final hostName = json['hostName']?.toString() ?? 'PC';
            final port = (json['port'] as num?)?.toInt() ?? wsPort;
            final address = '${dg.address.address}:$port';
            found[address] =
                DiscoveredHost(hostName: hostName, address: address);
            final extra = json['addresses'];
            if (extra is List) {
              for (final item in extra) {
                final s = item.toString();
                if (s.isNotEmpty && !found.containsKey(s)) {
                  found[s] = DiscoveredHost(hostName: hostName, address: s);
                }
              }
            }
          } catch (_) {}
        }

        final sub1 = listener.listen((event) {
          if (event != RawSocketEvent.read) return;
          final dg = listener?.receive();
          if (dg != null) handleDatagram(dg);
        });

        sender = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
        sender.broadcastEnabled = true;
        final sub2 = sender.listen((event) {
          if (event != RawSocketEvent.read) return;
          final dg = sender?.receive();
          if (dg != null) handleDatagram(dg);
        });

        final probe = utf8.encode('STREAM_DESK_DISCOVER');
        sender.send(probe, InternetAddress('255.255.255.255'), discoveryPort);
        for (final prefix in subnetPrefixes) {
          sender.send(probe, InternetAddress('$prefix.255'), discoveryPort);
        }

        await Future<void>.delayed(const Duration(milliseconds: 1800));
        await sub1.cancel();
        await sub2.cancel();
      } catch (_) {
      } finally {
        listener?.close();
        sender?.close();
      }
    }

    // 2. Parallel TCP/WebSocket subnet scan (works on Phone Hotspot!)
    Future<void> runSubnetScan() async {
      final candidates = <String>[];
      for (final prefix in subnetPrefixes) {
        for (var i = 1; i <= 254; i++) {
          final ip = '$prefix.$i';
          if (!localIps.contains(ip)) {
            candidates.add(ip);
          }
        }
      }

      const batchSize = 48;
      for (var i = 0; i < candidates.length; i += batchSize) {
        final end = (i + batchSize).clamp(0, candidates.length);
        final batch = candidates.sublist(i, end);
        await Future.wait(
          batch.map((ip) => _probeWsHost(ip, wsPort, found)),
        );
      }
    }

    await Future.wait([runUdp(), runSubnetScan()]);
    return found.values.toList();
  }

  Future<void> _probeWsHost(
    String ip,
    int port,
    Map<String, DiscoveredHost> found,
  ) async {
    final address = '$ip:$port';
    if (found.containsKey(address)) return;
    WebSocket? ws;
    try {
      ws = await WebSocket.connect('ws://$address').timeout(
        const Duration(milliseconds: 600),
      );
      final completer = Completer<void>();
      late final StreamSubscription<dynamic> sub;
      sub = ws.listen(
        (raw) {
          try {
            final data = jsonDecode(raw.toString()) as Map<String, dynamic>;
            if (data['type'] == 'hello') {
              final hostName = data['hostName']?.toString() ?? 'PC';
              found[address] =
                  DiscoveredHost(hostName: hostName, address: address);
            }
          } catch (_) {}
          if (!completer.isCompleted) completer.complete();
        },
        onDone: () {
          if (!completer.isCompleted) completer.complete();
        },
        onError: (_) {
          if (!completer.isCompleted) completer.complete();
        },
      );
      await completer.future.timeout(
        const Duration(milliseconds: 600),
        onTimeout: () {},
      );
      await sub.cancel();
    } catch (_) {
      // Host not listening on port
    } finally {
      await ws?.close();
    }
  }

  /// Connects to the Desktop Companion and authenticates with the 6-digit code.
  Future<AuthResult> connectAndAuthenticate({
    required String hostIp,
    required String pin,
    String deviceName = 'Mobile Stream Desk',
  }) async {
    await disconnect();
    final uri = hostIp.startsWith('ws://') || hostIp.startsWith('wss://')
        ? hostIp
        : 'ws://$hostIp';
    try {
      _socket = await WebSocket.connect(uri).timeout(
        const Duration(seconds: 4),
      );
    } catch (_) {
      _socket = null;
      _authenticated = false;
      _statusController.add(false);
      return const AuthResult(
        ok: false,
        message: 'Could not reach PC. Check Hotspot/Wi-Fi or USB cable.',
      );
    }

    final authCompleter = Completer<AuthResult>();
    _subscription = _socket!.listen(
      (raw) => _onMessage(raw, authCompleter),
      onDone: () {
        _socket = null;
        _authenticated = false;
        _statusController.add(false);
        if (!authCompleter.isCompleted) {
          authCompleter.complete(
            const AuthResult(ok: false, message: 'Connection closed by PC.'),
          );
        }
      },
      onError: (_) {
        _socket = null;
        _authenticated = false;
        _statusController.add(false);
        if (!authCompleter.isCompleted) {
          authCompleter.complete(
            const AuthResult(ok: false, message: 'WebSocket connection error.'),
          );
        }
      },
    );

    _socket!.add(
      jsonEncode({
        'type': 'auth',
        'pin': pin.trim(),
        'deviceName': deviceName,
      }),
    );

    return authCompleter.future.timeout(
      const Duration(seconds: 5),
      onTimeout: () => const AuthResult(
        ok: false,
        message: 'Timed out waiting for PC pairing response.',
      ),
    );
  }

  void _onMessage(dynamic raw, Completer<AuthResult>? authCompleter) {
    try {
      final data = jsonDecode(raw.toString()) as Map<String, dynamic>;
      final type = data['type'] as String?;

      if (type == 'hello') {
        if (data['requirePin'] == false && data['authenticated'] == true) {
          _authenticated = true;
          _statusController.add(true);
          final res = AuthResult(
            ok: true,
            hostName: data['hostName']?.toString(),
          );
          _authController.add(res);
          if (authCompleter != null && !authCompleter.isCompleted) {
            authCompleter.complete(res);
          }
        }
        _telemetryController.add(data);
      } else if (type == 'auth_result') {
        final ok = data['ok'] == true;
        _authenticated = ok;
        _statusController.add(ok);
        final res = AuthResult(
          ok: ok,
          hostName: data['hostName']?.toString(),
          message: data['message']?.toString(),
        );
        _authController.add(res);
        if (authCompleter != null && !authCompleter.isCompleted) {
          authCompleter.complete(res);
        }
      } else if (type == 'telemetry') {
        _telemetryController.add(data);
      } else if (type == 'sync_layout') {
        final rawKeys = data['keys'];
        if (rawKeys is List) {
          _layoutController.add(
            rawKeys.whereType<Map<String, dynamic>>().toList(),
          );
        }
      } else if (type == 'ack' || type == 'error') {
        final msg = data['message']?.toString();
        if (msg != null && msg.isNotEmpty) {
          _ackController.add(msg);
        }
      }
    } catch (_) {
      // Ignore malformed frames
    }
  }

  void sendAction({
    required String id,
    required String title,
    String? target,
    double? value,
    bool? active,
  }) {
    if (!isConnected) return;
    _socket!.add(
      jsonEncode({
        'type': value != null ? 'volume' : 'action',
        'id': id,
        'title': title,
        'target': target,
        'value': value,
        'active': active,
      }),
    );
  }

  Future<void> disconnect() async {
    await _subscription?.cancel();
    _subscription = null;
    await _socket?.close();
    _socket = null;
    _authenticated = false;
    _statusController.add(false);
  }

  Future<void> dispose() async {
    await disconnect();
    await _telemetryController.close();
    await _layoutController.close();
    await _authController.close();
    await _ackController.close();
    await _statusController.close();
  }
}
