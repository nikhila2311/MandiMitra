import 'dart:async';

import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/crops.dart';
import '../../core/router.dart';
import '../../l10n/app_localizations.dart';
import '../auth/session.dart';
import '../compare/compare_providers.dart';
import '../pooling/pooling_ui.dart' show fmtQ;
import '../prices/price_logic.dart' show formatRupees;
import '../prices/price_providers.dart';
import '../sales/check_offer_screen.dart' show CheckOfferArgs;
import '../sales/sales_widgets.dart' show PickedMandi;
import 'voice_answer.dart';
import 'voice_controller.dart';
import 'voice_models.dart';

/// Floating mic on Home, Compare and Mandis.
class VoiceMicButton extends StatelessWidget {
  const VoiceMicButton({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return FloatingActionButton(
      key: const Key('voice-mic'),
      heroTag: null,
      tooltip: l.vaTitle,
      onPressed: () => showVoiceSheet(context),
      child: const Icon(Icons.mic, size: 32),
    );
  }
}

Future<void> showVoiceSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const VoiceSheet(),
    );

String intentLabel(AppLocalizations l, VoiceIntent i) => switch (i) {
      VoiceIntent.whereToSell => l.vaIntentWhere,
      VoiceIntent.priceAtMandi => l.vaIntentPrice,
      VoiceIntent.checkOffer => l.vaIntentOffer,
      VoiceIntent.sellOrWait => l.vaIntentWait,
      VoiceIntent.myDues => l.vaIntentDues,
      VoiceIntent.openScreen => l.vaIntentOpen,
      VoiceIntent.help => l.vaIntentHelp,
      VoiceIntent.unknown => l.vaIntentUnknown,
    };

const _cropIntents = {
  VoiceIntent.whereToSell, VoiceIntent.priceAtMandi, VoiceIntent.checkOffer, VoiceIntent.sellOrWait,
};

/// "Open details": closes the sheet and opens the exact screen, prefilled.
Future<void> openVoiceTarget(BuildContext context, WidgetRef ref, VoiceTarget t) async {
  final router = GoRouter.of(context);
  final nav = Navigator.of(context);
  // provider writes first: the sheet's ref is gone once it closes
  switch (t) {
    case CompareTarget(:final crop, :final variety, :final quantityQ):
      ref.read(selectedCropProvider.notifier).set(crop);
      if (variety != null && ref.read(rememberedVarietyProvider(crop)) != variety) {
        unawaited(ref.read(sessionProvider.notifier).setCropVariety(crop, variety));
      }
      if (quantityQ != null) unawaited(ref.read(compareQuantityProvider.notifier).set(fmtQ(quantityQ)));
    case MandiTarget(:final crop):
      ref.read(selectedCropProvider.notifier).set(crop);
    case CheckOfferTarget():
    case ScreenTarget():
      break;
  }
  nav.pop();
  switch (t) {
    case CompareTarget():
      router.go(Routes.compare);
    case MandiTarget(:final mandiId, :final crop, :final variety, :final forecast):
      router.go(Uri(path: '${Routes.mandis}/mandi/$mandiId', queryParameters: {
        'crop': crop,
        'variety': ?variety,
        if (forecast) 'forecast': '1',
      }).toString());
    case CheckOfferTarget(:final crop, :final variety, :final mandi, :final quantityQ, :final offer):
      router.push(Routes.checkOffer,
          extra: CheckOfferArgs(
            crop: crop,
            variety: variety,
            mandi: mandi == null ? null : PickedMandi(mandi.id, mandi.name, district: mandi.district),
            quantityQ: quantityQ,
            offer: offer,
          ));
    case ScreenTarget(:final screen):
      switch (screen) {
        case VoiceScreen.home:
          router.go(Routes.home);
        case VoiceScreen.compare:
          router.go(Routes.compare);
        case VoiceScreen.mandis:
          router.go(Routes.mandis);
        case VoiceScreen.pooling:
          router.go(Routes.pooling);
        case VoiceScreen.sales:
          router.go(Routes.sales);
        case VoiceScreen.checkOffer:
          router.push(Routes.checkOffer);
        case VoiceScreen.alerts:
          router.push(Routes.alerts);
        case VoiceScreen.settings:
          router.push(Routes.settings);
      }
  }
}

class VoiceSheet extends ConsumerStatefulWidget {
  const VoiceSheet({super.key});

  @override
  ConsumerState<VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends ConsumerState<VoiceSheet> with WidgetsBindingObserver {
  final _text = TextEditingController();
  bool _typing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _text.dispose();
    super.dispose();
  }

  // back from the phone's text-to-speech settings: is the Telugu voice there now?
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) unawaited(_c.recheckTts());
  }

  VoiceController get _c => ref.read(voiceControllerProvider.notifier);

  void _send() {
    final t = _text.text;
    if (t.trim().isEmpty) return;
    _text.clear();
    FocusScope.of(context).unfocus();
    unawaited(_c.submit(t));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(voiceControllerProvider);
    final offline = ref.watch(sessionProvider.select((x) => x.offline));

    ref.listen(voiceControllerProvider, (prev, next) {
      final a = next.answer;
      if (a != null && a.navigateNow && a.target != null && prev?.answer != a) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(openVoiceTarget(context, ref, a.target!));
        });
      }
      // a problem where speaking can't help: open the text box
      if (next.problem != null && prev?.problem != next.problem) setState(() => _typing = true);
    });

    final typingOpen = _typing || offline || (s.answer?.isQuestion ?? false) && s.phase == VoicePhase.answered;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        key: const Key('voice-sheet'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const Icon(Icons.record_voice_over, size: 28),
              const SizedBox(width: 8),
              Expanded(child: Text(l.vaTitle, style: Theme.of(context).textTheme.titleLarge)),
              IconButton(
                key: const Key('va-close'),
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ]),
            const SizedBox(height: 4),
            Row(children: [
              Flexible(child: Text(l.vaSpeechLanguage, style: const TextStyle(fontSize: 14))),
              const SizedBox(width: 8),
              SegmentedButton<String>(
                key: const Key('va-stt-lang'),
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'te', label: Text('తెలుగు', key: Key('va-stt-te'))),
                  ButtonSegment(value: 'en', label: Text('English', key: Key('va-stt-en'))),
                ],
                selected: {s.sttLang},
                onSelectionChanged: (v) => _c.setSttLang(v.first),
              ),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              Flexible(child: Text(l.vaAnswerIn, style: const TextStyle(fontSize: 14))),
              const SizedBox(width: 8),
              SegmentedButton<String>(
                key: const Key('va-answer-lang'),
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                      value: 'auto',
                      tooltip: l.vaAnswerAuto,
                      icon: const Icon(Icons.auto_mode, key: Key('va-answer-auto'), semanticLabel: null)),
                  const ButtonSegment(value: 'te', label: Text('తెలుగు', key: Key('va-answer-te'))),
                  const ButtonSegment(value: 'en', label: Text('English', key: Key('va-answer-en'))),
                ],
                selected: {s.answerPref ?? 'auto'},
                onSelectionChanged: (v) => unawaited(_c.setAnswerPref(v.first == 'auto' ? null : v.first)),
              ),
            ]),
            if (offline)
              _Note(key: const Key('va-offline-speech'), icon: Icons.cloud_off, text: l.vaOfflineSpeech),
            const SizedBox(height: 12),
            _MicArea(state: s),
            if (s.heard.isNotEmpty && s.phase != VoicePhase.idle) ...[
              const SizedBox(height: 12),
              Text(l.vaHeard, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              Text('“${s.heard}”', key: const Key('va-heard'), style: const TextStyle(fontSize: 18)),
            ],
            if (s.phase == VoicePhase.thinking)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3)),
                  const SizedBox(width: 12),
                  Flexible(child: Text(l.vaThinking, key: const Key('va-thinking'), style: const TextStyle(fontSize: 16))),
                ]),
              ),
            if (s.phase == VoicePhase.error && s.problem != null) _ProblemNote(problem: s.problem!),
            if (s.answer != null && s.phase == VoicePhase.answered) ...[
              if (s.answer!.query.intent != VoiceIntent.unknown) ...[
                const SizedBox(height: 12),
                Text('${l.vaUnderstood} · ${l.vaEditHint}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                _Chips(query: s.answer!.query),
              ],
              const SizedBox(height: 12),
              _AnswerCard(state: s, onOpen: (t) => openVoiceTarget(context, ref, t)),
              if (s.ttsMissing) ...[
                _Note(key: const Key('va-tts-hint'), icon: Icons.volume_off, text: l.vaTtsMissing),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    key: const Key('va-tts-settings'),
                    icon: const Icon(Icons.settings_voice),
                    label: Text(l.vaTtsOpenSettings, style: const TextStyle(fontSize: 16)),
                    onPressed: () => unawaited(_c.openTtsSettings()),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 12),
            if (!typingOpen)
              Align(
                child: TextButton.icon(
                  key: const Key('va-type-instead'),
                  icon: const Icon(Icons.keyboard),
                  label: Text(l.vaTypeInstead, style: const TextStyle(fontSize: 16)),
                  onPressed: () => setState(() => _typing = true),
                ),
              )
            else
              Row(children: [
                Expanded(
                  child: TextField(
                    key: const Key('va-type-field'),
                    controller: _text,
                    maxLength: 300,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: InputDecoration(
                      hintText: s.answer?.isQuestion ?? false ? s.answer!.text : l.vaTypeHint,
                      border: const OutlineInputBorder(),
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  key: const Key('va-type-send'),
                  tooltip: l.vaSend,
                  iconSize: 28,
                  icon: const Icon(Icons.send),
                  onPressed: s.phase == VoicePhase.thinking ? null : _send,
                ),
              ]),
          ],
        ),
      ),
    );
  }
}

class _MicArea extends ConsumerWidget {
  const _MicArea({required this.state});
  final VoiceState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = ref.read(voiceControllerProvider.notifier);
    final listening = state.phase == VoicePhase.listening;
    final cs = Theme.of(context).colorScheme;
    return Column(children: [
      SizedBox(
        width: 88,
        height: 88,
        child: FilledButton(
          key: Key(listening ? 'va-mic-stop' : 'va-mic'),
          style: FilledButton.styleFrom(
            shape: const CircleBorder(),
            padding: EdgeInsets.zero,
            backgroundColor: listening ? cs.error : cs.primary,
          ),
          onPressed: state.phase == VoicePhase.thinking
              ? null
              : () => listening ? c.stopListening() : c.startListening(),
          child: Icon(listening ? Icons.stop : Icons.mic, size: 44),
        ),
      ),
      const SizedBox(height: 8),
      if (listening)
        Text(l.vaListening, key: const Key('va-listening'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600))
      else if (state.phase == VoicePhase.idle) ...[
        Text(l.vaTapMic, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)),
        const SizedBox(height: 4),
        Text(l.vaExample, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: Colors.grey.shade800)),
        const SizedBox(height: 6),
        Text(l.vaMicExplain,
            key: const Key('va-mic-explain'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
      ] else if (state.answer?.isQuestion ?? false)
        Text(l.vaAskAgainButton, style: const TextStyle(fontSize: 15)),
    ]);
  }
}

class _Note extends StatelessWidget {
  const _Note({super.key, required this.icon, required this.text, this.color});
  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: color ?? Colors.amber.shade100, borderRadius: BorderRadius.circular(8)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 22),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 15))),
        ]),
      );
}

class _ProblemNote extends StatelessWidget {
  const _ProblemNote({required this.problem});
  final VoiceProblem problem;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (icon, text) = switch (problem) {
      VoiceProblem.micDenied => (Icons.mic_off, l.vaMicDenied),
      VoiceProblem.sttUnavailable => (Icons.mic_off, l.vaSttUnavailable),
      VoiceProblem.noSpeech => (Icons.hearing_disabled, l.vaNoSpeech),
      VoiceProblem.offlineSpeech => (Icons.cloud_off, l.vaOfflineSpeech),
      VoiceProblem.failed => (Icons.error_outline, l.vaError),
    };
    return _Note(key: Key('va-problem-${problem.name}'), icon: icon, text: text, color: Colors.red.shade50);
  }
}

class _Chips extends ConsumerWidget {
  const _Chips({required this.query});
  final VoiceQuery query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = ref.read(voiceControllerProvider.notifier);
    final q = query;
    final i = q.intent;

    Future<void> pickIntent() async {
      final v = await _pick<VoiceIntent>(context, l.vaUnderstood,
          VoiceIntent.values.where((x) => x != VoiceIntent.unknown && x != VoiceIntent.openScreen).toList(),
          (x) => intentLabel(l, x));
      if (v != null) unawaited(c.edit(q.copyWith(intent: v)));
    }

    Future<void> pickCrop() async {
      final v = await _pick<String>(context, l.vaAskCrop, kCrops, (x) => cropLabel(l, x));
      if (v != null) unawaited(c.edit(q.copyWith(crop: v, clearVariety: true)));
    }

    Future<void> editQty() async {
      final v = await _number(context, l.vaEditQuantity, q.quantityQ, decimals: true);
      if (v != null && v > 0 && v <= 9999) unawaited(c.edit(q.copyWith(quantityQ: v)));
    }

    Future<void> editOffer() async {
      final v = await _number(context, l.vaEditOffer, q.offerPrice);
      if (v != null && v >= 100 && v <= 200000) unawaited(c.edit(q.copyWith(offerPrice: v)));
    }

    Future<void> editMandi() async {
      final v = await _textInput(context, l.vaEditMandi, q.mandi ?? '');
      if (v != null) unawaited(c.edit(v.isEmpty ? q.copyWith(clearMandi: true) : q.copyWith(mandi: v)));
    }

    ActionChip chip(String key, String label, VoidCallback onTap, {bool missing = false}) => ActionChip(
          key: Key(key),
          avatar: Icon(missing ? Icons.add : Icons.edit, size: 18),
          label: Text(label, style: const TextStyle(fontSize: 16)),
          onPressed: onTap,
        );

    return Wrap(spacing: 8, runSpacing: 6, children: [
      chip('va-chip-intent', intentLabel(l, i), pickIntent),
      if (_cropIntents.contains(i))
        chip('va-chip-crop', q.crop == null ? l.vaAskCrop : cropLabel(l, q.crop!), pickCrop, missing: q.crop == null),
      if (q.variety != null && _cropIntents.contains(i)) Chip(key: const Key('va-chip-variety'), label: Text(q.variety!)),
      if (i == VoiceIntent.whereToSell || i == VoiceIntent.checkOffer)
        chip('va-chip-qty', q.quantityQ == null ? l.vaEditQuantity : l.vaChipQty(fmtQ(q.quantityQ!)), editQty,
            missing: q.quantityQ == null),
      if (i == VoiceIntent.checkOffer)
        chip('va-chip-offer', q.offerPrice == null ? l.vaEditOffer : l.vaChipOffer(formatRupees(q.offerPrice!.round())),
            editOffer,
            missing: q.offerPrice == null),
      if (i == VoiceIntent.priceAtMandi || i == VoiceIntent.checkOffer || i == VoiceIntent.sellOrWait ||
          (i == VoiceIntent.whereToSell && q.mandi != null))
        chip('va-chip-mandi', q.mandi ?? l.vaEditMandi, editMandi, missing: q.mandi == null),
      if (i == VoiceIntent.sellOrWait && q.horizonDays != null)
        Chip(key: const Key('va-chip-days'), label: Text(l.vaChipDays(q.horizonDays!))),
    ]);
  }
}

class _AnswerCard extends ConsumerWidget {
  const _AnswerCard({required this.state, required this.onOpen});
  final VoiceState state;
  final void Function(VoiceTarget) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final a = state.answer!;
    final c = ref.read(voiceControllerProvider.notifier);
    return Card(
      key: Key(a.isQuestion ? 'va-question' : 'va-answer'),
      color: a.isQuestion ? const Color(0xFFFFF8E1) : const Color(0xFFE8F5E9),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(a.text,
              key: const Key('va-answer-text'),
              style: TextStyle(fontSize: 19, fontWeight: a.isQuestion ? FontWeight.w700 : FontWeight.w500)),
          if (a.offline)
            _Note(key: const Key('va-offline-data'), icon: Icons.cloud_off, text: l.vaOfflineData),
          if (a.disclaimer != null) ...[
            const SizedBox(height: 8),
            Text(a.disclaimer!, key: const Key('va-disclaimer'), style: TextStyle(fontSize: 14, color: Colors.grey.shade800)),
          ],
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (a.target != null && !a.isQuestion)
              FilledButton.icon(
                key: const Key('va-open-details'),
                icon: const Icon(Icons.open_in_new),
                label: Text(l.vaOpenDetails, style: const TextStyle(fontSize: 16)),
                onPressed: () => onOpen(a.target!),
              ),
            if (state.speaking)
              OutlinedButton.icon(
                key: const Key('va-stop'),
                icon: const Icon(Icons.stop),
                label: Text(l.vaStop),
                onPressed: c.stopSpeaking,
              )
            else if (!state.ttsMissing)
              OutlinedButton.icon(
                key: const Key('va-replay'),
                icon: const Icon(Icons.replay),
                label: Text(l.vaReplay),
                onPressed: c.speak,
              ),
          ]),
        ]),
      ),
    );
  }
}

Future<T?> _pick<T>(BuildContext context, String title, List<T> items, String Function(T) label) =>
    showDialog<T>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(title),
        children: [
          for (final x in items)
            SimpleDialogOption(
              key: Key('va-pick-$x'),
              onPressed: () => Navigator.of(ctx).pop(x),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(label(x), style: const TextStyle(fontSize: 18)),
              ),
            ),
        ],
      ),
    );

Future<double?> _number(BuildContext context, String title, double? initial, {bool decimals = false}) async {
  final s = await _textInput(context, title, initial == null ? '' : fmtQ(initial), number: true, decimals: decimals);
  return s == null ? null : double.tryParse(s.replaceAll(',', ''));
}

Future<String?> _textInput(BuildContext context, String title, String initial,
    {bool number = false, bool decimals = false}) {
  final l = AppLocalizations.of(context);
  final ctl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        key: const Key('va-edit-field'),
        controller: ctl,
        autofocus: true,
        keyboardType: number ? TextInputType.numberWithOptions(decimal: decimals) : TextInputType.text,
        inputFormatters: number ? [FilteringTextInputFormatter.allow(RegExp(decimals ? r'[0-9.,]' : r'[0-9,]'))] : null,
        maxLength: number ? 8 : 60,
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(l.vaCancel)),
        FilledButton(
          key: const Key('va-edit-ok'),
          onPressed: () => Navigator.of(ctx).pop(ctl.text.trim()),
          child: Text(l.vaOk),
        ),
      ],
    ),
  );
}
