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

class PostTripScreen extends ConsumerStatefulWidget {
  const PostTripScreen({super.key});
  @override
  ConsumerState<PostTripScreen> createState() => _PostTripScreenState();
}

class _PostTripScreenState extends ConsumerState<PostTripScreen> {
  final _form = GlobalKey<FormState>();
  final _qty = TextEditingController();
  final _capacity = TextEditingController();
  final _cost = TextEditingController();
  final _phone = TextEditingController();
  final _notes = TextEditingController();
  late final TextEditingController _village;
  late String _crop;
  Mandi? _mandi;
  late DateTime _date;
  int _from = 6 * 60, _to = 12 * 60;
  String _vehicle = 'tractor';
  double? _lat, _lng;
  bool _saving = false, _submitted = false, _locBusy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    final p = ref.read(sessionProvider).profile;
    _village = TextEditingController(text: p?.village ?? '');
    _crop = (p?.crops.isNotEmpty ?? false) ? p!.crops.first : kCrops.first;
    _lat = p?.lat;
    _lng = p?.lng;
    _date = dateOnly(DateTime.now()).add(const Duration(days: 1));
    _phone.text = savedPoolPhone(ref);
  }

  @override
  void dispose() {
    for (final c in [_qty, _capacity, _cost, _phone, _notes, _village]) {
      c.dispose();
    }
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

  Future<void> _submit() async {
    setState(() {
      _submitted = true;
      _error = null;
    });
    final ok = _form.currentState!.validate();
    final errs = validateTripForm(
      quantity: _qty.text, capacity: _capacity.text, windowStart: _from, windowEnd: _to,
      cost: _cost.text, phone: _phone.text, mandiId: _mandi?.id, village: _village.text,
    );
    if (!ok || errs.isNotEmpty) return;
    final uid = ref.read(sessionProvider).userId;
    if (uid == null) return;
    final phone = normalizePhone(_phone.text)!;
    final costText = _cost.text.trim().replaceAll(',', '');
    final trip = Trip(
      ownerId: uid,
      crop: _crop,
      quantityQ: parseQuantity(_qty.text)!,
      mandiId: _mandi!.id,
      travelDate: _date,
      windowStart: _from,
      windowEnd: _to,
      pickupVillage: _village.text,
      pickupLat: _lat,
      pickupLng: _lng,
      vehicleType: _vehicle,
      capacityQ: parseQuantity(_capacity.text)!,
      costRs: costText.isEmpty ? null : int.parse(costText),
      notes: _notes.text,
    );
    setState(() => _saving = true);
    try {
      final id = await ref.read(poolingRepositoryProvider).postTrip(trip, phone);
      await savePoolPhone(ref, phone);
      ref.invalidate(poolingOverviewProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).tripPosted)));
      context.pushReplacement('/pooling/trip/$id');
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final err = Theme.of(context).colorScheme.error;
    String? e(TripFormError? x) => x == null ? null : tripFormErrorText(l, x);
    final windowErr = _submitted ? validateWindow(_from, _to) : null;
    final mandiErr = _submitted && _mandi == null;
    const gap = SizedBox(height: 18);

    return Scaffold(
      appBar: AppBar(title: Text(l.postTripTitle)),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(l.fieldCrop, style: t.titleMedium),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in kCrops)
                  ChoiceChip(
                    key: Key('crop-$c'),
                    label: Text(cropLabel(l, c)),
                    selected: _crop == c,
                    onSelected: (_) => setState(() => _crop = c),
                  ),
              ]),
              gap,
              TextFormField(
                key: const Key('qty'),
                controller: _qty,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(fontSize: 20),
                decoration: InputDecoration(labelText: l.fieldMyQuantity),
                validator: (v) => e(validateQuantity(v)),
              ),
              gap,
              PickerTile(
                key: const Key('mandi'),
                label: l.fieldMandi,
                value: _mandi?.label ?? l.chooseMandi,
                icon: Icons.storefront,
                onTap: _chooseMandi,
              ),
              if (mandiErr) Padding(
                padding: const EdgeInsets.only(top: 6, left: 12),
                child: Text(l.errMandi, style: TextStyle(color: err, fontSize: 15)),
              ),
              gap,
              PickerTile(
                key: const Key('date'),
                label: l.fieldDate,
                value: fmtDay(context, _date),
                icon: Icons.event,
                onTap: () async {
                  final today = dateOnly(DateTime.now());
                  final d = await showDatePicker(
                      context: context, initialDate: _date, firstDate: today,
                      lastDate: today.add(const Duration(days: 60)));
                  if (d != null) setState(() => _date = d);
                },
              ),
              gap,
              Text(l.fieldWindow, style: t.titleMedium),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: PickerTile(
                    key: const Key('from'), label: l.windowFrom, value: formatTime(_from), icon: Icons.schedule,
                    onTap: () async {
                      final m = await pickTime(context, _from);
                      if (m != null) setState(() => _from = m);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PickerTile(
                    key: const Key('to'), label: l.windowTo, value: formatTime(_to), icon: Icons.schedule,
                    onTap: () async {
                      final m = await pickTime(context, _to);
                      if (m != null) setState(() => _to = m);
                    },
                  ),
                ),
              ]),
              if (windowErr != null) Padding(
                padding: const EdgeInsets.only(top: 6, left: 12),
                child: Text(l.errWindow, style: TextStyle(color: err, fontSize: 15)),
              ),
              gap,
              TextFormField(
                key: const Key('village'),
                controller: _village,
                textCapitalization: TextCapitalization.words,
                style: const TextStyle(fontSize: 20),
                decoration: InputDecoration(labelText: l.fieldPickupVillage),
                validator: (v) => (v == null || v.trim().isEmpty) ? l.villageRequired : null,
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _locBusy ? null : _useLocation,
                icon: _locBusy
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 3))
                    : const Icon(Icons.my_location, size: 26),
                label: Text(_lat == null
                    ? l.useMyLocation
                    : l.locationSaved(_lat!.toStringAsFixed(4), _lng!.toStringAsFixed(4))),
              ),
              gap,
              Text(l.fieldVehicleType, style: t.titleMedium),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final v in kVehicleTypes)
                  ChoiceChip(
                    label: Text(vehicleLabel(l, v)),
                    selected: _vehicle == v,
                    onSelected: (_) => setState(() => _vehicle = v),
                  ),
              ]),
              gap,
              TextFormField(
                key: const Key('capacity'),
                controller: _capacity,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(fontSize: 20),
                decoration: InputDecoration(labelText: l.fieldCapacity),
                validator: (v) => e(validateCapacity(v, _qty.text)),
              ),
              gap,
              TextFormField(
                key: const Key('cost'),
                controller: _cost,
                keyboardType: TextInputType.number,
                style: const TextStyle(fontSize: 20),
                decoration: InputDecoration(labelText: l.fieldCost),
                validator: (v) => e(validateCost(v)),
              ),
              gap,
              TextFormField(
                key: const Key('phone'),
                controller: _phone,
                keyboardType: TextInputType.phone,
                style: const TextStyle(fontSize: 20),
                decoration: InputDecoration(labelText: l.fieldPhone, helperText: l.phoneHint),
                validator: (v) => e(validatePhone(v)),
              ),
              gap,
              TextFormField(
                controller: _notes,
                maxLength: 500,
                maxLines: 2,
                style: const TextStyle(fontSize: 18),
                decoration: InputDecoration(labelText: l.fieldNotes),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(poolingErrorText(l, _error!), style: TextStyle(color: err, fontSize: 16)),
              ],
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('submit-trip'),
                onPressed: _saving ? null : _submit,
                child: _saving
                    ? const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3))
                    : Text(l.postTripButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
