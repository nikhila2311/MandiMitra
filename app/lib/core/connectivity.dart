import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'config.dart';

/// "Can we reach the backend?" — a DNS lookup of the Supabase host (no data sent).
abstract class Connectivity {
  Future<bool> isOnline();
}

class DnsConnectivity implements Connectivity {
  @override
  Future<bool> isOnline() async {
    final host = Uri.tryParse(AppConfig.supabaseUrl)?.host;
    if (host == null || host.isEmpty) return false;
    try {
      final r = await InternetAddress.lookup(host).timeout(const Duration(seconds: 5));
      return r.isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}

final connectivityProvider = Provider<Connectivity>((ref) => DnsConnectivity());

/// How often to re-check while offline (null = never; tests drive it by hand).
final reconnectIntervalProvider = Provider<Duration?>((ref) => const Duration(seconds: 15));
