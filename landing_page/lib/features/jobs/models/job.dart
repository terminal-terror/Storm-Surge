enum JobStatus {
  unknown,
  open,
  awaitingApproval,
  accepted,
  active,
  inProgress,
  completed,
  cancelled,
}

class Job {
  final String id;

  // Ownership
  final String homeownerId;
  final String? contractorId;

  // Core info
  final String title;
  final String description;
  final String address;

  // Zip
  final String? zip;

  // Location
  final double? latitude;
  final double? longitude;

  // Property details
  final String? propertyType; // House / Apartment / Commercial
  final String? unit;         // Apt 2B, Unit 301, etc.

  // Status
  final JobStatus status;
  final String urgency;
  final String damageType;

  // Storm surge
  final bool stormSurge;
  final String? priorityCategory;

  // Extras
  final String? accessNotes;
  final String? deadline;

  final List<String> photoUrls;

  final DateTime createdAt;

  Job({
    required this.id,
    required this.homeownerId,
    this.contractorId,
    required this.title,
    required this.description,
    required this.address,
    this.zip,
    this.latitude,
    this.longitude,
    this.propertyType,
    this.unit,
    required this.status,
    required this.urgency,
    required this.damageType,
    required this.stormSurge,
    this.priorityCategory,
    this.accessNotes,
    this.deadline,
    required this.photoUrls,
    required this.createdAt,
  });

  // ---------------------------
  // Helpers
  // ---------------------------

  static JobStatus _parseStatus(dynamic v) {
    final s = (v ?? '').toString().trim().toLowerCase();

    switch (s) {
      case 'open':
        return JobStatus.open;
      case 'awaitingapproval':
      case 'awaiting_approval':
        return JobStatus.awaitingApproval;
      case 'accepted':
        return JobStatus.accepted;
      case 'active':
        return JobStatus.active;
      case 'inprogress':
      case 'in_progress':
        return JobStatus.inProgress;
      case 'completed':
        return JobStatus.completed;
      case 'cancelled':
        return JobStatus.cancelled;
      default:
        return JobStatus.unknown;
    }
  }

  static DateTime _parseCreatedAt(dynamic v) {
    if (v == null) return DateTime.now();
    return DateTime.tryParse(v.toString()) ?? DateTime.now();
  }

  // ---------------------------
  // Factory
  // ---------------------------

  factory Job.fromMap(Map<String, dynamic> row) {
    final rawPhotos = row['photo_urls'];
    final photos = (rawPhotos is List)
        ? rawPhotos.map((e) => e.toString()).toList()
        : <String>[];

    return Job(
      id: row['id'].toString(),
      homeownerId: row['homeowner_id']?.toString() ?? '',
      contractorId: row['contractor_id']?.toString(),

      title: row['title']?.toString() ?? '',
      description: row['description']?.toString() ?? '',
      address: row['address']?.toString() ?? '',

      zip: row['zip']?.toString(),

      latitude: row['latitude'] == null
          ? null
          : double.tryParse(row['latitude'].toString()),
      longitude: row['longitude'] == null
          ? null
          : double.tryParse(row['longitude'].toString()),

      propertyType: row['property_type']?.toString(),
      unit: row['unit']?.toString(),

      status: _parseStatus(row['status']),
      urgency: row['urgency']?.toString() ?? '',
      damageType: row['damage_type']?.toString() ?? '',

      stormSurge: row['storm_surge'] == true,
      priorityCategory: row['priority_category']?.toString(),

      accessNotes: row['access_notes']?.toString(),
      deadline: row['deadline']?.toString(),

      photoUrls: photos,
      createdAt: _parseCreatedAt(row['created_at']),
    );
  }
}
