Map<String, dynamic> jsonObject(Object? value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  throw const FormatException('Data objek dari server tidak valid.');
}

List<Map<String, dynamic>> jsonObjectList(Object? value) {
  if (value is! List) {
    throw const FormatException('Data daftar dari server tidak valid.');
  }
  return value.map(jsonObject).toList(growable: false);
}

String requiredJsonString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.isEmpty) {
    throw const FormatException('Data teks dari server tidak valid.');
  }
  return value;
}

String? optionalJsonString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is! String) {
    throw const FormatException('Data teks dari server tidak valid.');
  }
  return value;
}

double requiredJsonDouble(Map<String, dynamic> json, String key) {
  final value = json[key];
  final parsed = value is num ? value.toDouble() : double.tryParse('$value');
  if (parsed == null || !parsed.isFinite) {
    throw const FormatException('Data angka dari server tidak valid.');
  }
  return parsed;
}

int requiredJsonInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  final parsed = value is num ? value.toInt() : int.tryParse('$value');
  if (parsed == null || (value is num && value != parsed)) {
    throw const FormatException('Data bilangan bulat dari server tidak valid.');
  }
  return parsed;
}

DateTime requiredJsonDateTime(Map<String, dynamic> json, String key) {
  final value = requiredJsonString(json, key);
  final parsed = DateTime.tryParse(value);
  if (parsed == null) {
    throw const FormatException('Waktu dari server tidak valid.');
  }
  return parsed;
}

DateTime? optionalJsonDateTime(Map<String, dynamic> json, String key) {
  final value = optionalJsonString(json, key);
  if (value == null) {
    return null;
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null) {
    throw const FormatException('Waktu dari server tidak valid.');
  }
  return parsed;
}
