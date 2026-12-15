import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/crops.dart';
import '../../l10n/app_localizations.dart';
import '../auth/session.dart';
import '../prices/price_logic.dart' show formatRupees;
import '../prices/price_models.dart';
import '../prices/price_providers.dart';
import '../sales/sales_widgets.dart' show pickMandi;
import 'alert_logic.dart';
import 'alert_models.dart';
import 'alerts_repository.dart';
import 'alerts_store.dart';
import 'push_controller.dart';

/// [existing] edits a rule; otherwise a new rule, optionally prefilled from a
/// mandi screen ("Alert me when price goes above/below…").
class RuleFormArgs {
  const RuleFormArgs({this.existing, this.crop, this.variety, this.mandiId, this.mandiName, this.price});
  final AlertRule? existing;
  final String? crop, variety;
  final int? mandiId;
  final String? mandiName;

  /// latest modal price there (prefills the threshold, shown as a hint)
  final double? price;
}

String _num(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

class RuleFormScreen extends ConsumerStatefulWidget {
  const RuleFormScreen({super.key, this.args = const RuleFormArgs()});
  final RuleFormArgs args;

  @override
  ConsumerState<RuleFormScreen> createState() => _RuleFormScreenState();
}

class _RuleFormScreenState extends ConsumerState<RuleFormScreen> {
  late RuleType _type;
  late String _crop;
  String? _variety;
  int? _mandiId;
  String? _mandiName;
  late int _radiusKm;
  late bool _nearMe;
  late final TextEditingController _threshold;
  Set<RuleFormError> _errors = {};
  bool _tried = false;
  bool _saving = false;

  AlertRule? get _existing => widget.args.existing;

  @override
  void initState() {
    super.initState();
    final a = widget.args;
    final e = a.existing;
    final profileCrops = ref.read(sessionProvider).profile?.crops ?? const <String>[];
    _type = e?.type ?? RuleType.above;
    _crop = e?.crop ?? a.crop ?? (profileCrops.isNotEmpty ? profileCrops.first : kCrops.first);
    _variety = e != null ? e.variety : a.variety;
    _mandiId = e != null ? e.mandiId : a.mandiId;
    _mandiName = e != null ? e.mandiName : a.mandiName;
    _radiusKm = e?.radiusKm ?? kDefaultRuleRadiusKm;
    _nearMe = e != null ? e.mandiId == null : a.mandiId == null;
    _threshold = TextEditingController(
        text: e != null ? _num(e.threshold) : (a.price != null ? formatIndianPlain(a.price!) : ''));
  }

  @override
  void dispose() {
    _threshold.dispose();
    super.dispose();
  }

  bool get _hasLocation {
    final p = ref.read(sessionProvider).profile;
    return p?.lat != null && p?.lng != null;
  }

  Set<RuleFormError> _validate() => validateRule(
        type: _type,
        thresholdText: _threshold.text,
        mandiId: _nearMe ? null : _mandiId,
        radiusKm: _nearMe ? _radiusKm : null,
        hasLocation: _hasLocation,
        existingRules: ref.read(rulesProvider).rules.length,
        isNew: _existing == null,
      );

  Future<void> _pickMandi() async {
    List<PriceRow> rows = const [];
    try {
      rows = (await ref
              .read(nearbyPricesProvider((crop: _crop, variety: _variety, radiusKm: 150)).future)
              .timeout(const Duration(seconds: 8)))
          .value;
    } catch (_) {/* offline: search over all mandis still works */}
    if (!mounted) return;
    final m = await pickMandi(context, withData: rows);
    if (m == null || !mounted) return;
    setState(() {
      _mandiId = m.id;
      _mandiName = m.name;
      _nearMe = false;
      if (_tried) _errors = _validate();
    });
  }

  Future<void> _save() async {
    final l = AppLocalizations.of(context);
    setState(() {
      _tried = true;
      _errors = _validate();
    });
    if (_errors.isNotEmpty || _saving) return;
    setState(() => _saving = true);
    final store = ref.read(rulesProvider.notifier);
    final base = _existing ?? store.draft(crop: _crop);
    final rule = base.copyWith(
      type: _type,
      crop: _crop,
      variety: () => _variety,
      mandiId: () => _nearMe ? null : _mandiId,
      mandiName: () => _nearMe ? null : _mandiName,
      radiusKm: () => _nearMe ? _radiusKm : null,
      threshold: parseThreshold(_threshold.text),
    );
    final messenger = ScaffoldMessenger.of(context);
    try {
      await store.save(rule);
    } on RuleLimitException {
      if (mounted) {
        setState(() {
          _saving = false;
          _errors = {RuleFormError.limitReached};
        });
      }
      return;
    }
    // first alert set up: the sensible moment to ask for notification permission
    await ref.read(pushControllerProvider.notifier).askPermission();
    await Future<void>.delayed(const Duration(milliseconds: 600)); // give the first sync a moment
    final synced = ref.read(rulesProvider).byId(rule.id)?.synced ?? false;
    messenger.showSnackBar(SnackBar(content: Text(synced ? l.ruleSaved : l.ruleSavedOffline)));
    if (mounted) context.pop();
  }

  Future<void> _delete() async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        key: const Key('rule-delete-dialog'),
        title: Text(l.ruleDeleteConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          FilledButton(
            key: const Key('rule-delete-confirm'),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB71C1C), minimumSize: const Size(96, 48)),
            onPressed: () => Navigator.pop(c, true),
            child: Text(l.delete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await ref.read(rulesProvider.notifier).delete(_existing!.id);
    if (mounted) context.pop();
  }

  String? _errorText(AppLocalizations l, Set<RuleFormError> only) {
    final e = _errors.intersection(only);
    if (e.isEmpty) return null;
    return switch (e.first) {
      RuleFormError.thresholdMissing => l.errThresholdMissing,
      RuleFormError.thresholdInvalid => l.errThresholdInvalid,
      RuleFormError.priceTooHigh => l.errPriceTooHigh,
      RuleFormError.pctRange => l.errPctRange,
      RuleFormError.needWhere => l.errNeedWhere,
      RuleFormError.needLocation => l.errNeedLocation,
      RuleFormError.limitReached => l.ruleLimitMsg,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final order = ref.watch(cropOrderProvider);
    final varieties = ref.watch(varietiesProvider((crop: _crop, radiusKm: null))).value?.value ?? const [];
    final varietyItems = <String?>[null, ...{...varieties.map((v) => v.variety), ?_variety}];
    final pct = _type == RuleType.changePct;
    final limitErr = _errorText(l, {RuleFormError.limitReached});
    final whereErr = _errorText(l, {RuleFormError.needWhere, RuleFormError.needLocation});
    void revalidate() {
      if (_tried) setState(() => _errors = _validate());
    }

    return Scaffold(
      appBar: AppBar(title: Text(_existing == null ? l.newAlertTitle : l.editAlertTitle)),
      body: ListView(
        key: const Key('rule-form'),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          if (limitErr != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(limitErr, key: const Key('rule-form-limit'), style: const TextStyle(fontSize: 16, color: Color(0xFFB71C1C))),
            ),
          // ---------------- crop
          Text(l.fieldCrop, style: t.titleMedium),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in order)
              ChoiceChip(
                key: Key('rule-crop-$c'),
                label: Text(cropLabel(l, c), style: const TextStyle(fontSize: 16)),
                selected: _crop == c,
                onSelected: (_) => setState(() {
                  if (_crop != c) _variety = null;
                  _crop = c;
                }),
              ),
          ]),
          const SizedBox(height: 16),
          // ---------------- variety
          DropdownButtonFormField<String?>(
            key: const Key('rule-variety'),
            initialValue: _variety,
            isExpanded: true,
            decoration: InputDecoration(labelText: l.varietyLabel),
            items: [
              for (final v in varietyItems)
                DropdownMenuItem(value: v, child: Text(v ?? l.allVarieties, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => _variety = v),
          ),
          const SizedBox(height: 20),
          // ---------------- where
          Text(l.ruleWhereLabel, style: t.titleMedium),
          RadioGroup<bool>(
            groupValue: _nearMe,
            onChanged: (v) {
              setState(() => _nearMe = v ?? true);
              revalidate();
            },
            child: Column(children: [
              RadioListTile<bool>(
                key: const Key('rule-where-mandi'),
                contentPadding: EdgeInsets.zero,
                value: false,
                title: Text(l.ruleOneMandi, style: const TextStyle(fontSize: 17)),
                subtitle: _mandiId == null ? null : Text(_mandiName ?? '#$_mandiId', style: const TextStyle(fontSize: 16)),
              ),
              if (!_nearMe)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(start: 40),
                    child: OutlinedButton.icon(
                      key: const Key('rule-pick-mandi'),
                      icon: const Icon(Icons.storefront),
                      label: Text(_mandiId == null ? l.ruleChooseMandi : l.ruleChangeMandi),
                      onPressed: _pickMandi,
                    ),
                  ),
                ),
              RadioListTile<bool>(
                key: const Key('rule-where-near'),
                contentPadding: EdgeInsets.zero,
                value: true,
                title: Text(l.ruleNearMe, style: const TextStyle(fontSize: 17)),
              ),
            ]),
          ),
          if (_nearMe)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 40),
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final km in kRuleRadiusChoices)
                  ChoiceChip(
                    key: Key('rule-km-$km'),
                    label: Text(l.distanceKm('$km'), style: const TextStyle(fontSize: 16)),
                    selected: _radiusKm == km,
                    onSelected: (_) => setState(() => _radiusKm = km),
                  ),
              ]),
            ),
          if (whereErr != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(whereErr, key: const Key('rule-where-error'), style: const TextStyle(fontSize: 15, color: Color(0xFFB71C1C))),
            ),
          const SizedBox(height: 20),
          // ---------------- when
          Text(l.ruleWhenLabel, style: t.titleMedium),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (ty, label) in [
              (RuleType.above, l.ruleTypeAbove),
              (RuleType.below, l.ruleTypeBelow),
              (RuleType.changePct, l.ruleTypeChange),
            ])
              ChoiceChip(
                key: Key('rule-type-${ty.name}'),
                label: Text(label, style: const TextStyle(fontSize: 16)),
                selected: _type == ty,
                onSelected: (_) {
                  setState(() {
                    if ((ty == RuleType.changePct) != (_type == RuleType.changePct)) {
                      _threshold.text = ty == RuleType.changePct
                          ? '5'
                          : (widget.args.price != null ? formatIndianPlain(widget.args.price!) : '');
                    }
                    _type = ty;
                  });
                  revalidate();
                },
              ),
          ]),
          const SizedBox(height: 14),
          TextField(
            key: const Key('rule-threshold'),
            controller: _threshold,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            style: const TextStyle(fontSize: 20),
            decoration: InputDecoration(
              labelText: pct ? l.rulePctField : l.rulePriceField,
              prefixText: pct ? null : '₹ ',
              suffixText: pct ? '%' : null,
              errorText: _errorText(l, {
                RuleFormError.thresholdMissing,
                RuleFormError.thresholdInvalid,
                RuleFormError.priceTooHigh,
                RuleFormError.pctRange,
              }),
              errorMaxLines: 2,
            ),
            onChanged: (_) => revalidate(),
          ),
          const SizedBox(height: 8),
          Text(pct ? l.ruleChangeHint : l.ruleAtThresholdNote, style: const TextStyle(fontSize: 15)),
          if (widget.args.price != null && !pct)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(l.ruleLatestPrice(formatRupees(widget.args.price!)),
                  key: const Key('rule-latest-price'), style: const TextStyle(fontSize: 15)),
            ),
          const SizedBox(height: 4),
          Text(l.ruleCheckedDaily, style: TextStyle(fontSize: 14, color: Colors.grey.shade800)),
          const SizedBox(height: 24),
          FilledButton.icon(
            key: const Key('rule-save'),
            icon: _saving
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.check),
            label: Text(l.ruleSave),
            onPressed: _saving ? null : _save,
          ),
          if (_existing != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('rule-delete'),
              style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFB71C1C)),
              icon: const Icon(Icons.delete_outline),
              label: Text(l.ruleDelete),
              onPressed: _delete,
            ),
          ],
        ],
      ),
    );
  }
}

/// 26500 -> "26500" (no grouping: easy to edit).
String formatIndianPlain(double v) => v.round().toString();
