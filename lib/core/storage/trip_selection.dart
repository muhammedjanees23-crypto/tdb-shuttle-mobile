import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef TripSelection = ({String route, DateTime date});

TripSelection? parseSelection(Uri uri) {
  if (uri.hasFragment ||
      uri.hasPort ||
      uri.userInfo.isNotEmpty ||
      uri.scheme != 'tdbshuttle' ||
      uri.authority != 'trips' ||
      (uri.path.isNotEmpty && uri.path != '/')) {
    return null;
  }
  try {
    final params = uri.queryParametersAll;
    if (params.length != 2 ||
        params['route']?.length != 1 ||
        params['date']?.length != 1) {
      return null;
    }
    final route = params['route']!.single;
    final raw = params['date']!.single;
    if (!RegExp(r'^[A-Z0-9-]{1,48}$').hasMatch(route) ||
        !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(raw)) {
      return null;
    }
    final date = DateTime.tryParse('${raw}T00:00:00Z');
    if (date == null || !date.toIso8601String().startsWith(raw)) return null;
    return (route: route, date: date);
  } on FormatException {
    return null;
  }
}

/// One key keeps the two filters together. Serialize writes during rapid changes.
final class SelectionStore {
  SelectionStore(this._preferences);
  final SharedPreferences _preferences;
  static const key = 'trips.selection';
  Future<void> _writes = Future.value();

  String readLanguage() =>
      _preferences.get('app.language') == 'ml' ? 'ml' : 'en';

  Future<void> saveLanguage(String language) async {
    try {
      await _preferences.setString('app.language', language);
    } on Exception {
      debugPrint('Language preference could not be saved.');
    }
  }

  TripSelection? read() {
    final value = _preferences.get(key);
    if (value is! String || value.length > 160) return null;
    final uri = Uri.tryParse(value);
    return uri == null ? null : parseSelection(uri);
  }

  Future<void> save(TripSelection choice) {
    final value = Uri(
      scheme: 'tdbshuttle',
      host: 'trips',
      queryParameters: {
        'route': choice.route,
        'date': choice.date.toIso8601String().substring(0, 10),
      },
    ).toString();
    return _writes = _writes.then((_) async {
      try {
        if (!await _preferences.setString(key, value)) {
          debugPrint('Trip preferences could not be saved.');
        }
      } on Exception {
        debugPrint('Trip preferences are unavailable.');
      }
    });
  }
}
