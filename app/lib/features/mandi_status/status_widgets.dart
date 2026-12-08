import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/crops.dart';
import '../../core/errors.dart';
import '../../l10n/app_localizations.dart';
import '../pooling/pooling_providers.dart' show clockProvider;
import '../prices/price_logic.dart' show formatStamp;
import '../prices/price_widgets.dart' show showNotice;
import 'report_form_screen.dart';
import 'status_logic.dart';
import 'status_models.dart';
import 'status_providers.dart';

/// Coloured crowd chip: icon + "High crowd".
class CrowdChip extends StatelessWidget {
  const CrowdChip(this.crowd, {super.key});
  final CrowdLevel crowd;

  @override
  Widget build(BuildContext context) {
    final s = crowdStyle(crowd);
    return Container(
      key: Key('crowd-chip-${crowd.db}'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: s.bg, borderRadius: BorderRadius.circular(20), border: Border.all(color: s.fg)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(s.icon, size: 22, color: s.fg),
        const SizedBox(width: 6),
        Flexible(
          child: Text(crowdText(AppLocalizations.of(context), crowd),
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: s.fg)),
        ),
      ]),
    );
  }
}

/// "Live status" card for one mandi. Updates by itself (Realtime + every few minutes).
class LiveStatusCard extends ConsumerWidget {
  const LiveStatusCard({super.key, required this.mandiId, this.title, this.margin, this.onTap});
  final int mandiId;
  final String? title;
  final EdgeInsetsGeometry? margin;

  /// e.g. open the mandi page from a trip
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final st = ref.watch(mandiStatusProvider(mandiId));
    final now = ref.watch(clockProvider)();
    const small = TextStyle(fontSize: 14, color: Color(0xFF424242));

    final Widget body;
    switch (st) {
      case AsyncValue(:final value?):
        final s = value.value;
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (isFresh(s, now)) ...[
            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (s.crowd != null) CrowdChip(s.crowd!),
              if (s.marketOpen != null)
                Text(s.marketOpen! ? l.statusOpen : l.statusClosed,
                    key: const Key('status-open'),
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: s.marketOpen! ? const Color(0xFF1B5E20) : const Color(0xFFB71C1C))),
            ]),
            const SizedBox(height: 8),
            if (s.unloadWaitMin != null)
              Text(l.statusWait(formatWait(l, s.unloadWaitMin!)),
                  key: const Key('status-wait'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
            if (s.vehiclesWaiting != null)
              Text(l.statusVehicles(s.vehiclesWaiting!), key: const Key('status-vehicles'), style: const TextStyle(fontSize: 17)),
            if (s.buyersActive != null)
              Text(l.statusBuyers(s.buyersActive!), key: const Key('status-buyers'), style: const TextStyle(fontSize: 17)),
            const SizedBox(height: 4),
            Text(l.statusBasedOn(s.reportCount, formatAgo(l, now, s.newestAt!)),
                key: const Key('status-based-on'), style: small),
          ] else ...[
            Text(l.statusNoReports, key: const Key('status-none'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            Text(l.statusNoReportsHint, style: small),
          ],
          if (value.fromCache)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(key: const Key('status-offline'), children: [
                const Icon(Icons.cloud_off, size: 18),
                const SizedBox(width: 6),
                Expanded(child: Text(l.statusOfflineAt(formatStamp(value.fetchedAt)), style: small)),
              ]),
            ),
        ]);
      case AsyncValue(:final error?):
        body = Row(key: const Key('status-error'), children: [
          Expanded(
              child: Text(isNetworkError(error) ? l.errNoInternet : l.statusLoadFailed, style: const TextStyle(fontSize: 15))),
          TextButton(onPressed: () => ref.invalidate(mandiStatusProvider(mandiId)), child: Text(l.retry)),
        ]);
      default:
        body = const Padding(
            padding: EdgeInsets.all(8), child: Center(child: SizedBox.square(dimension: 24, child: CircularProgressIndicator())));
    }

    return Card(
      key: Key('live-status-$mandiId'),
      margin: margin ?? const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.sensors, size: 22, color: Color(0xFF1B5E20)),
              const SizedBox(width: 6),
              Expanded(child: Text(title ?? l.statusTitle, style: Theme.of(context).textTheme.titleMedium)),
              if (onTap != null) const Icon(Icons.chevron_right),
            ]),
            const SizedBox(height: 8),
            body,
          ]),
        ),
      ),
    );
  }
}

/// Small status chip for list rows: "Busy · ~2 h wait · 20 min ago". Nothing when the
/// mandi has no live status.
class LiveStatusBadge extends ConsumerWidget {
  const LiveStatusBadge({super.key, required this.mandiId, required this.among});
  final int mandiId;

  /// every mandi on the list (one call for all of them)
  final MandiIds among;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(liveStatusesProvider(among)).value?[mandiId];
    final now = ref.watch(clockProvider)();
    if (s == null || !isFresh(s, now)) return const SizedBox.shrink();
    final c = crowdStyle(s.crowd);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Container(
        key: Key('status-badge-$mandiId'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.fg)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(c.icon, size: 18, color: c.fg),
          const SizedBox(width: 4),
          Flexible(
            child: Text(badgeText(AppLocalizations.of(context), s, now),
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fg)),
          ),
        ]),
      ),
    );
  }
}

/// Mandi detail: live status card, "Report how it is now", recent reports with votes.
class MandiStatusSection extends ConsumerWidget {
  const MandiStatusSection({super.key, required this.mandiId, required this.mandiName});
  final int mandiId;
  final String mandiName;

  Future<void> _report(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final sent = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ReportFormScreen(mandiId: mandiId, mandiName: mandiName),
    ));
    if (sent == true && context.mounted) showNotice(context, l.reportSent);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LiveStatusCard(mandiId: mandiId),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: FilledButton.icon(
          key: const Key('report-now'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          icon: const Icon(Icons.campaign),
          label: Text(l.reportNowButton, textAlign: TextAlign.center),
          onPressed: () => _report(context),
        ),
      ),
      if (kDebugMode && ref.watch(debugToolsProvider)) const _DebugPretendSwitch(),
      RecentReports(mandiId: mandiId),
    ]);
  }
}

/// DEBUG BUILDS ONLY (never referenced in release: see [MandiStatusSection]).
class _DebugPretendSwitch extends ConsumerWidget {
  const _DebugPretendSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Material(
          color: const Color(0xFFFFF3E0),
          borderRadius: BorderRadius.circular(8),
          child: SwitchListTile(
          key: const Key('debug-pretend-at-mandi'),
          value: ref.watch(pretendAtMandiProvider),
          onChanged: (v) => ref.read(pretendAtMandiProvider.notifier).set(v),
          title: const Text('DEBUG: pretend I am at this mandi'),
          subtitle: const Text('Uses the mandi location instead of GPS. Debug builds only.'),
          ),
        ),
      );
}

/// Recent individual reports (time + values, no names) with "Still right? 👍 / 👎".
class RecentReports extends ConsumerWidget {
  const RecentReports({super.key, required this.mandiId});
  final int mandiId;

  Future<void> _vote(BuildContext context, WidgetRef ref, MandiReport r, bool yes) async {
    final l = AppLocalizations.of(context);
    try {
      await ref.read(statusActionsProvider).vote(mandiId, r.id, yes);
      if (context.mounted) showNotice(context, l.voteThanks);
    } catch (e) {
      if (context.mounted) showNotice(context, statusErrorText(l, e, post: true));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final reports = ref.watch(mandiReportsProvider(mandiId)).value?.value ?? const <MandiReport>[];
    if (reports.isEmpty) return const SizedBox.shrink();
    final now = ref.watch(clockProvider)();
    final near = ref.watch(nearMandiProvider(mandiId));
    final canVote = near is NearYes;
    final others = reports.any((r) => !r.isMine);

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: ExpansionTile(
        key: const Key('recent-reports'),
        title: Text(l.recentReportsTitle(reports.length), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (others && !canVote)
            Container(
              key: const Key('vote-hint'),
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(color: const Color(0xFFF5F5F5), borderRadius: BorderRadius.circular(8)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  switch (near) {
                    NearNo(:final error) when error.code != StatusErrorCode.tooFar => statusErrorText(l, error),
                    _ => l.voteNearOnly,
                  },
                  style: const TextStyle(fontSize: 15),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  key: const Key('vote-check-location'),
                  icon: near is NearChecking
                      ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.my_location),
                  label: Text(l.voteCheckLocation),
                  onPressed: near is NearChecking
                      ? null
                      : () async {
                          try {
                            await ref.read(nearMandiProvider(mandiId).notifier).check();
                          } catch (_) {/* shown in the hint */}
                        },
                ),
              ]),
            ),
          for (final r in reports) _ReportTile(r: r, now: now, canVote: canVote, onVote: (yes) => _vote(context, ref, r, yes)),
        ],
      ),
    );
  }
}

class _ReportTile extends StatelessWidget {
  const _ReportTile({required this.r, required this.now, required this.canVote, required this.onVote});
  final MandiReport r;
  final DateTime now;
  final bool canVote;
  final ValueChanged<bool> onVote;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final enabled = canVote && !r.isMine;
    Widget voteButton(bool yes) {
      final picked = r.myVote == yes;
      return OutlinedButton.icon(
        key: Key('vote-${yes ? 'yes' : 'no'}-${r.id}'),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          backgroundColor: picked ? const Color(0xFFE8F5E9) : null,
        ),
        onPressed: enabled ? () => onVote(yes) : null,
        icon: Icon(yes ? Icons.thumb_up_alt_outlined : Icons.thumb_down_alt_outlined,
            semanticLabel: yes ? l.voteYes : l.voteNo),
        label: Text('${yes ? r.stillTrueVotes : r.notTrueVotes}'),
      );
    }

    return Container(
      key: Key('report-${r.id}'),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFE0E0E0)))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(formatAgo(l, now, r.createdAt), style: const TextStyle(fontSize: 14, color: Color(0xFF424242))),
        Text(reportValues(l, r), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        if (r.note != null && r.note!.isNotEmpty) Text('“${r.note}”', style: const TextStyle(fontSize: 15)),
        const SizedBox(height: 4),
        Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (r.isMine)
            Text(l.ownReportTag, key: Key('own-report-${r.id}'),
                style: const TextStyle(fontSize: 14, fontStyle: FontStyle.italic))
          else
            Text(l.stillRight, style: const TextStyle(fontSize: 15)),
          voteButton(true),
          voteButton(false),
        ]),
      ]),
    );
  }
}

// ------------------------------------------------------------------ tips

class MandiPostsSection extends ConsumerWidget {
  const MandiPostsSection({super.key, required this.mandiId});
  final int mandiId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final posts = ref.watch(mandiPostsProvider(mandiId));
    final now = ref.watch(clockProvider)();
    final list = posts.value?.value ?? const <MandiPost>[];
    return Column(key: const Key('posts-section'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Text(l.postsTitle, style: Theme.of(context).textTheme.titleLarge),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: OutlinedButton.icon(
          key: const Key('write-tip'),
          icon: const Icon(Icons.edit_note),
          label: Text(l.writeTip),
          onPressed: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (_) => WriteTipSheet(mandiId: mandiId),
          ),
        ),
      ),
      if (posts.hasValue && list.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Text(l.postsEmpty, key: const Key('posts-empty'), style: const TextStyle(fontSize: 16)),
        ),
      for (final p in list) _PostTile(mandiId: mandiId, p: p, now: now),
    ]);
  }
}

class _PostTile extends ConsumerWidget {
  const _PostTile({required this.mandiId, required this.p, required this.now});
  final int mandiId;
  final MandiPost p;
  final DateTime now;

  Future<void> _flag(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final reason = await showDialog<FlagReason>(
      context: context,
      builder: (c) => SimpleDialog(
        key: const Key('flag-dialog'),
        title: Text(l.flagWhy),
        children: [
          for (final (r, t) in [
            (FlagReason.wrongInfo, l.flagWrongInfo),
            (FlagReason.abusive, l.flagAbusive),
            (FlagReason.spam, l.flagSpam),
            (FlagReason.other, l.flagOther),
          ])
            SimpleDialogOption(
              key: Key('flag-${r.db}'),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              onPressed: () => Navigator.pop(c, r),
              child: Text(t, style: const TextStyle(fontSize: 17)),
            ),
        ],
      ),
    );
    if (reason == null || !context.mounted) return;
    try {
      final hidden = await ref.read(statusActionsProvider).flag(mandiId, p.id, reason);
      if (context.mounted) showNotice(context, hidden ? l.flagHidden : l.flagDone);
    } catch (e) {
      if (context.mounted) showNotice(context, statusErrorText(l, e, post: true));
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(l.deleteTipConfirm, style: const TextStyle(fontSize: 17)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          FilledButton(key: const Key('confirm-delete-tip'), onPressed: () => Navigator.pop(c, true), child: Text(l.delete)),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await ref.read(statusActionsProvider).deletePost(mandiId, p.id);
      if (context.mounted) showNotice(context, l.tipDeleted);
    } catch (e) {
      if (context.mounted) showNotice(context, statusErrorText(l, e, post: true));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final meta = [
      formatAgo(l, now, p.createdAt),
      if (p.crop != null) cropLabel(l, p.crop!),
      if (p.isMine) l.yourTip,
      if (p.flaggedByMe) l.flaggedByYou,
    ].join(' · ');
    return Container(
      key: Key('post-${p.id}'),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(color: const Color(0xFFF7F7F2), borderRadius: BorderRadius.circular(8)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.text, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 2),
            Text(meta, style: const TextStyle(fontSize: 13, color: Color(0xFF424242))),
          ]),
        ),
        PopupMenuButton<String>(
          key: Key('post-menu-${p.id}'),
          tooltip: l.tipMenu,
          onSelected: (v) => v == 'delete' ? _delete(context, ref) : _flag(context, ref),
          itemBuilder: (_) => [
            if (p.isMine)
              PopupMenuItem(value: 'delete', key: const Key('post-delete'), child: Text(l.deleteTip))
            else
              PopupMenuItem(value: 'flag', key: const Key('post-flag'), enabled: !p.flaggedByMe, child: Text(l.flagTip)),
          ],
        ),
      ]),
    );
  }
}

/// "Write a tip": text (5-500), crop optional.
class WriteTipSheet extends ConsumerStatefulWidget {
  const WriteTipSheet({super.key, required this.mandiId});
  final int mandiId;

  @override
  ConsumerState<WriteTipSheet> createState() => _WriteTipSheetState();
}

class _WriteTipSheetState extends ConsumerState<WriteTipSheet> {
  final _text = TextEditingController();
  String? _crop;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    final l = AppLocalizations.of(context);
    final problem = validateTip(l, _text.text);
    if (problem != null) return setState(() => _error = problem);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(statusActionsProvider).post(widget.mandiId, _text.text, _crop);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(SnackBar(key: const Key('notice'), content: Text(l.tipPosted)));
    } catch (e) {
      if (mounted) setState(() => _error = statusErrorText(l, e, post: true));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l.writeTip, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          TextField(
            key: const Key('tip-text'),
            controller: _text,
            maxLength: kPostMax,
            minLines: 2,
            maxLines: 5,
            decoration: InputDecoration(labelText: l.tipLabel, hintText: l.tipHint),
          ),
          DropdownButtonFormField<String?>(
            key: const Key('tip-crop'),
            initialValue: _crop,
            isExpanded: true,
            decoration: InputDecoration(labelText: l.tipCropLabel),
            items: [
              DropdownMenuItem(value: null, child: Text(l.tipAnyCrop)),
              for (final c in kCrops) DropdownMenuItem(value: c, child: Text(cropLabel(l, c))),
            ],
            onChanged: (v) => setState(() => _crop = v),
          ),
          const SizedBox(height: 8),
          Text(l.tipRules, style: const TextStyle(fontSize: 14, color: Color(0xFF424242))),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, key: const Key('tip-error'), style: const TextStyle(fontSize: 15, color: Color(0xFFB71C1C))),
            ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('tip-post'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _busy ? null : _post,
            child: _busy
                ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(l.tipPost),
          ),
        ]),
      ),
    );
  }
}
