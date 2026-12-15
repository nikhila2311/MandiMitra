import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Where the phone keeps a farmer's sales (no session/provider imports, so the
/// session can clear them at sign-out).
String salesKey(String uid) => 'sales_v1:$uid';
String salesDeletedKey(String uid) => 'sales_deleted_v1:$uid';

/// Changes not yet on the server: unsynced rows + deletes not yet sent.
int pendingSalesChanges(SharedPreferences sp, String uid) {
  var n = sp.getStringList(salesDeletedKey(uid))?.length ?? 0;
  final s = sp.getString(salesKey(uid));
  if (s == null) return n;
  try {
    for (final j in jsonDecode(s) as List) {
      if ((j as Map<String, dynamic>)['synced'] != true) n++;
    }
  } catch (_) {/* unreadable copy: nothing to keep */}
  return n;
}

/// Removes the phone copy (sign-out on a shared phone: trader names are private).
Future<void> clearLocalSales(SharedPreferences sp, String uid) async {
  await sp.remove(salesKey(uid));
  await sp.remove(salesDeletedKey(uid));
}
