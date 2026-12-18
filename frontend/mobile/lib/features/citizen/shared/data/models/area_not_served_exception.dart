class AreaNotServedException implements Exception {
  const AreaNotServedException([this.message]);

  final String? message;

  @override
  String toString() =>
      message ?? 'CleanOps does not operate in this area/region yet.';
}
