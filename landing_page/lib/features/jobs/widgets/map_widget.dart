import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Reusable "job map" section with an optional radius slider.
///
/// Why this exists:
/// This repo previously had a private `_buildMapSection()` method living inside a
/// `StatefulWidget` (so it could access `_loadingMap`, `_jobLatLng`, `setState`,
/// etc.). When that method was copied into its own file, those identifiers were
/// no longer in scope and the analyzer started reporting lots of
/// "Undefined name" errors.
///
/// Fix:
/// Make it a real widget and pass all state in through parameters.
class JobMapSection extends StatelessWidget {
  const JobMapSection({
    super.key,
    required this.loading,
    required this.jobLatLng,
    required this.markers,
    required this.circles,
    this.title = 'Job Map',
    this.height = 280,
    this.radiusMiles,
    this.onRadiusChanged,
    this.onRadiusChangeEnd,
    this.onMapCreated,
  });

  final bool loading;
  final LatLng? jobLatLng;
  final Set<Marker> markers;
  final Set<Circle> circles;

  final String title;
  final double height;

  /// If provided (with callbacks), a radius slider is shown.
  final double? radiusMiles;
  final ValueChanged<double>? onRadiusChanged;
  final VoidCallback? onRadiusChangeEnd;

  final ValueChanged<GoogleMapController>? onMapCreated;

  bool get _showRadiusSlider =>
      radiusMiles != null && onRadiusChanged != null && onRadiusChangeEnd != null;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (jobLatLng == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: Text('No coordinates available.')),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (_showRadiusSlider) ...[
            Row(
              children: [
                Expanded(
                  child: Slider(
                    value: radiusMiles!,
                    min: 1,
                    max: 50,
                    divisions: 49,
                    label: '${radiusMiles!.round()} mi',
                    onChanged: onRadiusChanged,
                    onChangeEnd: (_) => onRadiusChangeEnd!.call(),
                  ),
                ),
                Text('${radiusMiles!.round()} mi'),
              ],
            ),
            const SizedBox(height: 8),
          ],
          SizedBox(
            height: height,
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: jobLatLng!,
                zoom: 12,
              ),
              markers: markers,
              circles: circles,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              onMapCreated: (c) => onMapCreated?.call(c),
            ),
          ),
        ],
      ),
    );
  }
}
