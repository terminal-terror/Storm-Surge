import 'package:flutter/material.dart';
import 'package:flutter_typeahead/flutter_typeahead.dart';

import 'package:flutter_application_1/features/jobs/data/address_autocomplete_service.dart';

class PropertyAddressField extends StatefulWidget {
  final TextEditingController controller;
  final void Function({
    required String address,
    required double lat,
    required double lng,
  }) onAddressSelected;

  const PropertyAddressField({
    super.key,
    required this.controller,
    required this.onAddressSelected,
  });

  @override
  State<PropertyAddressField> createState() => _PropertyAddressFieldState();
}

class _PropertyAddressFieldState extends State<PropertyAddressField> {
  @override
  Widget build(BuildContext context) {
    return TypeAheadField<AddressSuggestion>(
      controller: widget.controller,
      suggestionsCallback: (search) async {
        final q = search.trim();
        if (q.length < 3) return const <AddressSuggestion>[];
        return AddressAutocompleteService.fetchSuggestions(q);
      },
      itemBuilder: (context, suggestion) {
        return ListTile(
          title: Text(suggestion.description),
        );
      },
      onSelected: (suggestion) async {
        final latLng = await AddressAutocompleteService.fetchLatLngFromPlaceId(suggestion.placeId);

        // Always return at least the address text (so the form can save it)
        widget.onAddressSelected(
          address: suggestion.description,
          lat: latLng?.latitude ?? 0,
          lng: latLng?.longitude ?? 0,
        );
      },
      builder: (context, controller, focusNode) {
        return TextField(
          controller: widget.controller,
          focusNode: focusNode,
          decoration: const InputDecoration(
            labelText: 'Address',
            border: OutlineInputBorder(),
          ),
        );
      },
      decorationBuilder: (context, child) {
        return Material(
          elevation: 4,
          borderRadius: BorderRadius.circular(12),
          child: child,
        );
      },
      emptyBuilder: (context) => const Padding(
        padding: EdgeInsets.all(12),
        child: Text('No results'),
      ),
    );
  }

  
}
