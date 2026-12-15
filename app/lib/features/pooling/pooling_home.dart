import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/crops.dart';
import '../../l10n/app_localizations.dart';
import 'pooling_models.dart';
import 'pooling_providers.dart';
import 'pooling_ui.dart';

class PoolingHome extends ConsumerWidget {
  const PoolingHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final ov = ref.watch(poolingOverviewProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.poolTitle)),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(poolingOverviewProvider.future),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FilledButton.icon(
              key: const Key('post-trip'),
              onPressed: () => context.push('/pooling/post'),
              icon: const Icon(Icons.local_shipping, size: 28),
              label: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(l.poolPostTrip, textAlign: TextAlign.center),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('find-trip'),
              onPressed: () => context.push('/pooling/find'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(64)),
              icon: const Icon(Icons.search, size: 28),
              label: Text(l.poolFindTrip, style: const TextStyle(fontSize: 19)),
            ),
            const SizedBox(height: 24),
            ...ov.when(
              loading: () => [const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))],
              error: (e, _) => [ErrorState(error: e, onRetry: () => ref.invalidate(poolingOverviewProvider))],
              data: (o) => [
                Text(l.poolMyTrips, style: t.titleLarge),
                const SizedBox(height: 8),
                if (o.myTrips.isEmpty) InfoState(icon: Icons.local_shipping_outlined, text: l.poolNoTrips),
                for (final trip in o.myTrips)
                  _TripCard(trip: trip, pending: o.pendingByTrip[trip.id] ?? 0),
                const SizedBox(height: 20),
                Text(l.poolMyRequests, style: t.titleLarge),
                const SizedBox(height: 8),
                if (o.myRequests.isEmpty) InfoState(icon: Icons.handshake_outlined, text: l.poolNoRequests),
                for (final r in o.myRequests)
                  if (r.trip != null) _TripCard(trip: r.trip!, request: r),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TripCard extends StatelessWidget {
  const _TripCard({required this.trip, this.pending = 0, this.request});
  final Trip trip;
  final int pending;
  final TripRequest? request;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        key: Key('trip-card-${trip.id}'),
        onTap: () => context.push('/pooling/trip/${trip.id}'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('${trip.pickupVillage} → ${trip.mandiName}',
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
                  ),
                  request == null ? StatusChip.trip(trip.status) : StatusChip.request(request!.status),
                ],
              ),
              const SizedBox(height: 6),
              Text('${fmtDay(context, trip.travelDate)} · ${fmtWindow(trip.windowStart, trip.windowEnd)}',
                  style: const TextStyle(fontSize: 16)),
              Text(
                '${cropLabel(l, trip.crop)} · '
                '${l.quintals(fmtQ(request?.quantityQ ?? trip.quantityQ))} · '
                '${vehicleLabel(l, trip.vehicleType)}',
                style: const TextStyle(fontSize: 16),
              ),
              if (pending > 0) ...[
                const SizedBox(height: 6),
                Text(l.poolPendingCount(pending),
                    style: TextStyle(fontSize: 16, color: Colors.orange.shade900, fontWeight: FontWeight.w700)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
