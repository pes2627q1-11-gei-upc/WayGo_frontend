import 'package:flutter/material.dart';
import 'package:waygo/l10n/localizations.dart';
import 'package:intl/intl.dart';

import '../../data/repositories/api_place_reviews_impl.dart';
import '../../data/repositories/session_store.dart';
import '../../domain/adapters/place_reviews.dart';
import '../../domain/adapters/review_reporter.dart';
import '../../domain/models/review_report.dart';
import '../../domain/use_cases/submit_review_report.dart';
import '../controllers/review_report_bloc.dart';
import '../../domain/models/place_review.dart';
import '../../domain/models/review_draft.dart';
import '../../domain/models/review_reaction.dart';
import '../controllers/place_reviews_bloc.dart';
import '../widgets/reviews/place_reviews_section.dart';
import '../widgets/reviews/review_report_dialog.dart';
import 'write_review_screen.dart';

import 'availability_notifications_screen.dart';
import '../widgets/availability_alert_confirmation.dart';

import '../../domain/models/map_place.dart';
import '../../domain/models/availability_alert.dart';
import '../widgets/common/waygo_bottom_navigation_bar.dart';
import '../widgets/map_widgets.dart';
import '../widgets/share_place_button.dart';
import '../controllers/favorites_bloc.dart';
import '../widgets/favorites/favorite_place_button.dart';

const _forest = Color(0xFF2B4E3E);
const _green = Color(0xFF6BA747);

class PlaceDetailsScreen extends StatefulWidget {
  const PlaceDetailsScreen({
    super.key,
    required this.place,
    required this.onDirections,
    required this.onDestinationSelected,
    this.demoData = false,
    this.reviewsSection,
    this.reviewSource,
    this.reviewReporter,
    this.createAvailabilityAlert,
    this.loadAvailabilityAlertActive,
    this.deactivateAvailabilityAlert,
    this.favoritesBloc,
    this.baseUrl,
    this.accessToken,
    this.isGuest = false,
    this.selectedNavigationIndex = 0,
  });

  final MapPlace place;
  final FavoritesBloc? favoritesBloc;
  final Uri? baseUrl;
  final String? accessToken;
  final bool isGuest;
  final int selectedNavigationIndex;
  final Future<bool> Function()? createAvailabilityAlert;
  final Future<bool> Function()? loadAvailabilityAlertActive;
  // El adaptador deberá completar solo tras una respuesta de éxito del servidor.
  final Future<void> Function()? deactivateAvailabilityAlert;
  final VoidCallback onDirections;
  final ValueChanged<int> onDestinationSelected;
  final bool demoData;
  // Aquí se incorporarán las reseñas cuando exista esa funcionalidad.
  final Widget? reviewsSection;
  final PlaceReviews? reviewSource;
  final ReviewReporter? reviewReporter;

  @override
  State<PlaceDetailsScreen> createState() => _PlaceDetailsScreenState();
}

class _PlaceDetailsScreenState extends State<PlaceDetailsScreen>
    with WidgetsBindingObserver {
  PlaceReviewsBloc? _reviews;
  bool get _canReact =>
      !SessionStore.instance.isBlocked &&
      !widget.isGuest &&
      !widget.demoData &&
      _reviews != null &&
      !_reviews!.deleting &&
      (widget.accessToken?.isNotEmpty == true || widget.reviewSource != null);
  bool get _canWriteReview => _canReact && _reviews!.reacting.isEmpty;
  bool get _canReportReview =>
      !SessionStore.instance.isBlocked &&
      !widget.isGuest &&
      !widget.demoData &&
      widget.accessToken?.isNotEmpty == true;
  bool _alertActive = false;
  bool _deactivationOpen = false;
  bool _checkingAlert = false;
  bool _alertCheckFailed = false;
  int _alertRequest = 0;

  @override
  void initState() {
    super.initState();
    _initReviews();
    _checkAlert();
    WidgetsBinding.instance.addObserver(this);
    SessionStore.instance.addListener(_sessionChanged);
    AvailabilityAlertEvents.instance.addListener(_checkAlert);
  }

  @override
  void dispose() {
    _disposeReviews();
    WidgetsBinding.instance.removeObserver(this);
    SessionStore.instance.removeListener(_sessionChanged);
    AvailabilityAlertEvents.instance.removeListener(_checkAlert);
    super.dispose();
  }

  void _initReviews() {
    if (widget.reviewsSection != null || widget.demoData) return;
    final source =
        widget.reviewSource ??
        (widget.baseUrl == null
            ? null
            : ApiPlaceReviewsImpl(
                baseUrl: widget.baseUrl!,
                accessToken: widget.isGuest ? null : widget.accessToken,
              ));
    if (source == null) return;
    _reviews = PlaceReviewsBloc(source)..addListener(_reviewsChanged);
    _reviews!.load(widget.place.id);
  }

  void _reviewsChanged() {
    if (mounted) setState(() {});
  }

  void _sessionChanged() {
    if (mounted) setState(() {});
  }

  void _disposeReviews({bool? ownsSource}) {
    final bloc = _reviews;
    if (bloc == null) return;
    bloc.removeListener(_reviewsChanged);
    bloc.dispose();
    if (ownsSource ?? widget.reviewSource == null) bloc.source.dispose();
    _reviews = null;
  }

  Future<void> _writeReview([PlaceReview? editing]) async {
    final bloc = _reviews;
    if (!_canWriteReview ||
        bloc == null ||
        (editing != null && !editing.isOwn)) {
      return;
    }
    final place = widget.place;
    final result = await Navigator.of(context).push<ReviewDraft>(
      MaterialPageRoute(
        builder: (_) => WriteReviewScreen(
          place: place,
          publisher: bloc.source,
          editor: bloc.source,
          editingReview: editing,
          selectedNavigationIndex: widget.selectedNavigationIndex,
          onDestinationSelected: widget.onDestinationSelected,
        ),
      ),
    );
    if (!mounted ||
        result == null ||
        _reviews != bloc ||
        widget.place.id != place.id) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          editing == null
              ? context.l10n.reviewPublished
              : context.l10n.reviewUpdated,
        ),
      ),
    );
    await bloc.load(place.id);
  }

  Future<void> _deleteReview(PlaceReview review) async {
    final bloc = _reviews;
    if (!_canWriteReview || bloc == null || !review.isOwn) return;
    final pointId = widget.place.id;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.deleteReview),
        content: Text(context.l10n.reviewDeleteConfirmation),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.deleteReview),
          ),
        ],
      ),
    );
    if (confirm != true ||
        !mounted ||
        _reviews != bloc ||
        widget.place.id != pointId ||
        !_canWriteReview) {
      return;
    }
    final deleted = await bloc.delete(pointId, review);
    if (!mounted || _reviews != bloc || widget.place.id != pointId) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          deleted ? context.l10n.reviewDeleted : context.l10n.reviewDeleteError,
        ),
      ),
    );
  }

  Future<void> _reportReview(PlaceReview review) async {
    final reviewBloc = _reviews;
    final pointId = widget.place.id;
    final reportId = int.tryParse(review.id);
    final source = reviewBloc?.source;
    ReviewReporter? reporter = widget.reviewReporter;
    if (reporter == null && source is ReviewReporter) {
      reporter = source as ReviewReporter;
    }
    bool canReport() =>
        _canReportReview &&
        reportId != null &&
        reporter != null &&
        _reviews == reviewBloc &&
        widget.place.id == pointId &&
        reviewBloc != null &&
        reviewBloc.reviews.any((item) => item.id == review.id && !item.isOwn);

    if (!mounted || !canReport()) return;
    final reportBloc = ReviewReportBloc(SubmitReviewReport(reporter!));
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ReviewReportDialog(
        reviewId: reportId!,
        submit: (draft) async {
          if (!mounted || !canReport()) return ReviewReportResult.forbidden;
          return reportBloc.send(draft);
        },
      ),
    );
    reportBloc.dispose();
    if (!mounted || sent != true || !canReport()) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_outline, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(child: Text(context.l10n.reviewReportSent)),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleReaction(
    PlaceReview review,
    ReviewReaction reaction,
  ) async {
    final bloc = _reviews;
    if (!_canReact || bloc == null || review.isOwn) return;
    final pointId = widget.place.id;
    final updated = await bloc.toggleReaction(review.id, reaction);
    if (!mounted || _reviews != bloc || widget.place.id != pointId) return;
    if (!updated) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.reviewReactionError)));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkAlert();
  }

  Future<void> _checkAlert() async {
    final request = ++_alertRequest;
    final load = widget.loadAvailabilityAlertActive;
    if (load == null) return;
    setState(() {
      _checkingAlert = true;
      _alertCheckFailed = false;
    });
    try {
      final active = await load();
      if (mounted && request == _alertRequest) {
        setState(() => _alertActive = active);
      }
    } catch (_) {
      if (mounted && request == _alertRequest) {
        setState(() => _alertCheckFailed = true);
      }
    } finally {
      if (mounted && request == _alertRequest) {
        setState(() => _checkingAlert = false);
      }
    }
  }

  @override
  void didUpdateWidget(covariant PlaceDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reviewSource != widget.reviewSource ||
        oldWidget.baseUrl != widget.baseUrl ||
        oldWidget.accessToken != widget.accessToken ||
        oldWidget.isGuest != widget.isGuest ||
        oldWidget.demoData != widget.demoData ||
        oldWidget.reviewsSection != widget.reviewsSection) {
      _disposeReviews(ownsSource: oldWidget.reviewSource == null);
      _initReviews();
    } else if (oldWidget.place.id != widget.place.id ||
        oldWidget.place.kind != widget.place.kind) {
      _reviews?.load(widget.place.id);
    }
    if (oldWidget.place.id != widget.place.id ||
        oldWidget.place.kind != widget.place.kind) {
      _alertActive = false;
      _checkingAlert = false;
      _alertCheckFailed = false;
      _checkAlert();
    }
  }

  Future<void> _confirmDeactivation() async {
    if (_deactivationOpen) return;
    _deactivationOpen = true;
    try {
      final deactivated = await confirmAvailabilityAlertRemoval(
        context,
        stationName: widget.place.name,
        deactivateAlert: widget.deactivateAvailabilityAlert,
      );
      if (mounted && deactivated == true) {
        setState(() => _alertActive = false);
      }
    } finally {
      _deactivationOpen = false;
    }
  }

  Future<bool> _createAlert() async {
    final create = widget.createAvailabilityAlert;
    if (create == null) {
      throw StateError('Alta de avisos no configurada');
    }
    final created = await create();
    // Tanto 201 como 200 confirman que existe un aviso en el servidor.
    if (mounted) setState(() => _alertActive = true);
    return created;
  }

  @override
  Widget build(BuildContext context) {
    final place = widget.place;
    final demoData = widget.demoData;
    final reviewBloc = _reviews;
    final reviewsSection =
        widget.reviewsSection ??
        (reviewBloc == null
            ? null
            : reviewBloc.loading
            ? _ReviewStatus(message: context.l10n.reviewsLoading, loading: true)
            : reviewBloc.failed
            ? _ReviewStatus(
                message: context.l10n.reviewsLoadError,
                onRetry: () => reviewBloc.load(place.id),
              )
            : PlaceReviewsSection(
                reviews: reviewBloc.reviews,
                onEdit: _canWriteReview ? _writeReview : null,
                onDelete: _canWriteReview ? _deleteReview : null,
                onReaction: _canReact ? _toggleReaction : null,
                reacting: reviewBloc.reacting,
                onReport: _canReportReview ? _reportReview : null,
              ));
    final onDirections = widget.onDirections;
    final onDestinationSelected = widget.onDestinationSelected;
    final bike = place.kind == PlaceKind.bikeStation;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F6),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F9F6),
        foregroundColor: _forest,
        title: Text(
          bike
              ? context.l10n.stationDetails
              : context.l10n.chargingPointDetails,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        actions: [
          SharePlaceButton(place: place, demoData: demoData),
          FavoritePlaceButton(
            place: place,
            bloc: widget.favoritesBloc,
            baseUrl: widget.baseUrl,
            accessToken: widget.accessToken,
            demoData: widget.demoData && widget.favoritesBloc == null,
            isGuest: widget.isGuest,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _forest,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      bike ? Icons.pedal_bike : Icons.ev_station_outlined,
                      color: const Color(0xFFD8E9CB),
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        bike
                            ? context.l10n.bikeStation
                            : context.l10n.chargingPoint,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  mapText(place.name, context.l10n.nameUnavailable),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  mapText(place.address, context.l10n.locationUnavailable),
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF4E8),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    context.localizedPlaceText(place.availabilityText) ??
                        context.l10n.statusUnavailable,
                    style: const TextStyle(
                      color: _forest,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (reviewBloc != null &&
                    !reviewBloc.loading &&
                    !reviewBloc.failed) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Icon(
                        Icons.star,
                        color: Color(0xFFD8E9CB),
                        size: 16,
                      ),
                      Text(
                        reviewBloc.average == null
                            ? context.l10n.reviewNoRating
                            : '${NumberFormat.decimalPatternDigits(locale: Localizations.localeOf(context).languageCode, decimalDigits: 1).format(reviewBloc.average)} · ${context.l10n.reviewsCount(reviewBloc.reviews.length)}',
                        style: const TextStyle(
                          color: Color(0xFFD8E9CB),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (place.infoSections.isNotEmpty)
            for (final section in place.infoSections)
              _InfoCard(section: section)
          else
            _InfoCard(
              section: PlaceInfoSection(
                bike ? context.l10n.stationData : context.l10n.chargingData,
                {
                  context.l10n.information: mapText(
                    context.localizedPlaceText(place.summary),
                    context.l10n.unavailable,
                  ),
                  if (place.description?.trim().isNotEmpty == true)
                    context.l10n.description: context.localizedPlaceText(
                      place.description,
                    )!,
                  for (var i = 0; i < place.details.length; i++)
                    context.l10n.detailNumber(i + 1): context
                        .localizedPlaceText(place.details[i])!,
                },
              ),
            ),
          const SizedBox(height: 4),
          if (reviewBloc == null)
            FilledButton.icon(
              onPressed: onDirections,
              icon: const Icon(Icons.directions_outlined, size: 20),
              label: Text(context.l10n.directions),
              style: FilledButton.styleFrom(
                backgroundColor: _green,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          if (reviewBloc != null)
            LayoutBuilder(
              builder: (context, constraints) {
                final directions = FilledButton(
                  onPressed: onDirections,
                  style: FilledButton.styleFrom(
                    backgroundColor: _green,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: Text(context.l10n.directions),
                );
                final review = OutlinedButton(
                  onPressed: _canWriteReview ? _writeReview : null,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _forest,
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFFD9E2D9)),
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: Text(context.l10n.writeReview),
                );
                if (constraints.maxWidth < 300 ||
                    MediaQuery.textScalerOf(context).scale(14) > 20) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [directions, const SizedBox(height: 8), review],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: directions),
                    const SizedBox(width: 12),
                    Expanded(child: review),
                  ],
                );
              },
            ),
          if (place.canRequestAvailability ||
              _alertActive ||
              _checkingAlert ||
              _alertCheckFailed) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _checkingAlert
                  ? null
                  : _alertCheckFailed
                  ? _checkAlert
                  : _alertActive
                  ? _confirmDeactivation
                  : () => showAvailabilityAlertEntry(
                      context,
                      place,
                      createAlert: widget.createAvailabilityAlert == null
                          ? null
                          : _createAlert,
                    ),
              icon: Icon(
                _alertActive
                    ? Icons.notifications_active
                    : Icons.notifications_none,
              ),
              label: Text(
                _checkingAlert
                    ? context.l10n.checkingAlert
                    : _alertCheckFailed
                    ? context.l10n.retryAlertCheck
                    : _alertActive
                    ? context.l10n.activeAlert
                    : context.l10n.notifyAvailability,
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: _forest,
                disabledForegroundColor: _forest,
                backgroundColor: _alertActive ? const Color(0xFFEAF4E8) : null,
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          ],
          if (demoData)
            Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                context.l10n.demoDataAndLocation,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54, fontSize: 12),
              ),
            ),
          if (reviewsSection != null) ...[
            const SizedBox(height: 24),
            reviewsSection,
            if (widget.isGuest)
              Text(
                context.l10n.reviewSignIn,
                style: const TextStyle(color: Colors.black54, fontSize: 12),
              ),
          ],
        ],
      ),
      bottomNavigationBar: WayGoBottomNavigationBar(
        selectedIndex: widget.selectedNavigationIndex,
        onDestinationSelected: onDestinationSelected,
      ),
    );
  }
}

class _ReviewStatus extends StatelessWidget {
  const _ReviewStatus({
    required this.message,
    this.loading = false,
    this.onRetry,
  });
  final String message;
  final bool loading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        context.l10n.reviews,
        style: const TextStyle(
          color: _forest,
          fontWeight: FontWeight.w700,
          fontSize: 17,
        ),
      ),
      const SizedBox(height: 8),
      if (loading) const LinearProgressIndicator(),
      Text(message),
      if (onRetry != null)
        TextButton(onPressed: onRetry, child: Text(context.l10n.retry)),
    ],
  );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.section});
  final PlaceInfoSection section;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFE1E7DF)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              section.title == 'Datos de la estación'
                  ? Icons.pedal_bike_outlined
                  : Icons.ev_station_outlined,
              color: _green,
              size: 22,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                context.localizedPlaceText(section.title)!,
                style: const TextStyle(
                  color: _forest,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
        const Divider(height: 24, color: Color(0xFFE9EDE7)),
        LayoutBuilder(
          builder: (context, constraints) {
            // Una columna con texto grande o poco espacio para evitar recortes.
            final columns =
                constraints.maxWidth < 270 ||
                    MediaQuery.textScalerOf(context).scale(14) > 20
                ? 1
                : 2;
            final width = (constraints.maxWidth - (columns - 1) * 10) / columns;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final field in section.fields.entries)
                  SizedBox(
                    width: width,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F5ED),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                _fieldIcon(field.key),
                                color: _green,
                                size: 18,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  context.localizedPlaceText(field.key)!,
                                  style: const TextStyle(
                                    color: _forest,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _fieldValue(context, field),
                            style: const TextStyle(
                              color: _forest,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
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

  String _fieldValue(BuildContext context, MapEntry<String, String> field) {
    if (field.key != 'Actualizado') {
      return context.localizedPlaceText(field.value)!;
    }

    final timestamp = DateTime.tryParse(field.value);
    if (timestamp == null) return context.l10n.unavailable;

    final localTime = timestamp.toLocal();
    final formats = MaterialLocalizations.of(context);
    final date = formats.formatCompactDate(localTime);
    final time = formats.formatTimeOfDay(
      TimeOfDay.fromDateTime(localTime),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    return '$date · $time';
  }

  IconData _fieldIcon(String field) => switch (field) {
    'Bicicletas mecánicas' => Icons.pedal_bike_outlined,
    'Bicicletas eléctricas' => Icons.electric_bike_outlined,
    'Anclajes disponibles' || 'Capacidad' => Icons.local_parking_outlined,
    'Conector' => Icons.power_outlined,
    'Corriente' || 'Potencia' => Icons.bolt_outlined,
    'Velocidad' => Icons.speed_outlined,
    'Cargadores' => Icons.ev_station_outlined,
    'Estado' => Icons.info_outline,
    'Horario' ||
    'Actualizado' ||
    'Tiempo de cortesía' => Icons.schedule_outlined,
    'Precio' ||
    'Precio por kWh' ||
    'Precio por minuto' ||
    'Coste de conexión' ||
    'Aparcamiento por hora' => Icons.payments_outlined,
    'Red' => Icons.hub_outlined,
    _ => Icons.info_outline,
  };
}
