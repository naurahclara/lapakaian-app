import 'config.dart';

/// Shared helpers for JSON responses returned by the Django API.
bool isOk(dynamic response) => response is Map && response['status'] == true;

String apiMessage(dynamic response, String fallback) {
  if (response is Map) {
    final message = response['message']?.toString().trim();
    if (message != null && message.isNotEmpty) return message;
  }
  return fallback;
}

Map<String, dynamic> asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return <String, dynamic>{};
}

List<Map<String, dynamic>> asMapList(dynamic value) {
  if (value is! List) return const [];
  return value.whereType<Map>().map(asMap).toList();
}

int asInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

List<String> asStringList(dynamic value) {
  if (value is! List) return const [];
  return value
      .map((item) => item?.toString() ?? '')
      .where((item) => item.isNotEmpty)
      .toList();
}

/// Converts Django's field error payload into the first readable message.
Map<String, String> fieldErrors(dynamic response) {
  final errors = asMap(response)['errors'];
  final result = <String, String>{};
  if (errors is Map) {
    errors.forEach((field, messages) {
      if (messages is List && messages.isNotEmpty) {
        final first = messages.first;
        result[field.toString()] = first is Map
            ? (first['message'] ?? '').toString()
            : first.toString();
      } else if (messages != null) {
        result[field.toString()] = messages.toString();
      }
    });
  }
  return result;
}

/// A value/label pair used by catalog filters.
class Choice {
  final String value;
  final String label;

  const Choice(this.value, this.label);

  static List<Choice> listFrom(dynamic value) {
    if (value is! List) return const [];
    return value.whereType<List>().where((pair) => pair.length >= 2).map((
      pair,
    ) {
      return Choice(pair[0]?.toString() ?? '', pair[1]?.toString() ?? '');
    }).toList();
  }
}

/// Resolves Django media paths while preserving absolute URLs.
String mediaUrl(String? path) {
  final value = path?.trim() ?? '';
  if (value.isEmpty) return '';
  final uri = Uri.tryParse(value);
  if (uri != null && uri.hasScheme) return value;
  return '$baseUrl/${value.replaceFirst(RegExp(r'^/+'), '')}';
}
