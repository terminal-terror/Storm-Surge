// lib/features/jobs/pages/job_details_page.dart

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_application_1/core/constants/map_constants.dart';
import 'package:flutter_application_1/ui/widgets/app_avatar.dart';
import 'package:flutter_application_1/ui/widgets/app_card.dart';
import 'package:flutter_application_1/ui/widgets/status_chip.dart';
import 'package:flutter_application_1/views/shell_scaffold_page.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../messages/pages/chat_page.dart';
import '../../messages/models/conversation.dart';
import '../../profile/pages/contractor_public_profile_page.dart';
import '../models/job.dart';
import 'edit_job_request_page.dart';
import 'leave_feedback_page.dart';

class JobDetailsPage extends StatefulWidget {
  final Job job;
  final String role; // 'client' or 'contractor'

  const JobDetailsPage({
    super.key,
    required this.job,
    required this.role,
  });

  @override
  State<JobDetailsPage> createState() => _JobDetailsPageState();
}

class _JobDetailsPageState extends State<JobDetailsPage> {
  GoogleMapController? _mapController;

  late Job _job;

  LatLng? _jobLatLng;
  bool _loadingMap = true;

  bool _checkingReview = true;
  bool _hasReview = false;

  bool _busy = false; // prevents double taps

  // --- Contractor info (shown to client once job is accepted) ---
  bool _loadingContractor = false;
  String? _contractorError;
  Map<String, dynamic>? _contractorBase; // profiles
  Map<String, dynamic>? _contractorProfile; // contractor_profiles

  // ---------------------------------------
  // Storm Surge BACKEND-driven dispatch state
  // ---------------------------------------
  // Must match your backend dispatcher timeout
  static const int kBackendTimeoutSeconds = 300; // 5 minutes

  RealtimeChannel? _jobChannel;

  double _stormRadiusMiles = kStormSurgeStartRadiusMiles;
  DateTime? _lastBlastAt;
  int _blastCount = 0;
  bool _maxRadiusReached = false;

  Timer? _countdownTimer;
  Duration _timeUntilNextWave = Duration.zero;

  // ---------------------------
  // Option A: simple polling
  // ---------------------------
  Timer? _pollTimer;
  static const Duration _pollInterval = Duration(seconds: 12);

  // --- Contractor pins on map ---
  bool _loadingContractorPins = false;
  String? _contractorPinsError;
  final List<_ContractorPinRow> _allContractorPins = [];

  @override
  void initState() {
    super.initState();
    _job = widget.job;

    _initMap();

    // Pull latest row (includes dispatch fields)
    unawaited(_reloadJob());

    // Option A: Polling (fastest)
    _startPollingJobRow();

    // OPTIONAL: You can keep realtime too (best UX). If you want polling-only,
    // comment out the next line.
    _subscribeToJobRow(_job.id);

    _startCountdownTicker();

    unawaited(_loadContractorInfo());
    _checkIfReviewed();

    // Load pins once we have job coords
    unawaited(_loadContractorPins());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _countdownTimer?.cancel();
    _mapController?.dispose();

    if (_jobChannel != null) {
      Supabase.instance.client.removeChannel(_jobChannel!);
      _jobChannel = null;
    }

    super.dispose();
  }

  // ---------------------------
  // Option A: Polling helper
  // ---------------------------
  void _startPollingJobRow() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(_pollInterval, (_) async {
      await _reloadJob();
    });
  }

  // ---------------------------
  // Backend state helpers
  // ---------------------------

  void _applyDispatchStateFromRow(Map<String, dynamic> row) {
    // Support BOTH schemas:
    // - Newer approach: storm_surge_radius_miles
    // - Older approach: current_search_radius
    final radius =
        (row['storm_surge_radius_miles'] as num?)?.toDouble() ??
        (row['current_search_radius'] as num?)?.toDouble();



    final lastBlast = row['last_blast_at'] as String?;
    final blastCount = row['blast_count'];
    final maxReached = row['max_radius_reached'];

    if (!mounted) return;
    setState(() {
      if (radius != null) {
        _stormRadiusMiles = radius.clamp(
          kStormSurgeStartRadiusMiles,
          kStormSurgeMaxRadiusMiles,
        );
      } else {
        // If backend hasn’t set it yet, keep default start
        _stormRadiusMiles = kStormSurgeStartRadiusMiles;
      }

      _lastBlastAt =
          lastBlast != null ? DateTime.tryParse(lastBlast)?.toLocal() : null;

      _blastCount = blastCount is int
          ? blastCount
          : int.tryParse((blastCount ?? '0').toString()) ?? 0;

      _maxRadiusReached = maxReached == true;
    });

    _recomputeCountdown();
  }

  void _subscribeToJobRow(String jobId) {
    final supabase = Supabase.instance.client;

    // Avoid duplicate subscription
    if (_jobChannel != null) {
      supabase.removeChannel(_jobChannel!);
      _jobChannel = null;
    }

    _jobChannel = supabase.channel('repair_requests:$jobId');

    _jobChannel!
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'repair_requests',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: jobId,
          ),
          callback: (payload) {
            final newRow = payload.newRecord;
            if (newRow.isEmpty) return;

            // Update the Job model too (keeps status/contractor/etc fresh)
            try {
              final updated = Job.fromMap(Map<String, dynamic>.from(newRow));
              if (mounted) setState(() => _job = updated);
              _initMap();
            } catch (_) {
              // If your Job.fromMap doesn’t recognize some columns, ignore.
            }

            // Update backend dispatch state
            _applyDispatchStateFromRow(Map<String, dynamic>.from(newRow));

            // Pins might be affected by radius/assignment/etc
            unawaited(_loadContractorPins());
            unawaited(_loadContractorInfo());
            unawaited(_checkIfReviewed());
          },
        )
        .subscribe();
  }

  void _startCountdownTicker() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _recomputeCountdown();
    });
  }

  void _recomputeCountdown() {
    if (!mounted) return;

    if (!_job.stormSurge || _lastBlastAt == null) {
      if (_timeUntilNextWave != Duration.zero) {
        setState(() => _timeUntilNextWave = Duration.zero);
      }
      return;
    }

    final elapsed = DateTime.now().difference(_lastBlastAt!);
    final remaining = (kBackendTimeoutSeconds - elapsed.inSeconds)
        .clamp(0, kBackendTimeoutSeconds);

    final next = Duration(seconds: remaining);
    if (next.inSeconds != _timeUntilNextWave.inSeconds) {
      setState(() => _timeUntilNextWave = next);
    }
  }

  String _fmtMMSS(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  // ---------------------------
  // Data loads
  // ---------------------------

  Future<void> _reloadJob() async {
    final supabase = Supabase.instance.client;
    try {
      final row = await supabase
          .from('repair_requests')
          .select()
          .eq('id', _job.id)
          .single();

      if (!mounted) return;

      final map = Map<String, dynamic>.from(row);

      setState(() {
        _job = Job.fromMap(map);
      });

      _applyDispatchStateFromRow(map);

      _initMap();
      unawaited(_loadContractorInfo());
      unawaited(_loadContractorPins());
      unawaited(_checkIfReviewed());
    } catch (_) {
      // Non-fatal: keep showing the old data
    }
  }

  Future<void> _loadContractorInfo() async {
    final contractorId = (_job.contractorId ?? '').toString().trim();
    if (contractorId.isEmpty) {
      if (!mounted) return;
      setState(() {
        _loadingContractor = false;
        _contractorError = null;
        _contractorBase = null;
        _contractorProfile = null;
      });
      return;
    }

    final supabase = Supabase.instance.client;

    if (!mounted) return;
    setState(() {
      _loadingContractor = true;
      _contractorError = null;
    });

    try {
      final base = await supabase
          .from('profiles')
          .select('id, first_name, last_name, full_name, email, phone, role')
          .eq('id', contractorId)
          .maybeSingle();

      final contractor = await supabase
          .from('contractor_profiles')
          .select(
            'company_name, services, service_radius_miles, service_zip_codes, business_url, license_number, avatar_url',
          )
          .eq('contractor_id', contractorId)
          .maybeSingle();

      if (!mounted) return;
      setState(() {
        _contractorBase = base == null ? null : Map<String, dynamic>.from(base);
        _contractorProfile =
            contractor == null ? null : Map<String, dynamic>.from(contractor);
        _loadingContractor = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingContractor = false;
        _contractorError = e.toString();
      });
    }
  }

  void _initMap() {
    final lat = _job.latitude;
    final lng = _job.longitude;

    if (lat != null && lng != null) {
      _jobLatLng = LatLng(lat, lng);
    } else {
      _jobLatLng = null;
    }

    if (mounted) setState(() => _loadingMap = false);
  }

  Future<void> _checkIfReviewed() async {
    if (widget.role != 'client') {
      if (mounted) setState(() => _checkingReview = false);
      return;
    }

    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) {
        if (mounted) setState(() => _checkingReview = false);
        return;
      }

      final res = await Supabase.instance.client
          .from('contractor_reviews')
          .select('id')
          .eq('job_id', _job.id)
          .eq('rater_id', userId)
          .maybeSingle();

      if (!mounted) return;
      setState(() {
        _hasReview = res != null;
        _checkingReview = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _checkingReview = false);
    }
  }

  // ---------------------------
  // Contractor pins: load + build
  // ---------------------------

  Future<void> _loadContractorPins() async {
    if (_jobLatLng == null) return;

    if (!mounted) return;
    setState(() {
      _loadingContractorPins = true;
      _contractorPinsError = null;
    });

    try {
      final supabase = Supabase.instance.client;

      // IMPORTANT: include service_zip_codes because yours is TEXT (not an array)
      final rows = await supabase.from('contractor_profiles').select(
            'contractor_id, company_name, lat, lng, service_radius_miles, avatar_url, service_zip_codes',
          );

      final parsed = <_ContractorPinRow>[];

      final jobZip = (_job.zip ?? '').toString().trim();
      final zipFromAddress =
          RegExp(r'\b\d{5}\b').firstMatch((_job.address).toString())?.group(0);
      final effectiveJobZip = jobZip.isNotEmpty ? jobZip : (zipFromAddress ?? '');

      for (final r in rows) {
        final m = Map<String, dynamic>.from(r as Map);

        final id = (m['contractor_id'] ?? '').toString().trim();
        if (id.isEmpty) continue;

        final company = (m['company_name'] ?? 'Contractor').toString().trim();

        // ZIP filter
        final rawService = m['service_zip_codes'];
        final serviceZips = _parseServiceZips(rawService);

        if (effectiveJobZip.isNotEmpty && !serviceZips.contains(effectiveJobZip)) {
          continue;
        }

        // coordinates required to place a pin
        final lat = (m['lat'] as num?)?.toDouble();
        final lng = (m['lng'] as num?)?.toDouble();
        if (lat == null || lng == null) continue;

        parsed.add(
          _ContractorPinRow(
            contractorId: id,
            companyName: company.isEmpty ? 'Contractor' : company,
            lat: lat,
            lng: lng,
            serviceRadiusMiles: (m['service_radius_miles'] as num?)?.toDouble(),
            avatarUrl: (m['avatar_url'] ?? '').toString(),
          ),
        );
      }

      if (!mounted) return;
      setState(() {
        _allContractorPins
          ..clear()
          ..addAll(parsed);
        _loadingContractorPins = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingContractorPins = false;
        _contractorPinsError = e.toString();
      });
    }
  }

  Set<Marker> _buildContractorMarkers() {
    if (_jobLatLng == null) return const <Marker>{};

    final jobLat = _jobLatLng!.latitude;
    final jobLng = _jobLatLng!.longitude;

    final markers = <Marker>{};

    for (final c in _allContractorPins) {
      final distMiles = _distanceMiles(jobLat, jobLng, c.lat, c.lng);

      // If Storm Surge: use BACKEND radius.
      // Else: use each contractor's service radius (fallback to 25mi).
      final contractorRadius = (c.serviceRadiusMiles ?? 25).clamp(1, 500);
      final allowedRadius = _job.stormSurge ? _stormRadiusMiles : contractorRadius;

      if (distMiles > allowedRadius) continue;

      // If storm-surge is ON, show "normal service" vs "storm-only"
      final isStormOnly =
          _job.stormSurge && distMiles > contractorRadius && distMiles <= _stormRadiusMiles;

      final hue = isStormOnly ? BitmapDescriptor.hueOrange : BitmapDescriptor.hueAzure;

      markers.add(
        Marker(
          markerId: MarkerId('contractor_${c.contractorId}'),
          position: LatLng(c.lat, c.lng),
          icon: BitmapDescriptor.defaultMarkerWithHue(hue),
          infoWindow: InfoWindow(
            title: c.companyName,
            snippet: '${distMiles.toStringAsFixed(1)} mi away',
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ShellScaffoldPage(
                    selectedTab: ShellTab.profile,
                    child: ContractorPublicProfilePage(contractorId: c.contractorId),
                  ),
                ),
              );
            },
          ),
        ),
      );
    }

    return markers;
  }

  double _distanceMiles(double lat1, double lon1, double lat2, double lon2) {
    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);

    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);

    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    final km = earthRadiusKm * c;
    return km * 0.621371;
  }

  double _degToRad(double deg) => deg * (math.pi / 180.0);

  // ---------------------------
  // Messaging / actions
  // ---------------------------

  Future<void> _messageClient() async {
  if (_busy) return;
  setState(() => _busy = true);

  final supabase = Supabase.instance.client;
  final me = supabase.auth.currentUser?.id;

  try {
    if (me == null) throw 'Not signed in';

    final homeownerId = _job.homeownerId;
    if (homeownerId.isEmpty) {
      throw 'No homeowner found for this job.';
    }

    final contractorId = me;

    // Threads are stored in `chat_threads`
    final existing = await supabase
        .from('chat_threads')
        .select('*')
        .eq('request_id', _job.id)
        .eq('homeowner_id', homeownerId)
        .eq('contractor_id', contractorId)
        .maybeSingle();

    final Map<String, dynamic> threadRow;
    if (existing != null) {
      threadRow = Map<String, dynamic>.from(existing);
    } else {
      final inserted = await supabase.from('chat_threads').insert({
        'request_id': _job.id,
        'homeowner_id': homeownerId,
        'contractor_id': contractorId,
      }).select('*').single();

      threadRow = Map<String, dynamic>.from(inserted);
    }

    final thread = ChatThread.fromRow(
      threadRow,
      requestTitle: _job.title,
    );

    if (!mounted) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ShellScaffoldPage(
          selectedTab: ShellTab.messages,
          child: ChatPage(thread: thread),
        ),
      ),
    );
  } catch (e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not open chat: $e')),
    );
  } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
}

  Future<void> _messageContractor() async {
  if (_busy) return;
  setState(() => _busy = true);

  final supabase = Supabase.instance.client;
  final me = supabase.auth.currentUser?.id;

  try {
    if (me == null) throw 'Not signed in';

    final contractorId = (_job.contractorId ?? '').toString().trim();
    if (contractorId.isEmpty) throw 'No contractor assigned yet.';

    final homeownerId = _job.homeownerId;
    if (homeownerId.isEmpty) throw 'No homeowner found for this job.';

    // Threads are stored in `chat_threads`
    final existing = await supabase
        .from('chat_threads')
        .select('*')
        .eq('request_id', _job.id)
        .eq('homeowner_id', homeownerId)
        .eq('contractor_id', contractorId)
        .maybeSingle();

    final Map<String, dynamic> threadRow;
    if (existing != null) {
      threadRow = Map<String, dynamic>.from(existing);
    } else {
      final inserted = await supabase.from('chat_threads').insert({
        'request_id': _job.id,
        'homeowner_id': homeownerId,
        'contractor_id': contractorId,
      }).select('*').single();

      threadRow = Map<String, dynamic>.from(inserted);
    }

    final thread = ChatThread.fromRow(
      threadRow,
      requestTitle: _job.title,
    );

    if (!mounted) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ShellScaffoldPage(
          selectedTab: ShellTab.messages,
          child: ChatPage(thread: thread),
        ),
      ),
    );
  } catch (e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not open chat: $e')),
    );
  } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
}

  Future<void> _acceptJob() async {
    if (_busy) return;
    setState(() => _busy = true);

    final supabase = Supabase.instance.client;
    final me = supabase.auth.currentUser?.id;

    try {
      if (me == null) throw 'Not signed in';

      await supabase
          .from('repair_requests')
          .update({
            'contractor_id': me,
            'status': 'in_progress',
          })
          .eq('id', _job.id)
          .isFilter('contractor_id', null);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Job accepted')),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not accept job: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _markJobComplete() async {
    if (_busy) return;
    setState(() => _busy = true);

    final supabase = Supabase.instance.client;

    try {
      final me = supabase.auth.currentUser?.id;
      if (me == null) throw 'Not signed in';

      await supabase.from('repair_requests').update({
        'status': 'completed',
      }).eq('id', _job.id);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Job marked complete')),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not mark complete: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ---------------------------
  // UI
  // ---------------------------

  @override
  Widget build(BuildContext context) {
    final job = _job;

    final canMessageClient =
        widget.role == 'contractor' && job.homeownerId.isNotEmpty;

    final canAccept = widget.role == 'contractor' &&
        (job.contractorId == null || job.contractorId!.isEmpty) &&
        job.status == JobStatus.open;

    final canComplete =
        widget.role == 'client' && job.status != JobStatus.completed;

    final canEdit = widget.role == 'client' &&
        (Supabase.instance.client.auth.currentUser?.id == job.homeownerId) &&
        (job.contractorId == null || job.contractorId!.isEmpty) &&
        (job.status == JobStatus.open || job.status == JobStatus.awaitingApproval);

    final canMessageContractor = widget.role == 'client' &&
        (job.contractorId ?? '').toString().trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Job Details'),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () async {
              await _reloadJob();
              await _loadContractorPins();
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _info('Title', job.title),
          _info('Description', job.description),
          _photosSection(job.photoUrls),
          _info('Address', job.address),

          if ((job.propertyType ?? '').trim().isNotEmpty)
            _info('Property Type', job.propertyType!.trim()),
          if ((job.unit ?? '').trim().isNotEmpty)
            _info('Apartment / Unit', job.unit!.trim()),

          _info('Status', job.status.name),

          if (job.stormSurge)
            AppCard(
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _maxRadiusReached
                          ? 'Storm Surge: max radius reached'
                          : 'Storm Surge: ${_stormRadiusMiles.toStringAsFixed(0)} mi • wave $_blastCount • next in ${_fmtMMSS(_timeUntilNextWave)}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),

          if (widget.role == 'client') _contractorInfoSection(job),

          _info('Urgency', job.urgency),
          _info('Category', job.damageType),
          _info('Deadline', job.deadline),

          const SizedBox(height: 12),
          _buildMap(),
          const SizedBox(height: 20),

          if (canMessageClient)
            ElevatedButton.icon(
              icon: const Icon(Icons.chat),
              label: Text(_busy ? 'Opening…' : 'Message Client'),
              onPressed: _busy ? null : _messageClient,
            ),

          if (canMessageContractor) ...[
            ElevatedButton.icon(
              icon: const Icon(Icons.chat_bubble_outline),
              label: Text(_busy ? 'Opening…' : 'Message Contractor'),
              onPressed: _busy ? null : _messageContractor,
            ),
            const SizedBox(height: 12),
          ],

          if (canMessageClient) const SizedBox(height: 12),

          if (canEdit)
            ElevatedButton.icon(
              icon: const Icon(Icons.edit),
              label: Text(_busy ? 'Opening…' : 'Edit Request'),
              onPressed: _busy
                  ? null
                  : () async {
                      final updated = await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => EditJobRequestPage(job: job),
                        ),
                      );

                      if (updated == true) {
                        await _reloadJob();
                      }
                    },
            ),

          if (canEdit) const SizedBox(height: 12),

          if (canAccept)
            ElevatedButton.icon(
              icon: const Icon(Icons.check_circle),
              label: Text(_busy ? 'Accepting…' : 'Accept Job'),
              onPressed: _busy ? null : _acceptJob,
            ),

          if (canAccept) const SizedBox(height: 12),

          if (canComplete)
            ElevatedButton.icon(
              icon: const Icon(Icons.done_all),
              label: Text(_busy ? 'Saving…' : 'Mark Complete'),
              onPressed: _busy ? null : _markJobComplete,
            ),

          const SizedBox(height: 12),

          if (widget.role == 'client' &&
              job.status == JobStatus.completed &&
              (job.contractorId ?? '').isNotEmpty)
            _checkingReview
                ? const Center(child: CircularProgressIndicator())
                : _hasReview
                    ? const Text(
                        'You have already left feedback for this job.',
                        style: TextStyle(color: Colors.grey),
                      )
                    : ElevatedButton.icon(
                        icon: const Icon(Icons.rate_review),
                        label: const Text('Leave Feedback'),
                        onPressed: () async {
                          final submitted = await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => LeaveFeedbackPage(
                                jobId: job.id,
                                contractorId: job.contractorId!,
                                jobTitle: job.title,
                              ),
                            ),
                          );

                          if (submitted == true) {
                            _checkIfReviewed();
                          }
                        },
                      ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  String _val(dynamic v, {String fallback = '—'}) {
    final s = (v ?? '').toString().trim();
    return s.isEmpty ? fallback : s;
  }

  List<String> _splitServices(dynamic v) {
    final s = (v ?? '').toString().trim();
    if (s.isEmpty) return [];
    return s
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  Widget _contractorInfoSection(Job job) {
    final contractorId = (job.contractorId ?? '').toString().trim();

    if (contractorId.isEmpty) {
      return Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: const [
              Icon(Icons.person_outline),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'No contractor has accepted this job yet.',
                  style: TextStyle(color: Colors.black54),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_loadingContractor) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 12),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_contractorError != null) {
      return Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Contractor',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 8),
              const Text(
                'Could not load contractor info.',
                style: TextStyle(color: Colors.red),
              ),
              const SizedBox(height: 8),
              Text(
                _contractorError!,
                style: const TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _loadContractorInfo,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final company = _val(_contractorProfile?['company_name'], fallback: '');
    final services = _splitServices(_contractorProfile?['services']);
    final phone = _val(_contractorBase?['phone']);
    final email = _val(_contractorBase?['email']);

    final fullName = _val(
      _contractorBase?['full_name'],
      fallback:
          '${_val(_contractorBase?['first_name'], fallback: '')} ${_val(_contractorBase?['last_name'], fallback: '')}'
              .trim(),
    );

    final headline = company.isNotEmpty ? company : fullName;

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AppAvatar(
                  radius: 20,
                  imageUrl: (_contractorProfile?['avatar_url'] ?? '').toString(),
                  fallbackText:
                      headline.isNotEmpty ? headline[0].toUpperCase() : 'C',
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        headline.isNotEmpty ? headline : 'Contractor',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w900),
                      ),
                      if (company.isNotEmpty && fullName.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          fullName,
                          style: const TextStyle(color: Colors.black54),
                        ),
                      ],
                    ],
                  ),
                ),
                OutlinedButton(
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ShellScaffoldPage(
                          selectedTab: ShellTab.profile,
                          child: ContractorPublicProfilePage(
                            contractorId: contractorId,
                          ),
                        ),
                      ),
                    );
                  },
                  child: const Text('View'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (phone != '—') _info('Phone', phone),
            if (email != '—') _info('Email', email),
            if (services.isNotEmpty) ...[
              const Text(
                'Services',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: services.map((s) => Chip(label: Text(s))).toList(),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }

  Set<Circle> _buildCircles() {
    if (_jobLatLng == null) return const <Circle>{};

    if (!_job.stormSurge) {
      return <Circle>{
        Circle(
          circleId: const CircleId('default-search-radius'),
          center: _jobLatLng!,
          radius: kDefaultSearchRadiusMeters,
          strokeWidth: 2,
          strokeColor: Colors.blue.withValues(alpha: 0.65),
          fillColor: Colors.blue.withValues(alpha: 0.10),
          zIndex: 1,
        ),
      };
    }

    return <Circle>{
      Circle(
        circleId: const CircleId('storm-surge-radius'),
        center: _jobLatLng!,
        radius: milesToMeters(_stormRadiusMiles),
        strokeWidth: 2,
        strokeColor: Colors.red.withValues(alpha: 0.70),
        fillColor: Colors.red.withValues(alpha: 0.08),
        zIndex: 1,
      ),
    };
  }

  Widget _buildMap() {
    if (_loadingMap) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_jobLatLng == null) {
      return const Text(
        'No map available for this job (no coordinates saved).',
        style: TextStyle(color: Colors.grey),
      );
    }

    final contractorMarkers = _buildContractorMarkers();

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 280,
        child: Stack(
          children: [
            GoogleMap(
              initialCameraPosition: CameraPosition(
                target: _jobLatLng!,
                zoom: 11.5,
              ),
              markers: {
                Marker(
                  markerId: const MarkerId('job'),
                  position: _jobLatLng!,
                  infoWindow: const InfoWindow(title: 'Job Location'),
                ),
                ...contractorMarkers,
              },
              circles: _buildCircles(),
              zoomControlsEnabled: false,
              myLocationButtonEnabled: false,
              onMapCreated: (c) => _mapController = c,
            ),
            Positioned(
              left: 10,
              top: 10,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [
                    BoxShadow(
                      blurRadius: 10,
                      offset: Offset(0, 4),
                      color: Colors.black12,
                    ),
                  ],
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.location_pin, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        _loadingContractorPins
                            ? 'Loading contractors…'
                            : _contractorPinsError != null
                                ? 'Pins failed'
                                : '${contractorMarkers.length} contractor(s)',
                        style: const TextStyle(fontSize: 12),
                      ),
                      if (_contractorPinsError != null) ...[
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: _loadContractorPins,
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(Icons.refresh, size: 16),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _photosSection(List<String> urls) {
    if (urls.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Photos',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 120,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: urls.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                final u = urls[i];
                return InkWell(
                  onTap: () => _openPhotoViewer(urls, initialIndex: i),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Image.network(
                        u,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          alignment: Alignment.center,
                          width: 120,
                          height: 120,
                          child: const Icon(Icons.broken_image),
                        ),
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return Container(
                            alignment: Alignment.center,
                            width: 120,
                            height: 120,
                            child: const CircularProgressIndicator(),
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _openPhotoViewer(List<String> urls, {required int initialIndex}) {
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          insetPadding: const EdgeInsets.all(12),
          child: SizedBox(
            width: double.infinity,
            height: MediaQuery.of(context).size.height * 0.75,
            child: PageView.builder(
              controller: PageController(initialPage: initialIndex),
              itemCount: urls.length,
              itemBuilder: (context, i) {
                return InteractiveViewer(
                  child: Image.network(
                    urls[i],
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Center(
                      child: Icon(Icons.broken_image, size: 48),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _info(String label, dynamic value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty) return const SizedBox.shrink();

    if (label.toLowerCase() == 'status') {
      return AppCard(
        child: Row(
          children: [
            Text('Status', style: Theme.of(context).textTheme.labelMedium),
            const Spacer(),
            StatusChip(
              label: text.replaceAll('_', ' '),
              icon: Icons.circle,
            ),
          ],
        ),
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 6),
          Text(text, style: Theme.of(context).textTheme.bodyLarge),
        ],
      ),
    );
  }

  List<String> _parseServiceZips(dynamic raw) {
    if (raw == null) return [];

    if (raw is List) {
      return raw
          .map((e) => e.toString().trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }

    final text = raw.toString();
    final matches = RegExp(r'\b\d{5}\b').allMatches(text);
    return matches.map((m) => m.group(0)!).toSet().toList();
  }
}

class _ContractorPinRow {
  final String contractorId;
  final String companyName;
  final double lat;
  final double lng;
  final double? serviceRadiusMiles;
  final String avatarUrl;

  _ContractorPinRow({
    required this.contractorId,
    required this.companyName,
    required this.lat,
    required this.lng,
    required this.serviceRadiusMiles,
    required this.avatarUrl,
  });
}
