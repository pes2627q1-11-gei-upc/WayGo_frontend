class PendingAvailabilityAlert {
  const PendingAvailabilityAlert({
    required this.id,
    required this.pointId,
    required this.pointName,
    required this.kind,
  });

  final int id;
  final String pointId;
  final String pointName;
  final String kind;
}
