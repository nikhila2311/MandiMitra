import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/crops.dart';
import '../../core/errors.dart';
import '../../core/language_toggle.dart';
import '../../core/locale.dart';
import '../../core/theme.dart' show appFont;
import '../../l10n/app_localizations.dart';
import '../auth/auth_repository.dart';
import '../auth/session.dart';
import 'location_service.dart';
import 'profile.dart';
import 'profile_validation.dart';

String profileErrorText(AppLocalizations l, ProfileError e) => switch (e) {
      ProfileError.nameRequired => l.nameRequired,
      ProfileError.villageRequired => l.villageRequired,
      ProfileError.districtRequired => l.districtRequired,
      ProfileError.cropsRequired => l.cropsRequired,
    };

/// One scrollable page used for first-time setup and for editing.
class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key, this.editing = false});
  final bool editing;

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _village;
  late String _state;
  String? _district;
  late Set<String> _crops;
  late String _language;
  double? _lat, _lng;
  LocationOutcome? _locOutcome;
  bool _locBusy = false, _saving = false, _submitted = false;
  Object? _saveError;

  @override
  void initState() {
    super.initState();
    final s = ref.read(sessionProvider);
    final p = s.profile;
    _name = TextEditingController(
        text: p?.fullName.isNotEmpty == true ? p!.fullName : (_googleName() ?? ''));
    _village = TextEditingController(text: p?.village ?? '');
    _state = kStates.contains(p?.state) ? p!.state : kStateAP;
    _district = kDistricts[_state]!.contains(p?.district) ? p!.district : null;
    _crops = {...?p?.crops};
    _language = p?.language ?? ref.read(localeProvider).languageCode;
    _lat = p?.lat;
    _lng = p?.lng;
  }

  String? _googleName() {
    try {
      return ref.read(authRepositoryProvider).displayName;
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _village.dispose();
    super.dispose();
  }

  Future<void> _useLocation() async {
    setState(() => _locBusy = true);
    final r = await ref.read(locationServiceProvider).current();
    if (!mounted) return;
    setState(() {
      _locBusy = false;
      _locOutcome = r.outcome;
      if (r.outcome == LocationOutcome.ok) {
        _lat = r.lat;
        _lng = r.lng;
      }
    });
  }

  Future<void> _save() async {
    setState(() {
      _submitted = true;
      _saveError = null;
    });
    final formOk = _form.currentState!.validate();
    if (!formOk || validateCrops(_crops) != null) return;
    final uid = ref.read(sessionProvider).userId;
    if (uid == null) return;
    final current = ref.read(sessionProvider).profile ?? Profile(id: uid);
    final p = Profile(
      id: uid,
      fullName: _name.text,
      village: _village.text,
      district: _district!,
      state: _state,
      lat: _lat ?? current.lat,
      lng: _lng ?? current.lng,
      language: _language,
      crops: kCrops.where(_crops.contains).toList(),
    );
    setState(() => _saving = true);
    try {
      await ref.read(sessionProvider.notifier).saveProfile(p);
      if (!mounted) return;
      final l = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.saved)));
      if (widget.editing && context.canPop()) context.pop();
    } catch (e) {
      if (mounted) setState(() => _saveError = e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final err = Theme.of(context).colorScheme.error;
    String? locText;
    if (_locOutcome == LocationOutcome.denied) locText = l.locationDenied;
    if (_locOutcome == LocationOutcome.serviceOff) locText = l.locationOff;
    if (_locOutcome == LocationOutcome.failed) locText = l.locationFailed;
    if (_lat != null && _lng != null && (locText == null)) {
      locText = l.locationSaved(_lat!.toStringAsFixed(4), _lng!.toStringAsFixed(4));
    }
    final cropErr = _submitted ? validateCrops(_crops) : null;

    return Scaffold(
      appBar: AppBar(title: Text(widget.editing ? l.editProfileTitle : l.profileSetupTitle)),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                key: const Key('name'),
                controller: _name,
                textCapitalization: TextCapitalization.words,
                style: const TextStyle(fontSize: 20),
                decoration: InputDecoration(labelText: l.nameLabel),
                validator: (v) => _err(l, validateName(v)),
              ),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                key: const Key('use-location'),
                onPressed: _locBusy ? null : _useLocation,
                icon: _locBusy
                    ? const SizedBox(
                        width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 3))
                    : const Icon(Icons.my_location, size: 26),
                label: Text(l.useMyLocation),
              ),
              if (locText != null) ...[
                const SizedBox(height: 8),
                Text(locText,
                    style: TextStyle(
                        fontSize: 16,
                        color: _locOutcome == null || _locOutcome == LocationOutcome.ok
                            ? null
                            : err)),
              ],
              const SizedBox(height: 20),
              TextFormField(
                key: const Key('village'),
                controller: _village,
                textCapitalization: TextCapitalization.words,
                style: const TextStyle(fontSize: 20),
                decoration: InputDecoration(labelText: l.villageLabel),
                validator: (v) => _err(l, validateVillage(v)),
              ),
              const SizedBox(height: 20),
              Text(l.stateLabel, style: t.titleMedium),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(minimumSize: const Size(0, 52)),
                segments: [
                  for (final s in kStates)
                    ButtonSegment(value: s, label: Text(stateLabel(l, s))),
                ],
                selected: {_state},
                onSelectionChanged: (s) => setState(() {
                  _state = s.first;
                  _district = null;
                }),
              ),
              const SizedBox(height: 20),
              DropdownButtonFormField<String>(
                key: ValueKey('district-$_state'),
                initialValue: _district,
                isExpanded: true,
                menuMaxHeight: 400,
                style: appFont(const TextStyle(fontSize: 20, color: Colors.black)),
                decoration: InputDecoration(labelText: l.districtLabel),
                items: [
                  for (final d in kDistricts[_state]!)
                    DropdownMenuItem(value: d, child: Text(d)),
                ],
                onChanged: (v) => setState(() => _district = v),
                validator: (v) => _err(l, validateDistrict(v)),
              ),
              const SizedBox(height: 24),
              Text(l.cropsLabel, style: t.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final c in kCrops)
                    FilterChip(
                      key: Key('crop-$c'),
                      label: Text(cropLabel(l, c)),
                      selected: _crops.contains(c),
                      onSelected: (on) =>
                          setState(() => on ? _crops.add(c) : _crops.remove(c)),
                    ),
                ],
              ),
              if (cropErr != null) ...[
                const SizedBox(height: 8),
                Text(profileErrorText(l, cropErr), style: TextStyle(color: err, fontSize: 16)),
              ],
              const SizedBox(height: 24),
              Text(l.languageLabel, style: t.titleMedium),
              const SizedBox(height: 8),
              LanguageToggle(
                value: _language,
                onChanged: (code) => setState(() => _language = code),
              ),
              const SizedBox(height: 32),
              if (_saveError != null) ...[
                Text(
                  isNetworkError(_saveError!) ? l.errNoInternet : l.saveFailed,
                  style: TextStyle(color: err, fontSize: 18),
                ),
                const SizedBox(height: 12),
              ],
              FilledButton(
                key: const Key('save'),
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3))
                    : Text(l.save),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  String? _err(AppLocalizations l, ProfileError? e) => e == null ? null : profileErrorText(l, e);
}
