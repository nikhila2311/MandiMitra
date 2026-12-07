import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/crops.dart';
import '../../core/router.dart';
import '../../l10n/app_localizations.dart';
import '../pooling/pooling_providers.dart' show clockProvider;
import '../prices/price_logic.dart' show formatRupees;
import 'alert_logic.dart';
import 'alert_models.dart';
import 'alerts_store.dart';
import 'notification_texts.dart';
import 'push_controller.dart';
import 'rule_form_screen.dart';

enum AlertsTab { inbox, rules }

/// Home bell -> Inbox tab; Settings -> My price alerts tab.
class AlertsScreen extends ConsumerStatefulWidget {
  const AlertsScreen({super.key, this.tab = AlertsTab.inbox});
  final AlertsTab tab;

  @override
  ConsumerState<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends ConsumerState<AlertsScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this, initialIndex: widget.tab.index);

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      ref.read(inboxProvider.notifier).refresh();
      ref.read(rulesProvider.notifier).sync();
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final unread = ref.watch(inboxProvider.select((s) => s.unread));
    return Scaffold(
      appBar: AppBar(
        title: Text(l.alertsTitle),
        actions: [
          IconButton(
            key: const Key('open-notif-settings'),
            tooltip: l.notifSettingsTitle,
            iconSize: 28,
            icon: const Icon(Icons.tune),
            onPressed: () => context.push(Routes.alertPrefs),
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          labelStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          tabs: [
            Tab(
              key: const Key('tab-inbox'),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: Text(l.inboxTab, overflow: TextOverflow.ellipsis)),
                if (unread > 0) ...[const SizedBox(width: 6), _CountBadge(unread)],
              ]),
            ),
            Tab(key: const Key('tab-rules'), child: Text(l.myAlertsTab, overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
      body: TabBarView(controller: _tabs, children: const [_InboxTab(), _RulesTab()]),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge(this.n);
  final int n;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        decoration: BoxDecoration(color: const Color(0xFFB71C1C), borderRadius: BorderRadius.circular(10)),
        child: Text(n > 99 ? '99+' : '$n', style: const TextStyle(color: Colors.white, fontSize: 13)),
      );
}

/// Home app-bar bell with the unread count.
class InboxBell extends ConsumerWidget {
  const InboxBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final n = ref.watch(inboxProvider.select((s) => s.unread));
    return IconButton(
      key: const Key('open-inbox'),
      tooltip: n > 0 ? '${l.openInbox}, ${l.unreadCount(n)}' : l.openInbox,
      iconSize: 30,
      onPressed: () => context.push(Routes.alerts),
      icon: Badge(
        key: const Key('inbox-badge'),
        isLabelVisible: n > 0,
        backgroundColor: const Color(0xFFB71C1C),
        label: Text(n > 99 ? '99+' : '$n', key: const Key('inbox-badge-count')),
        child: Icon(n > 0 ? Icons.notifications_active : Icons.notifications_none),
      ),
    );
  }
}

// ------------------------------------------------------------------ inbox

class _InboxTab extends ConsumerWidget {
  const _InboxTab();

  String _dayLabel(AppLocalizations l, DateTime day, DateTime now, String tag) {
    final today = DateTime(now.year, now.month, now.day);
    if (day == today) return l.inboxToday;
    if (day == today.subtract(const Duration(days: 1))) return l.inboxYesterday;
    return DateFormat.MMMEd(tag).format(day);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final tag = Localizations.localeOf(context).toLanguageTag();
    final s = ref.watch(inboxProvider);
    final now = ref.read(clockProvider)();
    final days = groupByDay(s.items);
    return RefreshIndicator(
      onRefresh: () => ref.read(inboxProvider.notifier).refresh(),
      child: ListView(
        key: const Key('inbox-list'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: [
          if (s.lastError != null && s.items.isNotEmpty)
            _Note(key: const Key('inbox-saved'), icon: Icons.cloud_off, text: l.inboxSaved),
          if (s.unread > 0)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                key: const Key('mark-all-read'),
                icon: const Icon(Icons.done_all),
                label: Text(l.markAllRead),
                onPressed: () => ref.read(inboxProvider.notifier).markAllRead(),
              ),
            ),
          if (s.items.isEmpty && !s.loading)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(l.inboxEmpty,
                  key: const Key('inbox-empty'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 17)),
            ),
          if (s.items.isEmpty && s.loading)
            const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
          for (final d in days) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
              child: Text(_dayLabel(l, d.day, now, tag),
                  key: Key('inbox-day-${d.day.toIso8601String().substring(0, 10)}'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ),
            for (final n in d.items) _InboxItem(n: n),
          ],
        ],
      ),
    );
  }
}

class _InboxItem extends ConsumerWidget {
  const _InboxItem({required this.n});
  final AppNotification n;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final tag = Localizations.localeOf(context).toLanguageTag();
    final (title, body) = notificationText(l, n, tag);
    final unread = !n.isRead;
    return Card(
      key: Key('inbox-item-${n.id}'),
      margin: const EdgeInsets.symmetric(vertical: 4),
      color: unread ? const Color(0xFFE8F5E9) : null,
      child: InkWell(
        onTap: () {
          ref.read(inboxProvider.notifier).markRead(n.id);
          ref.read(notificationOpenerProvider)(targetFor(n.type, n.data));
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(notificationIcon(n.type), size: 28, color: const Color(0xFF1B5E20)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title,
                    style: TextStyle(fontSize: 17, fontWeight: unread ? FontWeight.w800 : FontWeight.w600)),
                const SizedBox(height: 4),
                Text(body, style: const TextStyle(fontSize: 16)),
                const SizedBox(height: 4),
                Text(DateFormat.jm(tag).format(n.createdAt.toLocal()),
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
              ]),
            ),
            if (unread)
              Container(
                key: Key('unread-dot-${n.id}'),
                margin: const EdgeInsets.only(left: 8, top: 6),
                width: 12,
                height: 12,
                decoration: const BoxDecoration(color: Color(0xFFB71C1C), shape: BoxShape.circle),
              ),
          ]),
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({super.key, required this.icon, required this.text, this.color});
  final IconData icon;
  final String text;
  final Color? color;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: color ?? Colors.amber.shade100, borderRadius: BorderRadius.circular(8)),
        child: Row(children: [
          Icon(icon, size: 24),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 16))),
        ]),
      );
}

// ------------------------------------------------------------------ rules

/// "Red chilli (Teja) goes above ₹27,000 · at Guntur".
String ruleSummary(AppLocalizations l, AlertRule r) {
  final c = cropLabel(l, r.crop);
  final crop = r.variety == null ? c : '$c (${r.variety})';
  final what = switch (r.type) {
    RuleType.above => l.ruleAbove(crop, formatRupees(r.threshold)),
    RuleType.below => l.ruleBelow(crop, formatRupees(r.threshold)),
    RuleType.changePct =>
      l.ruleChange(crop, r.threshold == r.threshold.roundToDouble() ? '${r.threshold.toInt()}' : '${r.threshold}'),
  };
  final where = r.mandiId != null
      ? l.ruleAtMandi(r.mandiName ?? '#${r.mandiId}')
      : l.ruleWithinKm('${r.radiusKm ?? kDefaultRuleRadiusKm}');
  return '$what · $where';
}

class _RulesTab extends ConsumerWidget {
  const _RulesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(rulesProvider);
    return RefreshIndicator(
      onRefresh: () => ref.read(rulesProvider.notifier).sync(),
      child: ListView(
        key: const Key('rules-list'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: [
          if (s.limitHit || s.atLimit)
            _Note(
                key: const Key('rule-limit'),
                icon: Icons.info_outline,
                text: l.ruleLimitMsg,
                color: const Color(0xFFFFF3E0)),
          if (s.rules.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(l.rulesEmpty,
                  key: const Key('rules-empty'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 17)),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
              child: Text(l.ruleCount(s.rules.length), key: const Key('rule-count'), style: const TextStyle(fontSize: 15)),
            ),
          for (final r in s.rules)
            Card(
              key: Key('rule-${r.id}'),
              margin: const EdgeInsets.symmetric(vertical: 4),
              child: InkWell(
                onTap: () => context.push(Routes.alertRule, extra: RuleFormArgs(existing: r)),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(ruleSummary(l, r),
                            style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                color: r.active ? null : Colors.grey.shade600)),
                        if (!r.synced)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Row(children: [
                              Icon(Icons.cloud_upload_outlined, size: 16, color: Colors.grey.shade700),
                              const SizedBox(width: 4),
                              Flexible(
                                  child: Text(l.notSynced,
                                      key: Key('rule-unsynced-${r.id}'),
                                      style: TextStyle(fontSize: 14, color: Colors.grey.shade800))),
                            ]),
                          ),
                      ]),
                    ),
                    Switch(
                      key: Key('rule-switch-${r.id}'),
                      value: r.active,
                      onChanged: (v) => ref.read(rulesProvider.notifier).setActive(r.id, v),
                    ),
                  ]),
                ),
              ),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('add-rule'),
            icon: const Icon(Icons.add_alert),
            label: Text(l.addAlert),
            onPressed: s.atLimit ? null : () => context.push(Routes.alertRule, extra: const RuleFormArgs()),
          ),
        ],
      ),
    );
  }
}
