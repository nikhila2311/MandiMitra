import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/crops.dart';
import '../../core/router.dart';
import '../../l10n/app_localizations.dart';
import '../auth/session.dart';
import '../mandi_status/status_widgets.dart' show LiveStatusCard;
import 'pooling_logic.dart';
import 'pooling_models.dart';
import 'pooling_providers.dart';
import 'pooling_repository.dart';
import 'pooling_ui.dart';

class TripDetailScreen extends ConsumerWidget {
  const TripDetailScreen({super.key, required this.tripId, this.myQuantity});
  final int tripId;

  /// Prefill for the request form (from Find trips).
  final double? myQuantity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final uid = ref.watch(sessionProvider.select((s) => s.userId)) ?? '';
    final detail = ref.watch(tripDetailProvider(tripId));
    return Scaffold(
      appBar: AppBar(title: Text(l.tripTitle)),
      body: SafeArea(
        child: detail.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ListView(children: [
            ErrorState(error: e, onRetry: () => ref.invalidate(tripDetailProvider(tripId))),
          ]),
          data: (d) => RefreshIndicator(
            onRefresh: () => ref.refresh(tripDetailProvider(tripId).future),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _Summary(d: d),
                const SizedBox(height: 16),
                // the destination mandi right now (crowd reports)
                if (!d.trip.isClosed)
                  LiveStatusCard(
                    key: const Key('trip-mandi-status'),
                    mandiId: d.trip.mandiId,
                    title: l.tripMandiStatusTitle,
                    margin: const EdgeInsets.only(bottom: 16),
                    onTap: () => context.push('${Routes.mandis}/mandi/${d.trip.mandiId}'),
                  ),
                _CostSplit(d: d, viewer: uid, myQuantity: myQuantity),
                const SizedBox(height: 16),
                if (d.isConfirmedMember(uid) && d.accepted.isNotEmpty) ...[
                  _ConfirmedCard(d: d, viewer: uid),
                  const SizedBox(height: 16),
                ] else if (!d.trip.isClosed) ...[
                  Row(children: [
                    const Icon(Icons.lock_outline),
                    const SizedBox(width: 8),
                    Expanded(child: Text(l.phoneHidden, key: const Key('phone-hidden'),
                        style: const TextStyle(fontSize: 16))),
                  ]),
                  const SizedBox(height: 16),
                ],
                if (uid == d.trip.ownerId)
                  _OwnerPanel(d: d)
                else
                  _RequesterPanel(d: d, viewer: uid, myQuantity: myQuantity),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _act(BuildContext context, WidgetRef ref, int tripId, Future<void> Function() f,
    {String? done}) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    await f();
    if (done != null) messenger.showSnackBar(SnackBar(content: Text(done)));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(poolingErrorText(l, e))));
  } finally {
    ref.invalidate(tripDetailProvider(tripId));
    ref.invalidate(poolingOverviewProvider);
  }
}

/// Yes / No dialog with big buttons; false if dismissed.
Future<bool> _confirm(BuildContext context, String question) async {
  final l = AppLocalizations.of(context);
  final yes = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(question, style: const TextStyle(fontSize: 19)),
      actions: [
        OutlinedButton(key: const Key('confirm-no'), onPressed: () => Navigator.pop(c, false), child: Text(l.no)),
        FilledButton(
          key: const Key('confirm-yes'),
          style: FilledButton.styleFrom(minimumSize: const Size(96, 56)),
          onPressed: () => Navigator.pop(c, true),
          child: Text(l.yes),
        ),
      ],
    ),
  );
  return yes == true;
}

/// Name with small "owner" / "you" tags on their own line (no brackets to wrap).
class MemberName extends StatelessWidget {
  const MemberName({super.key, required this.name, this.isOwner = false, this.isYou = false, required this.style});
  final String name;
  final bool isOwner, isYou;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name.isEmpty ? '—' : name, style: style),
        if (isOwner || isYou)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(spacing: 4, runSpacing: 4, children: [
              if (isOwner) _Tag(l.ownerTag, key: const Key('tag-owner')),
              if (isYou) _Tag(l.youTag, key: const Key('tag-you')),
            ]),
          ),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(10)),
      child: Text(text, maxLines: 1, style: TextStyle(fontSize: 13, color: c, fontWeight: FontWeight.w600)),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.d});
  final TripDetail d;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final trip = d.trip;
    final left = remainingCapacity(trip, d.accepted);
    // non-members can't see other accepted requests; use the DB-maintained total
    final shownLeft = left < remainingOf(trip) ? left : remainingOf(trip);
    const s = TextStyle(fontSize: 17);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: Text('${trip.pickupVillage} → ${trip.mandiName}',
                  style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700))),
              StatusChip.trip(trip.status),
            ]),
            const SizedBox(height: 8),
            Text('${fmtDay(context, trip.travelDate)} · ${fmtWindow(trip.windowStart, trip.windowEnd)}', style: s),
            Text('${cropLabel(l, trip.crop)} · ${vehicleLabel(l, trip.vehicleType)} · '
                '${l.quintals(fmtQ(trip.capacityQ))}', style: s),
            Text(l.tripPostedBy(trip.ownerName), style: s),
            const SizedBox(height: 6),
            Text(l.spaceLeft(fmtQ(shownLeft < 0 ? 0 : shownLeft)),
                style: TextStyle(fontSize: 18, color: Colors.green.shade800, fontWeight: FontWeight.w700)),
            if (trip.costRs == null) Text(l.costNotFixed, style: s),
            if (trip.notes != null && trip.notes!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(trip.notes!, style: const TextStyle(fontSize: 16, fontStyle: FontStyle.italic)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Members (owner + accepted) with quantities, pickups and cost shares.
class _CostSplit extends StatelessWidget {
  const _CostSplit({required this.d, required this.viewer, this.myQuantity});
  final TripDetail d;
  final String viewer;
  final double? myQuantity;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final trip = d.trip;
    final members = <(String id, String name, double q, String village)>[
      (trip.ownerId, trip.ownerName, trip.quantityQ, trip.pickupVillage),
      for (final r in d.accepted) (r.requesterId, r.requesterName, r.quantityQ, r.pickupVillage),
    ];
    final shares = trip.costRs == null
        ? const <String, int>{}
        : splitCost(trip.costRs!, {for (final m in members) m.$1: m.$3}, owner: trip.ownerId);
    Widget name(String id, String n) => MemberName(
        name: n, isOwner: id == trip.ownerId, isYou: id == viewer, style: const TextStyle(fontSize: 16));

    const head = TextStyle(fontSize: 15, fontWeight: FontWeight.w700);
    const cell = TextStyle(fontSize: 16);
    Widget pad(Widget w) => Padding(padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4), child: w);
    final showShare = trip.costRs != null;
    final notMember = !d.isConfirmedMember(viewer) && viewer != trip.ownerId;
    final estimate = (notMember && myQuantity != null && myQuantity! > 0) ? estimatedShare(trip, myQuantity!) : null;

    return Column(
      key: const Key('cost-split'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(showShare ? l.costSplitTitle(fmtRs(trip.costRs!)) : l.membersTitle,
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 6),
        Table(
          border: TableBorder(horizontalInside: BorderSide(color: Colors.grey.shade300)),
          columnWidths: const {0: FlexColumnWidth(3), 1: FlexColumnWidth(2), 2: FlexColumnWidth(3), 3: FlexColumnWidth(2)},
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            TableRow(children: [
              pad(Text(l.colName, style: head)),
              pad(Text(l.colQuantity, style: head)),
              pad(Text(l.colPickup, style: head)),
              pad(Text(showShare ? l.colShare : '', style: head)),
            ]),
            for (final m in members)
              TableRow(children: [
                pad(name(m.$1, m.$2)),
                pad(Text(l.quintals(fmtQ(m.$3)), style: cell)),
                pad(Text(m.$4, style: cell)),
                pad(Text(showShare ? fmtRs(shares[m.$1]!) : '',
                    key: Key('share-${m.$1}'), style: cell.copyWith(fontWeight: FontWeight.w700))),
              ]),
          ],
        ),
        if (estimate != null) ...[
          const SizedBox(height: 8),
          Text(l.yourShare(fmtRs(estimate)), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        ],
      ],
    );
  }
}

/// Shown only to confirmed members: pickups, shares and phone numbers.
class _ConfirmedCard extends ConsumerWidget {
  const _ConfirmedCard({required this.d, required this.viewer});
  final TripDetail d;
  final String viewer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final trip = d.trip;
    final members = <(String id, String name, double q, String village)>[
      (trip.ownerId, trip.ownerName, trip.quantityQ, trip.pickupVillage),
      for (final r in d.accepted) (r.requesterId, r.requesterName, r.quantityQ, r.pickupVillage),
    ];
    // Only confirmed members' phones, even if more rows were returned.
    final phones = {
      for (final c in d.contacts)
        if (d.isConfirmedMember(c.userId)) c.userId: c.phone,
    };
    final shares = trip.costRs == null
        ? const <String, int>{}
        : splitCost(trip.costRs!, {for (final m in members) m.$1: m.$3}, owner: trip.ownerId);
    return Card(
      key: const Key('confirmed-card'),
      color: Colors.green.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.verified, color: Colors.green.shade800, size: 28),
              const SizedBox(width: 8),
              Text(l.confirmedTitle, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
            ]),
            Text(l.confirmedHint, style: const TextStyle(fontSize: 16)),
            const Divider(height: 24),
            for (final m in members)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MemberName(name: m.$2, isOwner: m.$1 == trip.ownerId, isYou: m.$1 == viewer,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                          Text('${m.$4} · ${l.quintals(fmtQ(m.$3))}'
                              '${shares[m.$1] == null ? '' : ' · ₹${fmtRs(shares[m.$1]!)}'}',
                              style: const TextStyle(fontSize: 16)),
                          if (phones[m.$1] != null)
                            Text(phones[m.$1]!, key: Key('phone-${m.$1}'), style: const TextStyle(fontSize: 17)),
                        ],
                      ),
                    ),
                    if (m.$1 != viewer && phones[m.$1] != null)
                      FilledButton.icon(
                        key: Key('call-${m.$1}'),
                        style: FilledButton.styleFrom(minimumSize: const Size(96, 56)),
                        onPressed: () => ref.read(dialerProvider).call(phones[m.$1]!),
                        icon: const Icon(Icons.call),
                        label: Text(l.call),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _OwnerPanel extends ConsumerWidget {
  const _OwnerPanel({required this.d});
  final TripDetail d;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final repo = ref.read(poolingRepositoryProvider);
    final trip = d.trip;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l.pendingTitle, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        if (d.pending.isEmpty) InfoState(icon: Icons.inbox_outlined, text: l.noPending),
        for (final r in d.pending)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.requesterName, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                  Text('${r.pickupVillage} · ${l.quintals(fmtQ(r.quantityQ))}', style: const TextStyle(fontSize: 17)),
                  if (r.message != null && r.message!.isNotEmpty)
                    Text('"${r.message}"', style: const TextStyle(fontSize: 16, fontStyle: FontStyle.italic)),
                  const SizedBox(height: 10),
                  if (!trip.isClosed)
                    Row(children: [
                      Expanded(
                        child: FilledButton.icon(
                          key: Key('accept-${r.id}'),
                          onPressed: () => _act(context, ref, trip.id,
                              () => repo.setRequestStatus(r.id, RequestStatus.accepted)),
                          icon: const Icon(Icons.check),
                          label: Text(l.accept),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          key: Key('reject-${r.id}'),
                          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                          onPressed: () => _act(context, ref, trip.id,
                              () => repo.setRequestStatus(r.id, RequestStatus.rejected)),
                          icon: const Icon(Icons.close),
                          label: Text(l.reject),
                        ),
                      ),
                    ]),
                ],
              ),
            ),
          ),
        if (!trip.isClosed) ...[
          const SizedBox(height: 20),
          if (canMarkCompleted(trip, ref.watch(clockProvider)())) ...[
            OutlinedButton.icon(
              key: const Key('mark-completed'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
              onPressed: () async {
                final yes = await _confirm(context, l.tripHappenedQ);
                if (yes && context.mounted) {
                  await _act(context, ref, trip.id, () => repo.setTripStatus(trip.id, TripStatus.completed));
                }
              },
              icon: const Icon(Icons.done_all),
              label: Text(l.markCompleted),
            ),
            const SizedBox(height: 10),
          ],
          OutlinedButton.icon(
            key: const Key('cancel-trip'),
            style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
                foregroundColor: Colors.red.shade800,
                side: BorderSide(color: Colors.red.shade800, width: 2)),
            onPressed: () async {
              final yes = await _confirm(context, l.cancelTripConfirm);
              if (yes && context.mounted) {
                await _act(context, ref, trip.id, () => repo.setTripStatus(trip.id, TripStatus.cancelled));
              }
            },
            icon: const Icon(Icons.cancel_outlined),
            label: Text(l.cancelTrip),
          ),
        ],
      ],
    );
  }
}

class _RequesterPanel extends ConsumerStatefulWidget {
  const _RequesterPanel({required this.d, required this.viewer, this.myQuantity});
  final TripDetail d;
  final String viewer;
  final double? myQuantity;
  @override
  ConsumerState<_RequesterPanel> createState() => _RequesterPanelState();
}

class _RequesterPanelState extends ConsumerState<_RequesterPanel> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _qty, _village, _phone;
  final _msg = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    final mine = widget.d.requestOf(widget.viewer);
    final p = ref.read(sessionProvider).profile;
    final q = mine?.quantityQ ?? widget.myQuantity;
    _qty = TextEditingController(text: q == null || q <= 0 ? '' : fmtQ(q));
    _village = TextEditingController(text: mine?.pickupVillage ?? p?.village ?? '');
    _phone = TextEditingController(text: savedPoolPhone(ref));
  }

  @override
  void dispose() {
    for (final c in [_qty, _village, _phone, _msg]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    final l = AppLocalizations.of(context);
    final p = ref.read(sessionProvider).profile;
    final phone = normalizePhone(_phone.text)!;
    setState(() => _sending = true);
    await _act(context, ref, widget.d.trip.id, () async {
      await ref.read(poolingRepositoryProvider).requestSeat(
            widget.viewer,
            SeatRequest(
              tripId: widget.d.trip.id,
              quantityQ: parseQuantity(_qty.text)!,
              pickupVillage: _village.text,
              pickupLat: p?.lat,
              pickupLng: p?.lng,
              message: _msg.text,
              phone: phone,
            ),
          );
      await savePoolPhone(ref, phone);
    }, done: l.requestSent);
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = widget.d;
    final mine = d.requestOf(widget.viewer);
    final repo = ref.read(poolingRepositoryProvider);
    String? e(TripFormError? x) => x == null ? null : tripFormErrorText(l, x);

    if (mine != null && mine.status != RequestStatus.cancelled) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Text(l.poolMyRequests, style: Theme.of(context).textTheme.titleLarge),
            const Spacer(),
            StatusChip.request(mine.status),
          ]),
          const SizedBox(height: 8),
          if (mine.status == RequestStatus.pending)
            Text(l.requestWaiting, style: const TextStyle(fontSize: 17)),
          if (mine.status == RequestStatus.rejected)
            Text(l.requestRejected, style: const TextStyle(fontSize: 17)),
          if (mine.status == RequestStatus.pending || mine.status == RequestStatus.accepted) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('cancel-request'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
              onPressed: () => _act(context, ref, d.trip.id,
                  () => repo.setRequestStatus(mine.id, RequestStatus.cancelled)),
              icon: const Icon(Icons.undo),
              label: Text(l.requestCancel),
            ),
          ],
        ],
      );
    }
    if (d.trip.status != TripStatus.open) return const SizedBox.shrink();

    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.requestTitle, style: Theme.of(context).textTheme.titleLarge),
          if (mine?.status == RequestStatus.cancelled)
            Text(l.requestCancelledInfo, style: const TextStyle(fontSize: 16)),
          const SizedBox(height: 10),
          TextFormField(
            key: const Key('req-qty'),
            controller: _qty,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(fontSize: 20),
            decoration: InputDecoration(labelText: l.fieldMyQuantity),
            validator: (v) {
              final q = validateQuantity(v);
              if (q != null) return e(q);
              return parseQuantity(v)! > remainingOf(d.trip) + 1e-9 ? l.errOverCapacity : null;
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            key: const Key('req-village'),
            controller: _village,
            style: const TextStyle(fontSize: 20),
            decoration: InputDecoration(labelText: l.fieldPickupVillage),
            validator: (v) => (v == null || v.trim().isEmpty) ? l.villageRequired : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            key: const Key('req-phone'),
            controller: _phone,
            keyboardType: TextInputType.phone,
            style: const TextStyle(fontSize: 20),
            decoration: InputDecoration(labelText: l.fieldPhone, helperText: l.phoneHint),
            validator: (v) => e(validatePhone(v)),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _msg,
            maxLength: 300,
            style: const TextStyle(fontSize: 18),
            decoration: InputDecoration(labelText: l.requestMessage),
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('send-request'),
            onPressed: _sending ? null : _send,
            child: _sending
                ? const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3))
                : Text(l.requestSend),
          ),
        ],
      ),
    );
  }
}
