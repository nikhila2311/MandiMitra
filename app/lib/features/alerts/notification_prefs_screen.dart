import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'alert_models.dart';
import 'alerts_store.dart';
import 'push_controller.dart';
import 'push_service.dart';

class NotificationPrefsScreen extends ConsumerWidget {
  const NotificationPrefsScreen({super.key});

  Future<void> _set(WidgetRef ref, NotificationPrefs p) async {
    await ref.read(notificationPrefsProvider.notifier).set(p);
    // a notification type turned on: a sensible moment to ask for permission
    await ref.read(pushControllerProvider.notifier).askPermission();
  }

  Future<void> _pickTime(BuildContext context, WidgetRef ref, NotificationPrefs p, {required bool start}) async {
    final cur = start ? p.quietStart : p.quietEnd;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: cur ~/ 60, minute: cur % 60),
    );
    if (t == null) return;
    final m = t.hour * 60 + t.minute;
    await ref.read(notificationPrefsProvider.notifier).set(start ? p.copyWith(quietStart: m) : p.copyWith(quietEnd: m));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final p = ref.watch(notificationPrefsProvider);
    final perm = ref.watch(pushControllerProvider);
    String time(int m) => MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay(hour: m ~/ 60, minute: m % 60));
    final items = [
      (PrefKind.priceAlerts, l.prefPriceAlerts, l.prefPriceAlertsDesc),
      (PrefKind.bestMandiDigest, l.prefDigest, l.prefDigestDesc),
      (PrefKind.forecastAlerts, l.prefForecast, l.prefForecastDesc),
      (PrefKind.pooling, l.prefPooling, l.prefPoolingDesc),
      (PrefKind.payments, l.prefPayments, l.prefPaymentsDesc),
      (PrefKind.mandiBusy, l.prefMandiBusy, l.prefMandiBusyDesc),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l.notifSettingsTitle)),
      body: ListView(
        key: const Key('prefs-list'),
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 32),
        children: [
          if (perm == PushPermission.denied)
            Container(
              key: const Key('push-blocked'),
              margin: const EdgeInsets.all(8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFFFF3E0), borderRadius: BorderRadius.circular(8)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(l.pushBlocked, style: const TextStyle(fontSize: 16)),
                const SizedBox(height: 8),
                OutlinedButton(
                  key: const Key('push-allow'),
                  onPressed: () => ref.read(pushControllerProvider.notifier).askPermission(),
                  child: Text(l.pushAllow),
                ),
              ]),
            ),
          for (final (k, title, desc) in items)
            SwitchListTile(
              key: Key('pref-${k.name}'),
              value: p.of(k),
              title: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              subtitle: Text(desc, style: const TextStyle(fontSize: 15)),
              onChanged: (v) => _set(ref, p.withKind(k, v)),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(l.prefOffNote, style: TextStyle(fontSize: 14, color: Colors.grey.shade800)),
          ),
          const Divider(height: 24),
          SwitchListTile(
            key: const Key('pref-quiet'),
            value: !p.quietOff,
            title: Text(l.quietHours, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            subtitle: Text(l.quietHoursDesc, style: const TextStyle(fontSize: 15)),
            onChanged: (v) => ref
                .read(notificationPrefsProvider.notifier)
                .set(v ? p.copyWith(quietStart: 21 * 60, quietEnd: 7 * 60) : p.copyWith(quietStart: 0, quietEnd: 0)),
          ),
          if (!p.quietOff)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(spacing: 12, runSpacing: 8, children: [
                OutlinedButton.icon(
                  key: const Key('quiet-start'),
                  icon: const Icon(Icons.bedtime_outlined),
                  label: Text('${l.quietFrom} ${time(p.quietStart)}'),
                  onPressed: () => _pickTime(context, ref, p, start: true),
                ),
                OutlinedButton.icon(
                  key: const Key('quiet-end'),
                  icon: const Icon(Icons.wb_sunny_outlined),
                  label: Text('${l.quietTo} ${time(p.quietEnd)}'),
                  onPressed: () => _pickTime(context, ref, p, start: false),
                ),
              ]),
            ),
        ],
      ),
    );
  }
}
