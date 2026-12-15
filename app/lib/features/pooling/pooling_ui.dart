import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors.dart';
import '../../l10n/app_localizations.dart';
import 'pooling_logic.dart';
import 'pooling_models.dart';
import 'pooling_repository.dart';
import '../../core/districts.dart';

String fmtQ(double q) => q == q.roundToDouble() ? q.toInt().toString() : q.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');

String fmtRs(int rs) => NumberFormat.decimalPattern('en_IN').format(rs);

String fmtKm(double km) => km < 10 ? km.toStringAsFixed(1) : km.round().toString();

String fmtDay(BuildContext context, DateTime d) =>
    DateFormat.yMMMEd(Localizations.localeOf(context).toLanguageTag()).format(d);

String fmtWindow(int start, int end) => '${formatTime(start)}–${formatTime(end)}';

String vehicleLabel(AppLocalizations l, String v) => switch (v) {
      'tractor' => l.vehTractor,
      'auto' => l.vehAuto,
      'mini_truck' => l.vehMiniTruck,
      'lorry' => l.vehLorry,
      _ => l.vehOther,
    };

String tripFormErrorText(AppLocalizations l, TripFormError e) => switch (e) {
      TripFormError.quantityInvalid => l.errQuantity,
      TripFormError.capacityInvalid => l.errCapacity,
      TripFormError.capacityBelowQuantity => l.errCapacityBelow,
      TripFormError.windowOrder => l.errWindow,
      TripFormError.costInvalid => l.errCost,
      TripFormError.phoneInvalid => l.errPhone,
      TripFormError.mandiRequired => l.errMandi,
      TripFormError.villageRequired => l.villageRequired,
    };

String poolingErrorText(AppLocalizations l, Object e) {
  if (e is PoolingException) {
    return switch (e.code) {
      PoolingErrorCode.ownTrip => l.errOwnTrip,
      PoolingErrorCode.tripNotOpen => l.errTripNotOpen,
      PoolingErrorCode.overCapacity => l.errOverCapacity,
      PoolingErrorCode.notAllowed => l.errNotAllowed,
      PoolingErrorCode.tripClosed => l.errTripClosed,
      PoolingErrorCode.notFound => l.errNotFound,
    };
  }
  return friendlyError(l, e);
}

class StatusChip extends StatelessWidget {
  const StatusChip.trip(TripStatus s, {super.key})
      : _trip = s,
        _req = null;
  const StatusChip.request(RequestStatus s, {super.key})
      : _req = s,
        _trip = null;
  final TripStatus? _trip;
  final RequestStatus? _req;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (String text, Color color) = _trip != null
        ? switch (_trip) {
            TripStatus.open => (l.tripStatusOpen, Colors.green.shade700),
            TripStatus.full => (l.tripStatusFull, Colors.blue.shade700),
            TripStatus.completed => (l.tripStatusCompleted, Colors.grey.shade700),
            TripStatus.cancelled => (l.tripStatusCancelled, Colors.red.shade700),
          }
        : switch (_req!) {
            RequestStatus.pending => (l.reqStatusPending, Colors.orange.shade800),
            RequestStatus.accepted => (l.reqStatusAccepted, Colors.green.shade700),
            RequestStatus.rejected => (l.reqStatusRejected, Colors.red.shade700),
            RequestStatus.cancelled => (l.reqStatusCancelled, Colors.grey.shade700),
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color, width: 1.5),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text, style: TextStyle(color: color, fontSize: 15, fontWeight: FontWeight.w700)),
    );
  }
}

/// Friendly full-width message with an icon and an optional action.
class InfoState extends StatelessWidget {
  const InfoState({super.key, required this.icon, required this.text, this.action, this.onAction});
  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
        child: Column(
          children: [
            Icon(icon, size: 48, color: Colors.grey.shade600),
            const SizedBox(height: 8),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17)),
            if (action != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(onPressed: onAction, child: Text(action!)),
            ],
          ],
        ),
      );
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return InfoState(
        icon: Icons.cloud_off, text: poolingErrorText(l, error), action: l.retry, onAction: onRetry);
  }
}

/// Bottom-sheet mandi picker with search; list order is kept (nearest first).
Future<Mandi?> pickMandi(BuildContext context, List<Mandi> sorted, {double? lat, double? lng}) {
  return showModalBottomSheet<Mandi>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _MandiSheet(sorted: sorted, lat: lat, lng: lng),
  );
}

class _MandiSheet extends StatefulWidget {
  const _MandiSheet({required this.sorted, this.lat, this.lng});
  final List<Mandi> sorted;
  final double? lat, lng;
  @override
  State<_MandiSheet> createState() => _MandiSheetState();
}

class _MandiSheetState extends State<_MandiSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final q = _q.trim().toLowerCase();
    final items = q.isEmpty
        ? widget.sorted
        : widget.sorted
            .where((m) => m.name.toLowerCase().contains(q) || m.district.toLowerCase().contains(q))
            .toList();
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.85,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                key: const Key('mandi-search'),
                autofocus: false,
                style: const TextStyle(fontSize: 20),
                decoration: InputDecoration(prefixIcon: const Icon(Icons.search), labelText: l.searchMandi),
                onChanged: (v) => setState(() => _q = v),
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? InfoState(icon: Icons.search_off, text: l.noMandis)
                  : ListView.separated(
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final m = items[i];
                        final km = (widget.lat == null || widget.lng == null || m.lat == null || m.lng == null)
                            ? null
                            : haversineKm(widget.lat!, widget.lng!, m.lat!, m.lng!);
                        return ListTile(
                          minTileHeight: 60,
                          title: Text(m.name, style: const TextStyle(fontSize: 19)),
                          subtitle: Text('${shownDistrict(context, m.district)}, ${m.state}'),
                          trailing: km == null ? null : Text(l.distanceKm(fmtKm(km))),
                          onTap: () => Navigator.of(context).pop(m),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Big date/time selector row.
class PickerTile extends StatelessWidget {
  const PickerTile({super.key, required this.label, required this.value, required this.icon, required this.onTap});
  final String label, value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
        child: Row(
          children: [
            Icon(icon, size: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                  Text(value, style: const TextStyle(fontSize: 19)),
                ],
              ),
            ),
          ],
        ),
      );
}

Future<int?> pickTime(BuildContext context, int minutes) async {
  final t = await showTimePicker(
      context: context, initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60));
  return t == null ? null : t.hour * 60 + t.minute;
}
