import 'dart:async';

import 'package:flutter/material.dart';
import 'package:waygo/l10n/localizations.dart';

import '../widgets/availability_alert_confirmation.dart';
import '../../data/repositories/api_availability_alerts.dart';
import '../../domain/models/map_place.dart';
import '../../domain/models/availability_alert.dart';

enum AvailabilityAlertStatus { waiting, available }

class AvailabilityAlert {
  const AvailabilityAlert({
    required this.station,
    this.status = AvailabilityAlertStatus.waiting,
  }) : reference = null;
  final MapPlace? station;
  final PendingAvailabilityAlert? reference;
  const AvailabilityAlert.pending(
    PendingAvailabilityAlert alert, {
    this.status = AvailabilityAlertStatus.waiting,
  }) : reference = alert,
       station = null;
  final AvailabilityAlertStatus status;
}

typedef AvailabilityAlertsLoader = Future<List<AvailabilityAlert>> Function();

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    super.key,
    required this.onViewStation,
    this.loadAlerts,
    this.onViewReference,
    this.onDirectionsReference,
    this.onDeleteAlert,
  });

  final FutureOr<void> Function(MapPlace) onViewStation;
  final Future<void> Function(PendingAvailabilityAlert)? onViewReference;
  final Future<void> Function(PendingAvailabilityAlert)? onDirectionsReference;
  final AvailabilityAlertsLoader? loadAlerts;
  final Future<void> Function(PendingAvailabilityAlert)? onDeleteAlert;
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen>
    with WidgetsBindingObserver {
  Future<List<AvailabilityAlert>>? _query;
  final Set<int> _removedIds = {};
  bool _confirmingRemoval = false;

  Future<void> _removeAlert(
    PendingAvailabilityAlert alert, {
    required bool received,
  }) async {
    if (_confirmingRemoval) return;
    _confirmingRemoval = true;
    try {
      if (received) {
        await widget.onDeleteAlert!(alert);
        if (mounted) setState(() => _removedIds.add(alert.id));
        return;
      }
      final removed = await confirmAvailabilityAlertRemoval(
        context,
        stationName: alert.pointName,
        deactivateAlert: () => widget.onDeleteAlert!(alert),
      );
      if (mounted && removed == true) {
        setState(() => _removedIds.add(alert.id));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.alertDeleteError)),
        );
      }
    } finally {
      _confirmingRemoval = false;
    }
  }

  Future<List<AvailabilityAlert>>? _load() =>
      widget.loadAlerts == null ? null : Future.sync(widget.loadAlerts!);
  @override
  void initState() {
    super.initState();
    _query = _load();
    WidgetsBinding.instance.addObserver(this);
    AvailabilityAlertEvents.instance.addListener(_retry);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AvailabilityAlertEvents.instance.removeListener(_retry);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _retry();
  }

  void _retry() {
    setState(() {
      _query = _load();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF7F9F6),
    appBar: AppBar(
      title: Text(context.l10n.notifications),
      backgroundColor: const Color(0xFFF7F9F6),
      foregroundColor: const Color(0xFF2B4E3E),
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          context.l10n.availabilityAlerts,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Color(0xFF2B4E3E),
          ),
        ),
        const SizedBox(height: 8),
        Text(context.l10n.subscribedStations),
        const SizedBox(height: 20),
        if (_query == null)
          Text(context.l10n.alertsComingSoon)
        else
          FutureBuilder<List<AvailabilityAlert>>(
            future: _query,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Column(
                  children: [
                    Text(
                      snapshot.error is AvailabilityAlertException
                          ? context.localizedMessage(
                              (snapshot.error as AvailabilityAlertException)
                                  .message,
                            )!
                          : context.l10n.alertsLoadError,
                    ),
                    TextButton(
                      onPressed: _retry,
                      child: Text(context.l10n.retry),
                    ),
                  ],
                );
              }
              final alerts = (snapshot.data ?? [])
                  .where((alert) => !_removedIds.contains(alert.reference?.id))
                  .toList();
              if (alerts.isEmpty) {
                return Padding(
                  padding: EdgeInsets.symmetric(vertical: 64),
                  child: Column(
                    children: [
                      Icon(
                        Icons.notifications_none,
                        size: 60,
                        color: Color(0xFF6BA747),
                      ),
                      SizedBox(height: 16),
                      Text(
                        context.l10n.noAlerts,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFF2B4E3E),
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                        ),
                      ),
                    ],
                  ),
                );
              }
              return Column(
                children: [
                  for (final alert in alerts)
                    Card(
                      color: Colors.white,
                      margin: const EdgeInsets.only(bottom: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: const BorderSide(color: Color(0xFFBCD8AA)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: const Color(0xFFEAF4E8),
                                  child: Icon(
                                    alert.reference?.kind == 'charging'
                                        ? Icons.ev_station_outlined
                                        : Icons.pedal_bike,
                                    color: const Color(0xFF2B4E3E),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        alert.station?.name ??
                                            alert.reference!.pointName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF2B4E3E),
                                        ),
                                      ),
                                      if (alert.station?.address
                                              ?.trim()
                                              .isNotEmpty ==
                                          true)
                                        Text(alert.station!.address!),
                                    ],
                                  ),
                                ),
                                if (alert.reference != null &&
                                    widget.onDeleteAlert != null)
                                  IconButton(
                                    tooltip: alert.status ==
                                            AvailabilityAlertStatus.waiting
                                        ? context.l10n.disableAlert
                                        : context.l10n.deleteAlert,
                                    icon: Icon(
                                      alert.status ==
                                              AvailabilityAlertStatus.waiting
                                          ? Icons.notifications_active_outlined
                                          : Icons.delete_outline,
                                      size: 20,
                                    ),
                                    onPressed: () => _removeAlert(
                                      alert.reference!,
                                      received: alert.status ==
                                          AvailabilityAlertStatus.available,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: alert.status ==
                                        AvailabilityAlertStatus.waiting
                                    ? const Color(0xFFEAF4E8)
                                    : const Color(0xFFFFF3CD),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                alert.status == AvailabilityAlertStatus.waiting
                                    ? (alert.reference?.kind == 'charging'
                                          ? context.l10n.waitingForAvailability
                                          : context.l10n.waitingForBikes)
                                    : context.l10n.receivedAlert,
                                style: TextStyle(
                                  color: alert.status ==
                                          AvailabilityAlertStatus.waiting
                                      ? const Color(0xFF2B4E3E)
                                      : const Color(0xFF7A5A00),
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const Divider(height: 22, color: Color(0xFFE9EDE7)),
                            Row(
                              children: [
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: TextButton(
                                        onPressed: () async {
                                          if (alert.station != null) {
                                            await widget.onViewStation(
                                              alert.station!,
                                            );
                                          } else {
                                            await widget.onViewReference?.call(
                                              alert.reference!,
                                            );
                                          }
                                          if (mounted) _retry();
                                        },
                                        child: Text(
                                          context.l10n.viewDetailsLink,
                                          maxLines: 1,
                                          softWrap: false,
                                          style: const TextStyle(
                                            color: Color(0xFF2B4E3E),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerRight,
                                      child: FilledButton(
                                        onPressed: () async {
                                          if (alert.station != null) {
                                            await widget.onViewStation(
                                              alert.station!,
                                            );
                                          } else {
                                            await widget.onDirectionsReference
                                                ?.call(alert.reference!);
                                          }
                                          if (mounted) _retry();
                                        },
                                        style: FilledButton.styleFrom(
                                          backgroundColor: const Color(
                                            0xFF6BA747,
                                          ),
                                          foregroundColor: Colors.white,
                                        ),
                                        child: Text(
                                          context.l10n.directions,
                                          maxLines: 1,
                                          softWrap: false,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    ),
  );
}

/// Empieza el alta al pulsar la campana; solo confirma tras respuesta válida.
Future<void> showAvailabilityAlertEntry(
  BuildContext context,
  MapPlace station, {
  Future<bool> Function()? createAlert,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isDismissible: false,
  enableDrag: false,
  builder: (_) => _CreateAlertSheet(station: station, createAlert: createAlert),
);

class _CreateAlertSheet extends StatefulWidget {
  const _CreateAlertSheet({required this.station, this.createAlert});
  final MapPlace station;
  final Future<bool> Function()? createAlert;
  @override
  State<_CreateAlertSheet> createState() => _CreateAlertSheetState();
}

class _CreateAlertSheetState extends State<_CreateAlertSheet> {
  bool _sending = false;
  bool? _created;
  String? _error;

  @override
  void initState() {
    super.initState();
    _submit();
  }

  Future<void> _submit() async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final create = widget.createAlert;
      if (create == null) {
        throw const AvailabilityAlertException(
          'El alta de avisos no está configurada en esta pantalla.',
        );
      }
      final created = await create();
      if (mounted) {
        setState(() {
          _created = created;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error is AvailabilityAlertException
              ? error.message
              : context.l10n.alertCreationError;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_sending,
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              _created == null
                  ? Icons.notifications_none
                  : Icons.check_circle_outline,
            ),
            const SizedBox(height: 12),
            Text(
              context.l10n.notifyAvailability,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(widget.station.name),
            const SizedBox(height: 16),
            if (_sending) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: 12),
              Text(context.l10n.creatingAlert),
            ],
            if (_created != null)
              Text(
                _created!
                    ? context.l10n.alertCreated
                    : context.l10n.alertAlreadyExists,
              ),
            if (_error != null) Text(context.localizedMessage(_error)!),
            if (!_sending)
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (_error != null && widget.createAlert != null)
                    TextButton(
                      onPressed: _submit,
                      child: Text(context.l10n.retry),
                    ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(context.l10n.close),
                  ),
                ],
              ),
          ],
        ),
      ),
    ),
  );
}
