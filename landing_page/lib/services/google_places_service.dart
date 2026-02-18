import 'dart:convert';

import 'package:http/http.dart' as http;

/// Minimal data we need from a Place Details lookup.
class PlaceResultData {
  final double lat;
  final double lng;
  final String? zip;

  PlaceResultData({
    required this.lat,
    required this.lng,
    this.zip,
  });
}

/// Lightweight Google Places Details wrapper.
///
/// This avoids relying on deprecated/unmaintained client packages by calling the
/// official HTTP endpoint directly.
class GooglePlacesService {
  final String _apiKey;

  GooglePlacesService(this._apiKey);

  Future<PlaceResultData> fetchLatLngZipFromPlaceId(String placeId) async {
    final uri = Uri.https(
      'maps.googleapis.com',
      '/maps/api/place/details/json',
      <String, String>{
        'place_id': placeId,
        'fields': 'geometry,address_component',
        'key': _apiKey,
      },
    );

    final res = await http.get(uri);
    if (res.statusCode != 200) {
      throw Exception('Places details failed (${res.statusCode}): ${res.body}');
    }

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final status = (data['status'] as String?) ?? 'UNKNOWN';
    if (status != 'OK') {
      final msg = data['error_message'];
      throw Exception('Places details status=$status${msg == null ? '' : ' ($msg)'}');
    }

    final result = (data['result'] as Map<String, dynamic>?) ?? const {};
    final geometry = (result['geometry'] as Map<String, dynamic>?) ?? const {};
    final location = (geometry['location'] as Map<String, dynamic>?) ?? const {};

    final lat = (location['lat'] as num?)?.toDouble();
    final lng = (location['lng'] as num?)?.toDouble();
    if (lat == null || lng == null) {
      throw Exception('No geometry returned for placeId $placeId');
    }

    String? zip;
    final components = (result['address_components'] as List?) ?? const [];
    for (final c in components) {
      if (c is! Map<String, dynamic>) continue;
      final types = (c['types'] as List?)?.whereType<String>().toList() ?? const [];
      if (types.contains('postal_code')) {
        zip = c['long_name'] as String?;
        break;
      }
    }

    return PlaceResultData(lat: lat, lng: lng, zip: zip);
  }
}
