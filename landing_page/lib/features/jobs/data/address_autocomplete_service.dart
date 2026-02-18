import 'package:supabase_flutter/supabase_flutter.dart';

class AddressSuggestion {
  final String description;
  final String placeId;

  AddressSuggestion({
    required this.description,
    required this.placeId,
  });

  factory AddressSuggestion.fromJson(Map<String, dynamic> json) {
    return AddressSuggestion(
      description: (json['description'] ?? '').toString(),
      placeId: (json['place_id'] ?? '').toString(),
    );
  }
}

class LatLngResult {
  final double latitude;
  final double longitude;

  LatLngResult({
    required this.latitude,
    required this.longitude,
  });
}

class AddressAutocompleteService {
  /// Calls Supabase Edge Function `places-autocomplete`
  /// Expected response:
  /// { "suggestions": [ { "description": "...", "place_id": "..." }, ... ] }
  static Future<List<AddressSuggestion>> fetchSuggestions(String input) async {
    if (input.trim().length < 3) return [];

    final client = Supabase.instance.client;

    final anon = client.auth.headers['apikey'];
    if (anon == null || anon.isEmpty) return [];

    final res = await client.functions.invoke(
      'places-autocomplete',
      headers: {
        'apikey': anon,
        'Authorization': 'Bearer $anon',
      },
      body: {
        'input': input,
        'country': 'us',
        'limit': 6,
      },
    );

    final data = res.data;
    if (data is! Map) return [];

    final list = data['suggestions'];
    if (list is! List) return [];

    return list
        .whereType<Map>()
        .map((m) => AddressSuggestion.fromJson(m.cast<String, dynamic>()))
        .toList();
  }

  /// ✅ Use when user SELECTS a suggestion (you already have placeId)
  /// Calls Supabase Edge Function `places-details`
  /// Expected response:
  /// { "lat": 38.6270, "lng": -90.1994 }
  static Future<LatLngResult?> fetchLatLngFromPlaceId(String placeId) async {
    if (placeId.trim().isEmpty) return null;

    final client = Supabase.instance.client;

    final anon = client.auth.headers['apikey'];
    if (anon == null || anon.isEmpty) return null;

    final res = await client.functions.invoke(
      'places-details',
      headers: {
        'apikey': anon,
        'Authorization': 'Bearer $anon',
      },
      body: {
        'place_id': placeId,
      },
    );

    final data = res.data;
    if (data is! Map) return null;

    final lat = data['lat'];
    final lng = data['lng'];
    if (lat is! num || lng is! num) return null;

    return LatLngResult(latitude: lat.toDouble(), longitude: lng.toDouble());
  }

  /// ✅ Optional fallback when user TYPES/PASTES an address and never selects a suggestion
  /// Calls Supabase Edge Function `geocode-address`
  /// Expected response:
  /// { "lat": 38.6270, "lng": -90.1994 }
  static Future<LatLngResult?> fetchLatLngForAddress(String address) async {
    final a = address.trim();
    if (a.length < 3) return null;

    final client = Supabase.instance.client;

    final anon = client.auth.headers['apikey'];
    if (anon == null || anon.isEmpty) return null;

    final res = await client.functions.invoke(
      'geocode-address',
      headers: {
        'apikey': anon,
        'Authorization': 'Bearer $anon',
      },
      body: {
        'address': a,
      },
    );

    final data = res.data;
    if (data is! Map) return null;

    final lat = data['lat'];
    final lng = data['lng'];
    if (lat is! num || lng is! num) return null;

    return LatLngResult(latitude: lat.toDouble(), longitude: lng.toDouble());
  }
}
