// lib/core/constants/map_constants.dart
//
// Shared map/search-radius constants used across the app.
// Keep these in one place so map UI + backend filtering can stay consistent.

/// Default search radius for NON–Storm Surge jobs (miles).
const double kDefaultSearchRadiusMiles = 25;

/// Conversion factor for Google Maps (meters per mile).
const double kMetersPerMile = 1609.34;

/// Default search radius in meters (Google Maps / PostGIS-friendly).
const double kDefaultSearchRadiusMeters =
    kDefaultSearchRadiusMiles * kMetersPerMile;

/// Storm Surge expanding-radius behavior.
/// Start at the default radius and expand outward over time.
const double kStormSurgeStartRadiusMiles = kDefaultSearchRadiusMiles;

/// How many miles to add each step while Storm Surge is active.
const double kStormSurgeRadiusStepMiles = 10;

/// Maximum radius cap for Storm Surge (miles).
const double kStormSurgeMaxRadiusMiles = 100;

/// How often the Storm Surge radius expands.
const int kStormSurgeStepSeconds = 8;

/// Helper: convert miles to meters (Google Maps uses meters).
double milesToMeters(double miles) => miles * kMetersPerMile;
