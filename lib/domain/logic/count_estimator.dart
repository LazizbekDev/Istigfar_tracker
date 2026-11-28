/// Estimated count = active minutes × stable pace, rounded to nearest whole.
///
/// Returns null when no valid pace exists — an estimate is never invented.
int? estimateCount({required int activeSeconds, required double? pace}) {
  if (pace == null || !pace.isFinite || pace <= 0) return null;
  if (activeSeconds <= 0) return 0;
  return (activeSeconds / 60 * pace).round();
}
