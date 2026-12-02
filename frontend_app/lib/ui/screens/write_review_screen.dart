import 'package:flutter/material.dart';

import '../../l10n/localizations.dart';

import '../../domain/adapters/review_publisher.dart';
import '../../domain/adapters/review_editor.dart';
import '../../domain/models/map_place.dart';
import '../../domain/models/place_review.dart';
import '../../domain/models/review_draft.dart';
import '../controllers/review_form_bloc.dart';
import '../widgets/common/waygo_bottom_navigation_bar.dart';

const _forest = Color(0xFF2B4E3E);
const _green = Color(0xFF6BA747);
const _background = Color(0xFFF7F9F6);

class WriteReviewScreen extends StatefulWidget {
  const WriteReviewScreen({
    super.key,
    required this.place,
    required this.publisher,
    required this.selectedNavigationIndex,
    required this.onDestinationSelected,
    this.editingReview,
    this.editor,
  });

  final MapPlace place;
  final ReviewPublisher publisher;
  final int selectedNavigationIndex;
  final ValueChanged<int> onDestinationSelected;
  final PlaceReview? editingReview;
  final ReviewEditor? editor;

  @override
  State<WriteReviewScreen> createState() => _WriteReviewScreenState();
}

class _WriteReviewScreenState extends State<WriteReviewScreen> {
  late final _comment = TextEditingController(
    text: widget.editingReview?.comment,
  );
  late final _bloc = ReviewFormBloc(
    widget.publisher,
    widget.place,
    editingReview: widget.editingReview,
    editor: widget.editor,
  );
  bool get _editing => widget.editingReview != null;

  @override
  void dispose() {
    _comment.dispose();
    _bloc.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final draft = await _bloc.submit(_comment.text);
    if (!mounted || draft == null) return;
    Navigator.pop<ReviewDraft>(context, draft);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _bloc,
    builder: (context, _) => PopScope(
      canPop: !_bloc.busy,
      child: Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          backgroundColor: _background,
          foregroundColor: _forest,
          automaticallyImplyLeading: !_bloc.busy,
          title: Text(
            _editing ? context.l10n.editReview : context.l10n.writeReview,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
            children: [
              _PlaceHeader(place: widget.place),
              const SizedBox(height: 22),
              Text(
                context.l10n.reviewExperience,
                style: const TextStyle(
                  color: _forest,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                context.l10n.reviewHelp,
                style: const TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 8),
              Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    for (var value = 1; value <= 5; value++)
                      IconButton(
                        tooltip: context.l10n.reviewRating(value),
                        onPressed: _bloc.busy
                            ? null
                            : () => _bloc.selectRating(value),
                        iconSize: 36,
                        color: _green,
                        isSelected: _bloc.rating >= value,
                        icon: const Icon(Icons.star_border_rounded),
                        selectedIcon: const Icon(Icons.star_rounded),
                      ),
                  ],
                ),
              ),
              Center(
                child: Text(
                  _bloc.rating == 0
                      ? context.l10n.reviewChooseRating
                      : context.l10n.reviewRating(_bloc.rating),
                  style: const TextStyle(color: Colors.black54, fontSize: 13),
                ),
              ),
              if (_bloc.ratingError != null)
                Text(
                  context.l10n.reviewRatingRequired,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red),
                ),
              const SizedBox(height: 22),
              Text(
                context.l10n.reviewComment,
                style: const TextStyle(
                  color: _forest,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _comment,
                enabled: !_bloc.busy,
                minLines: 5,
                maxLines: 8,
                textCapitalization: TextCapitalization.sentences,
                onChanged: _bloc.commentChanged,
                decoration: InputDecoration(
                  hintText: context.l10n.reviewCommentHint,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: Color(0xFFD9E2D9)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: Color(0xFFD9E2D9)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: _green, width: 2),
                  ),
                  errorText: _bloc.commentError,
                ),
              ),
              if (_bloc.error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _editing
                      ? context.l10n.reviewEditError
                      : context.l10n.reviewPublishError,
                  style: const TextStyle(color: Colors.red),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _bloc.busy ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: _green,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                ),
                child: _bloc.busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        _editing
                            ? context.l10n.saveChanges
                            : context.l10n.reviewPublish,
                      ),
              ),
              TextButton(
                onPressed: _bloc.busy ? null : () => Navigator.pop(context),
                style: TextButton.styleFrom(foregroundColor: _forest),
                child: Text(context.l10n.cancel),
              ),
              if (_editing
                  ? widget.editor?.isDemo == true
                  : widget.publisher.isDemo)
                Text(
                  context.l10n.reviewDemo,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.black54, fontSize: 12),
                ),
            ],
          ),
        ),
        bottomNavigationBar: WayGoBottomNavigationBar(
          selectedIndex: widget.selectedNavigationIndex,
          onDestinationSelected: (index) {
            if (_bloc.busy) return;
            Navigator.pop(context);
            widget.onDestinationSelected(index);
          },
        ),
      ),
    ),
  );
}

class _PlaceHeader extends StatelessWidget {
  const _PlaceHeader({required this.place});
  final MapPlace place;

  @override
  Widget build(BuildContext context) {
    final bike = place.kind == PlaceKind.bikeStation;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                bike ? Icons.pedal_bike : Icons.ev_station_outlined,
                color: const Color(0xFFD8E9CB),
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  bike ? context.l10n.bikeStation : context.l10n.chargingPoint,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            place.name,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (place.address?.trim().isNotEmpty == true)
            Text(
              place.address!,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          if (place.summary?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 8),
            Text(
              context.localizedPlaceText(place.summary)!,
              style: const TextStyle(color: Color(0xFFD8E9CB), fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}
