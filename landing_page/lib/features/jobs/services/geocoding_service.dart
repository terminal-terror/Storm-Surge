import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:google_maps_flutter/google_maps_flutter.dart';

class GeocodingService {
  // Put your key somewhere safe later; for now keep it simple.
  static const String googleApiKey = 'YOUR_GOOGLE_MAPS_API_KEY';

  static Future<LatLng?> addressToLatLng(String address) async {
    final uri = Uri.https('maps.googleapis.com', '/maps/api/geocode/json', {
      'address': address,
      'key': googleApiKey,
    });

    final res = await http.get(uri);
    if (res.statusCode != 200) return null;

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final status = data['status'] as String?;

    if (status != 'OK') {
      // Helpful for debugging:
      // print('Geocode status=$status, body=${res.body}');
      return null;
    }

    final results = (data['results'] as List);
    if (results.isEmpty) return null;

    final loc = results[0]['geometry']['location'];
    final lat = (loc['lat'] as num).toDouble();
    final lng = (loc['lng'] as num).toDouble();

    return LatLng(lat, lng);
  }
}
