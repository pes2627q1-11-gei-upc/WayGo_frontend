enum BikeSuitabilityLevel { notRecommended, withCaution, goodConditions }

class BikeSuitability {
  BikeSuitability({
    required this.level,
    required this.description,
    required Iterable<String> reasons,
  }) : reasons = List.unmodifiable(reasons);

  final BikeSuitabilityLevel level;
  final String description;
  final List<String> reasons;
}
