Map<String, dynamic> firstRpcRow(dynamic response) {
  if (response is List && response.isNotEmpty) {
    return Map<String, dynamic>.from(response.first as Map);
  }

  if (response is Map) {
    return Map<String, dynamic>.from(response);
  }

  throw Exception('Unexpected RPC response: $response');
}

int parseCredits(dynamic value) {
  if (value == null) return 0;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString()) ?? 0;
}
