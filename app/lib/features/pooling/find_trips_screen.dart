import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/crops.dart';
import '../../l10n/app_localizations.dart';
import '../auth/session.dart';
import '../profile/location_service.dart';
import 'pooling_logic.dart';
import 'pooling_models.dart';
import 'pooling_providers.dart';
import 'pooling_repository.dart';
import 'pooling_ui.dart';

/// Prefill for the Find screen (e.g. from Compare: "Find a shared truck to this mandi").
class FindTripsArgs {
  const FindTripsArgs({this.crop, this.quantityQ, this.mandi});
  final String? crop;
  final double? quantityQ;
  final Mandi? mandi;
}

class FindTripsScreen extends ConsumerStatefulWidget {
  const FindTripsScreen({super.key, this.args});
  final FindTripsArgs? args;
  @override
  ConsumerState<FindTripsScreen> createState() => _FindTripsScreenState();
}

class _FindTripsScreenState extends ConsumerState<FindTripsScreen> {
  final _qty = TextEditingController();
  late String _crop;
  Mandi? _mandi;
  late DateTime _date;
  int _from = 6 * 60, _to = 12 * 60;
  double _radius = 15;
  double? _lat, _lng;
  bool _busy = false, _locBusy = false, _submitted = false;
  List<TripMatch>? _results;
  Object? _error;

  @override
  void initState() {
    super.initState();
    final p = ref.read(sessionProvider).profile;
    _crop = (p?.crops.isNotEmpty ?? false) ? p!.crops.first : kCrops.first;
    final a = widget.args;
    if (a != null) {
      if (a.crop != null && kCrops.contains(a.crop)) _crop = a.crop!;
      if (a.quantityQ != null && a.quantityQ! > 0) _qty.text = fmtQ(a.quantityQ!);
      _mandi = a.mandi;
    }
    _lat = p?.lat;
    _lng = p?.lng;
    _date = dateOnly(DateTime.now()).add(const Duration(days: 1));
  }

  @override
  void dispose() {
    _qty.dispose();
    super.dispose();
  }

  Future<void> _chooseMandi() async {
    final all = await ref.read(mandisProvider.future);
    if (!mounted) return;
    final m = await pickMandi(context, sortMandisByDistance(all, _lat, _lng), lat: _lat, lng: _lng);
    if (m != null) setState(() => _mandi = m);
  }

  Future<void> _useLocation() async {
    setState(() => _locBusy = true);
    final r = await ref.read(locationServiceProvider).current();
    if (!mounted) return;
    setState(() {
      _locBusy = false;
      if (r.outcome == LocationOutcome.ok) {
        _lat = r.lat;
        _lng = r.lng;
      }
    });
  }

  Future<void> _search() async {
    setState(() {
      _submitted = true;
      _error = null;
    });
    if (validateQuantity(_qty.text) != null || _mandi == null || validateWindow(_from, _to) != null) return;
    final uid = ref.read(sessionProvider).userId ?? '';
    setState(() => _busy = true);
    try {
      final trips = await ref.read(poolingRepositoryProvider).openTrips(mandiId: _mandi!.id, date: _date);
      final need = PoolNeed(
        userId: uid, crop: _crop, quantityQ: parseQuantity(_qty.text)!, mandiId: _mandi!.id,
        date: _date, windowStart: _from, windowEnd: _to, lat: _lat, lng: _lng,
      );
      if (mounted) setState(() => _results = findMatches(need, trips, radiusKm: _radius));
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final err = Theme.of(context).colorScheme.error;
    final qtyErr = _submitted ? validateQuantity(_qty.text) : null;
    final myQ = parseQuantity(_qty.text) ?? 0;
    const gap = SizedBox(height: 16);

    return Scaffold(
      appBar: AppBar(title: Text(l.poolFindTrip)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in kCrops)
                ChoiceChip(label: Text(cropLabel(l, c)), selected: _crop == c,
                    onSelected: (_) => setState(() => _crop = c)),
            ]),
            gap,
            TextField(
              key: const Key('find-qty'),
              controller: _qty,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 20),
              decoration: InputDecoration(
                  labelText: l.fieldMyQuantity, errorText: qtyErr == null ? null : tripFormErrorText(l, qtyErr)),
            ),
            gap,
            PickerTile(label: l.fieldMandi, value: _mandi?.label ?? l.chooseMandi, icon: Icons.storefront,
                onTap: _chooseMandi),
            if (_submitted && _mandi == null)
              Padding(padding: const EdgeInsets.only(top: 6, left: 12),
                  child: Text(l.errMandi, style: TextStyle(color: err, fontSize: 15))),
            gap,
            PickerTile(
              label: l.fieldDate, value: fmtDay(context, _date), icon: Icons.event,
              onTap: () async {
                final today = dateOnly(DateTime.now());
                final d = await showDatePicker(context: context, initialDate: _date, firstDate: today,
                    lastDate: today.add(const Duration(days: 60)));
                if (d != null) setState(() => _date = d);
              },
            ),
            gap,
            Row(children: [
              Expanded(child: PickerTile(label: l.windowFrom, value: formatTime(_from), icon: Icons.schedule,
                  onTap: () async {
                    final m = await pickTime(context, _from);
                    if (m != null) setState(() => _from = m);
                  })),
              const SizedBox(width: 10),
              Expanded(child: PickerTile(label: l.windowTo, value: formatTime(_to), icon: Icons.schedule,
                  onTap: () async {
                    final m = await pickTime(context, _to);
                    if (m != null) setState(() => _to = m);
                  })),
            ]),
            if (_submitted && validateWindow(_from, _to) != null)
              Padding(padding: const EdgeInsets.only(top: 6, left: 12),
                  child: Text(l.errWindow, style: TextStyle(color: err, fontSize: 15))),
            gap,
            Text(l.findRadius(_radius.round()), style: t.titleMedium),
            Slider(value: _radius, min: 5, max: 50, divisions: 9, label: '${_radius.round()}',
                onChanged: (v) => setState(() => _radius = v)),
            if (_lat == null) ...[
              Text(l.findNeedLocation, style: TextStyle(color: err, fontSize: 16)),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _locBusy ? null : _useLocation,
                icon: const Icon(Icons.my_location, size: 26),
                label: Text(l.useMyLocation),
              ),
              gap,
            ],
            FilledButton.icon(
              key: const Key('find-search'),
              onPressed: _busy ? null : _search,
              icon: _busy
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3))
                  : const Icon(Icons.search),
              label: Text(l.findSearch),
            ),
            const SizedBox(height: 20),
            if (_error != null) ErrorState(error: _error!, onRetry: _search),
            if (_results != null && _results!.isEmpty)
              InfoState(icon: Icons.search_off, text: l.findNoResults, action: l.poolPostTrip,
                  onAction: () => context.pushReplacement('/pooling/post')),
            for (final m in _results ?? const <TripMatch>[]) _MatchCard(match: m, myQ: myQ),
          ],
        ),
      ),
    );
  }
}

class _MatchCard extends StatelessWidget {
  const _MatchCard({required this.match, required this.myQ});
  final TripMatch match;
  final double myQ;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final trip = match.trip;
    final share = estimatedShare(trip, myQ);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => context.push('/pooling/trip/${trip.id}', extra: myQ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(child: Text(trip.pickupVillage,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600))),
                Text(l.distanceKm(fmtKm(match.distanceKm)),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              ]),
              Text(l.tripPostedBy(trip.ownerName), style: const TextStyle(fontSize: 16)),
              Text('${fmtWindow(trip.windowStart, trip.windowEnd)} · ${vehicleLabel(l, trip.vehicleType)}',
                  style: const TextStyle(fontSize: 16)),
              const SizedBox(height: 4),
              Text(l.spaceLeft(fmtQ(match.remainingQ)),
                  style: TextStyle(fontSize: 17, color: Colors.green.shade800, fontWeight: FontWeight.w700)),
              Text(share == null ? l.costNotFixed : l.yourShare(fmtRs(share)),
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}
