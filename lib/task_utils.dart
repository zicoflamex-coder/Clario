/// Strict validation for the app's date-only ISO format (yyyy-MM-dd).
/// DateTime.parse alone accepts some overflowing day/month values.
bool isValidIsoDate(String value) {
  if (!RegExp(r'^\\d{4}-\\d{2}-\\d{2}$').hasMatch(value)) return false;
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return false;
  final parts = value.split('-').map(int.parse).toList(growable: false);
  return parsed.year == parts[0] &&
      parsed.month == parts[1] &&
      parsed.day == parts[2];
}
