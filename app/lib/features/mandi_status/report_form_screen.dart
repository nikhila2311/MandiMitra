import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'status_logic.dart';
import 'status_models.dart';
import 'status_providers.dart';

/// "Report how it is now": big chips and steppers; GPS is checked when sending.
/// Pops `true` once the report is saved.
class ReportFormScreen extends ConsumerStatefulWidget {
  const ReportFormScreen({super.key, required this.mandiId, required this.mandiName});
  final int mandiId;
  final String mandiName;

  @override
  ConsumerState<ReportFormScreen> createState() => _ReportFormScreenState();
}

class _ReportFormScreenState extends ConsumerState<ReportFormScreen> {
  var _d = const ReportDraft();
  final _note = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l = AppLocalizations.of(context);
    final d = _d.copyWith(note: _note.text);
    switch (validateDraft(d)) {
      case DraftProblem.needCrowd:
        return setState(() => _error = l.reportNeedCrowd);
      case DraftProblem.noteTooLong:
        return setState(() => _error = l.reportNoteTooLong);
      case null:
        break;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(statusActionsProvider).submitReport(widget.mandiId, d);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = statusErrorText(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.reportFormTitle)),
      body: ListView(
        key: const Key('report-form'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(widget.mandiName, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(l.reportOnlyAtMandi, style: const TextStyle(fontSize: 15)),
          _label(l.reportCrowdQ),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in CrowdLevel.values)
              ChoiceChip(
                key: Key('crowd-${c.db}'),
                avatar: Icon(crowdStyle(c).icon, size: 20),
                label: Text(crowdChoiceText(l, c), style: const TextStyle(fontSize: 17)),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                selected: _d.crowd == c,
                onSelected: (_) => setState(() => _d = _d.copyWith(crowd: c)),
              ),
          ]),
          _label(l.reportWaitQ),
          _Stepper(
            id: 'wait',
            text: _d.unloadWaitMin == null ? l.notSure : formatWait(l, _d.unloadWaitMin!),
            onMinus: _d.unloadWaitMin == null
                ? null
                : () => setState(() => _d = _d.copyWith(unloadWaitMin: () => stepDown(_d.unloadWaitMin, kWaitStep))),
            onPlus: (_d.unloadWaitMin ?? 0) >= kWaitMax
                ? null
                : () => setState(
                    () => _d = _d.copyWith(unloadWaitMin: () => stepUp(_d.unloadWaitMin, kWaitStep, kWaitMax))),
          ),
          _label(l.reportVehiclesQ),
          _Stepper(
            id: 'vehicles',
            text: _d.vehiclesWaiting == null ? l.notSure : '${_d.vehiclesWaiting}',
            onMinus: _d.vehiclesWaiting == null
                ? null
                : () => setState(
                    () => _d = _d.copyWith(vehiclesWaiting: () => stepDown(_d.vehiclesWaiting, kVehiclesStep))),
            onPlus: (_d.vehiclesWaiting ?? 0) >= kVehiclesMax
                ? null
                : () => setState(() => _d =
                    _d.copyWith(vehiclesWaiting: () => stepUp(_d.vehiclesWaiting, kVehiclesStep, kVehiclesMax))),
          ),
          _label(l.reportBuyersQ),
          _Stepper(
            id: 'buyers',
            text: _d.buyersActive == null ? l.notSure : '${_d.buyersActive}',
            onMinus: _d.buyersActive == null
                ? null
                : () => setState(() => _d = _d.copyWith(buyersActive: () => stepDown(_d.buyersActive, kBuyersStep))),
            onPlus: (_d.buyersActive ?? 0) >= kBuyersMax
                ? null
                : () => setState(
                    () => _d = _d.copyWith(buyersActive: () => stepUp(_d.buyersActive, kBuyersStep, kBuyersMax))),
          ),
          _label(l.reportOpenQ),
          Wrap(spacing: 8, children: [
            ChoiceChip(
              key: const Key('open-yes'),
              label: Text(l.reportOpenYes, style: const TextStyle(fontSize: 17)),
              padding: const EdgeInsets.all(8),
              selected: _d.marketOpen,
              onSelected: (_) => setState(() => _d = _d.copyWith(marketOpen: true)),
            ),
            ChoiceChip(
              key: const Key('open-no'),
              label: Text(l.reportOpenNo, style: const TextStyle(fontSize: 17)),
              padding: const EdgeInsets.all(8),
              selected: !_d.marketOpen,
              onSelected: (_) => setState(() => _d = _d.copyWith(marketOpen: false)),
            ),
          ]),
          const SizedBox(height: 18),
          TextField(
            key: const Key('report-note'),
            controller: _note,
            maxLength: kNoteMax,
            decoration: InputDecoration(labelText: l.reportNoteLabel, hintText: l.reportNoteHint),
          ),
          Text(l.reportPrivacy, style: const TextStyle(fontSize: 14, color: Color(0xFF424242))),
          if (_error != null)
            Container(
              key: const Key('report-error'),
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFFFEBEE), borderRadius: BorderRadius.circular(8)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.error_outline, color: Color(0xFFB71C1C)),
                const SizedBox(width: 8),
                Expanded(child: Text(_error!, style: const TextStyle(fontSize: 16, color: Color(0xFFB71C1C)))),
              ]),
            ),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('report-send'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            onPressed: _busy ? null : _send,
            icon: _busy
                ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send),
            label: Text(_busy ? l.reportCheckingLocation : l.reportSend, textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}

/// [−]  value  [+] with large buttons.
class _Stepper extends StatelessWidget {
  const _Stepper({required this.id, required this.text, required this.onMinus, required this.onPlus});
  final String id, text;
  final VoidCallback? onMinus, onPlus;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final style = IconButton.styleFrom(minimumSize: const Size(56, 56), side: const BorderSide(color: Color(0xFF757575)));
    return Row(children: [
      IconButton(key: Key('$id-minus'), tooltip: l.a11yDecrease, style: style, onPressed: onMinus, icon: const Icon(Icons.remove, size: 28)),
      Expanded(
        child: Text(text,
            key: Key('$id-value'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
      ),
      IconButton(key: Key('$id-plus'), tooltip: l.a11yIncrease, style: style, onPressed: onPlus, icon: const Icon(Icons.add, size: 28)),
    ]);
  }
}
