import 'package:uuid/uuid.dart';

const _uuid = Uuid();
final _uuidRegex = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

/// Generates a new RFC 4122 UUIDv4 for offline-first domain records.
String newSyncUuid() => _uuid.v4();

/// Returns true when [value] is a valid UUID string accepted by PostgreSQL.
bool isValidUuid(String? value) => value != null && _uuidRegex.hasMatch(value);

/// Parses a Prisma Decimal or JSON number into a Dart [double].
double? parseSyncDouble(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

/// Parses an ISO-8601 date string safely into a local [DateTime].
DateTime? parseSyncDate(Object? value) {
  if (value is! String || value.isEmpty) return null;
  return DateTime.tryParse(value)?.toLocal();
}
