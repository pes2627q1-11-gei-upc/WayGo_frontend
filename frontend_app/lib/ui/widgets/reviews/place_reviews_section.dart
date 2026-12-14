import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../domain/models/place_review.dart';
import '../../../domain/models/review_reaction.dart';
import '../../../l10n/localizations.dart';

const _forest = Color(0xFF2B4E3E);
const _green = Color(0xFF6BA747);
const _editIcon =
    '<path d="m14 5 5 5M4 20l5-1 12-12a2.1 2.1 0 0 0-3-3L6 16z"/>';
const _deleteIcon =
    '<path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13M10 11v5m4-5v5"/>';
const _likeIcon =
    '<path d="M8 10v10H4V10zM8 19h10a2 2 0 0 0 2-1.6l1-6A2 2 0 0 0 19 9h-5V5a2 2 0 0 0-2-2l-4 7"/>';
const _dislikeIcon =
    '<g transform="rotate(180 12 12)"><path d="M8 10v10H4V10zM8 19h10a2 2 0 0 0 2-1.6l1-6A2 2 0 0 0 19 9h-5V5a2 2 0 0 0-2-2l-4 7"/></g>';

class PlaceReviewsSection extends StatelessWidget {
  const PlaceReviewsSection({
    super.key,
    required this.reviews,
    this.demoData = false,
    this.onEdit,
    this.onDelete,
    this.onReaction,
    this.reacting = const {},
    this.onReport,
  });

  final List<PlaceReview> reviews;
  final bool demoData;
  final ValueChanged<PlaceReview>? onEdit;
  final ValueChanged<PlaceReview>? onDelete;
  final void Function(PlaceReview, ReviewReaction)? onReaction;
  final Set<String> reacting;
  final ValueChanged<PlaceReview>? onReport;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            context.l10n.reviews,
            style: const TextStyle(
              color: _forest,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (demoData)
            Text(
              context.l10n.reviewDemo,
              style: const TextStyle(color: Colors.black54, fontSize: 11),
            ),
        ],
      ),
      const SizedBox(height: 8),
      if (reviews.isEmpty)
        Text(context.l10n.noReviews)
      else
        for (final review in reviews)
          _ReviewCard(
            review: review,
            onEdit: onEdit,
            onDelete: onDelete,
            onReaction: reacting.contains(review.id) ? null : onReaction,
            onReport: review.isOwn || onReport == null
                ? null
                : () => onReport!(review),
          ),
    ],
  );
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.review,
    this.onEdit,
    this.onDelete,
    this.onReaction,
    this.onReport,
  });

  final PlaceReview review;
  final VoidCallback? onReport;
  final ValueChanged<PlaceReview>? onEdit;
  final ValueChanged<PlaceReview>? onDelete;
  final void Function(PlaceReview, ReviewReaction)? onReaction;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: const Color(0xFFE1E7DF)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                review.isOwn ? context.l10n.reviewOwn : review.author,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              if (review.comment.isNotEmpty)
                Text(
                  review.comment,
                  style: const TextStyle(color: Colors.black54, fontSize: 12),
                ),
              const SizedBox(height: 3),
              Text(
                MaterialLocalizations.of(context)
                    .formatCompactDate(review.createdAt),
                style: const TextStyle(color: Colors.black54, fontSize: 10),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Semantics(
              label: context.l10n.reviewRating(review.rating),
              child: ExcludeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < 5; i++)
                      Icon(
                        i < review.rating ? Icons.star : Icons.star_border,
                        color: _green,
                        size: 15,
                      ),
                  ],
                ),
              ),
            ),
            if (review.isOwn)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _reactionAction(context, ReviewReaction.like),
                  _reactionAction(context, ReviewReaction.dislike),
                ],
              ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: review.isOwn
                  ? [
                      _action(
                        _editIcon,
                        context.l10n.editReview,
                        onPressed: onEdit == null
                            ? null
                            : () => onEdit!(review),
                      ),
                      _action(
                        _deleteIcon,
                        context.l10n.deleteReview,
                        onPressed: onDelete == null
                            ? null
                            : () => onDelete!(review),
                      ),
                      _reportAction(context),
                    ]
                  : [
                      _reactionAction(context, ReviewReaction.like),
                      _reactionAction(context, ReviewReaction.dislike),
                      _reportAction(context),
                    ],
            ),
          ],
        ),
      ],
    ),
  );

  Widget _reactionAction(BuildContext context, ReviewReaction kind) {
    final like = kind == ReviewReaction.like;
    final selected = review.reactions.reaction == kind;
    final count = like ? review.reactions.likes : review.reactions.dislikes;
    final label = like ? context.l10n.likeReview : context.l10n.dislikeReview;
    final path = like ? _likeIcon : _dislikeIcon;
    return Semantics(
      selected: selected,
      child: IconButton(
        tooltip: label,
        onPressed: review.isOwn || onReaction == null
            ? null
            : () => onReaction!(review, kind),
        style: IconButton.styleFrom(
          backgroundColor: selected ? const Color(0xFFE7F1E2) : null,
          disabledBackgroundColor: selected ? const Color(0xFFE7F1E2) : null,
        ),
        constraints: const BoxConstraints(minWidth: 48, minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 5),
        visualDensity: VisualDensity.compact,
        icon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _svg(path, selected ? '#6BA747' : '#2B4E3E'),
            const SizedBox(width: 4),
            Text(
              '$count',
              style: TextStyle(
                color: selected ? _forest : Colors.black54,
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _reportAction(BuildContext context) => PopupMenuButton<String>(
    tooltip: context.l10n.reviewOptions,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
    icon: const Icon(Icons.more_vert, size: 20, color: _forest),
    color: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    elevation: 4,
    onSelected: (_) => onReport?.call(),
    itemBuilder: (context) => [
      PopupMenuItem<String>(
        value: 'report',
        enabled: onReport != null,
        child: Row(
          children: [
            const Icon(Icons.flag_outlined, size: 18, color: _forest),
            const SizedBox(width: 10),
            Text(context.l10n.reportReview),
          ],
        ),
      ),
    ],
  );

  Widget _action(String path, String label, {VoidCallback? onPressed}) =>
      IconButton(
        tooltip: label,
        onPressed: onPressed,
        disabledColor: _forest,
        iconSize: 18,
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
        icon: _svg(path, '#2B4E3E'),
      );

  Widget _svg(String path, String color) => SvgPicture.string(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" '
    'fill="none" stroke="$color" stroke-width="1.7" '
    'stroke-linecap="round" stroke-linejoin="round">$path</svg>',
    width: 21,
    height: 21,
  );
}
