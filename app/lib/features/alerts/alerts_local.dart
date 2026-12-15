import 'package:shared_preferences/shared_preferences.dart';

/// Where the phone keeps a farmer's alerts data (no provider imports, so the
/// session can clear it at sign-out without an import cycle).
String rulesKey(String uid) => 'alert_rules_v1:$uid';
String rulesDeletedKey(String uid) => 'alert_rules_deleted_v1:$uid';
String prefsKey(String uid) => 'notif_prefs_v1:$uid';
String prefsDirtyKey(String uid) => 'notif_prefs_dirty_v1:$uid';
String inboxKey(String uid) => 'inbox_v1:$uid';
String inboxReadKey(String uid) => 'inbox_read_pending_v1:$uid';

/// This phone's FCM token as last saved on the server for [uid].
String pushTokenKey(String uid) => 'push_token_v1:$uid';

/// Permission dialog already shown once (don't nag).
const pushAskedKey = 'push_permission_asked_v1';

Future<void> clearLocalAlerts(SharedPreferences sp, String uid) async {
  for (final k in [
    rulesKey(uid),
    rulesDeletedKey(uid),
    prefsKey(uid),
    prefsDirtyKey(uid),
    inboxKey(uid),
    inboxReadKey(uid),
    pushTokenKey(uid),
  ]) {
    await sp.remove(k);
  }
}
