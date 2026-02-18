import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_application_1/features/jobs/models/job.dart';
import 'package:flutter_application_1/features/jobs/pages/job_details_page.dart';
import 'package:flutter_application_1/features/jobs/pages/contractor_jobs_map_page.dart';
import 'package:flutter_application_1/features/jobs/widgets/job_list_tile.dart';

class JobsPage extends StatefulWidget {
  final String role; // 'client' or 'contractor'
  const JobsPage({super.key, required this.role});

  @override
  State<JobsPage> createState() => _JobsPageState();
}

class _JobsPageState extends State<JobsPage> {
  final _db = Supabase.instance.client;

  bool _loading = true;
  String? _error;

  // Contractor lists
  List<Job> _myJobs = [];
  List<Job> _availableJobs = [];

  // Client list
  List<Job> _clientJobs = [];

  // Filters
  JobStatus? _contractorMyJobsFilter; // null = all
  JobStatus? _clientFilter; // null = all

  // Storm surge preferences (from contractor profile)
  bool _stormSurgeOptIn = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final user = _db.auth.currentUser;
      if (user == null) {
        throw Exception('Not logged in');
      }

      if (widget.role == 'contractor') {
        // 0) Load contractor storm surge preference (fixes your column names)
        final profile = await _db
            .from('contractor_profiles')
            .select('storm_surge_opt_in, lat, lng, service_radius_miles')
            .eq('contractor_id', user.id)
            .maybeSingle();

        _stormSurgeOptIn = profile?['storm_surge_opt_in'] == true;

        // 1) My jobs (assigned to me) — keep your existing query
        final myRows = await _db
            .from('repair_requests')
            .select('''
              id, title, description, address, status, created_at,
              property_type, unit,
              homeowner_id, contractor_id, damage_type, urgency,
              priority_category, deadline,
              storm_surge,
              photo_urls,
              latitude, longitude, zip, place_id
            ''')
            .eq('contractor_id', user.id)
            .order('created_at', ascending: false);

        _myJobs = (myRows as List)
            .map((r) => Job.fromMap(r as Map<String, dynamic>))
            .toList();

        // 2) Available jobs (PostGIS) — NEW
        //
        // This replaces ALL zip filtering and widening logic.
        // The DB decides visibility using ST_DWithin and service_radius_miles.
        final res = await _db.rpc(
          'jobs_for_contractor',
          params: {'p_contractor_id': user.id},
        );

        final rows = (res as List).cast<Map<String, dynamic>>();

        _availableJobs = rows.map((r) {
          final m = Map<String, dynamic>.from(r);

          // Your RPC returns job_id; your Job model expects id.
          if (m.containsKey('job_id') && !m.containsKey('id')) {
            m['id'] = m['job_id'];
          }

          // If your Job model expects storm_surge (not is_storm_surge), map it.
          if (m.containsKey('is_storm_surge') && !m.containsKey('storm_surge')) {
            m['storm_surge'] = m['is_storm_surge'];
          }

          // If your RPC doesn't include latitude/longitude yet, Job.fromMap should still work
          // as long as those fields are optional in the model.

          return Job.fromMap(m);
        }).toList();
      } else {
        // Client: show only their jobs (unchanged)
        final rows = await _db
            .from('repair_requests')
            .select('''
              id, title, description, address, status, created_at,
              property_type, unit,
              homeowner_id, contractor_id, damage_type, urgency,
              priority_category, deadline,
              storm_surge,
              photo_urls,
              latitude, longitude, zip, place_id
            ''')
            .eq('homeowner_id', user.id)
            .order('created_at', ascending: false);

        _clientJobs = (rows as List)
            .map((r) => Job.fromMap(r as Map<String, dynamic>))
            .toList();
      }

      if (!mounted) return;
      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  List<Job> _applyStatusFilter(List<Job> jobs, JobStatus? filter) {
    if (filter == null) return jobs;
    return jobs.where((j) => j.status == filter).toList();
  }

  @override
  Widget build(BuildContext context) {
    final myJobsFiltered = _applyStatusFilter(_myJobs, _contractorMyJobsFilter);
    final clientJobsFiltered = _applyStatusFilter(_clientJobs, _clientFilter);

    return _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(_error!, style: const TextStyle(color: Colors.red)),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (widget.role == 'contractor') ...[
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Available Jobs',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Map view',
                              icon: const Icon(Icons.map_outlined),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ContractorJobsMapPage(
                                      myJobs: _myJobs,
                                      availableJobs: _availableJobs,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        if (_stormSurgeOptIn)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 8),
                            child: Text(
                              'Storm Surge opt-in enabled. (Visibility handled by PostGIS)',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),

                        if (_availableJobs.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Text('No available jobs right now.'),
                          )
                        else
                          ..._availableJobs.map(
                            (job) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: JobListTile(
                                job: job,
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => JobDetailsPage(
                                        job: job,
                                        role: widget.role,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),

                        const SizedBox(height: 24),

                        const Text(
                          'My Jobs',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),

                        DropdownButton<JobStatus?>(
                          value: _contractorMyJobsFilter,
                          isExpanded: true,
                          hint: const Text('Filter my jobs (all)'),
                          items: const [
                            DropdownMenuItem<JobStatus?>(
                              value: null,
                              child: Text('All'),
                            ),
                            DropdownMenuItem<JobStatus?>(
                              value: JobStatus.open,
                              child: Text('Open'),
                            ),
                            DropdownMenuItem<JobStatus?>(
                              value: JobStatus.accepted,
                              child: Text('Accepted'),
                            ),
                            DropdownMenuItem<JobStatus?>(
                              value: JobStatus.inProgress,
                              child: Text('In Progress'),
                            ),
                            DropdownMenuItem<JobStatus?>(
                              value: JobStatus.completed,
                              child: Text('Completed'),
                            ),
                            DropdownMenuItem<JobStatus?>(
                              value: JobStatus.cancelled,
                              child: Text('Cancelled'),
                            ),
                          ],
                          onChanged: (v) => setState(() => _contractorMyJobsFilter = v),
                        ),

                        const SizedBox(height: 8),

                        if (myJobsFiltered.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Text('No jobs assigned to you yet.'),
                          )
                        else
                          ...myJobsFiltered.map(
                            (job) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: JobListTile(
                                job: job,
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => JobDetailsPage(
                                        job: job,
                                        role: widget.role,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                      ] else ...[
                        const Text(
                          'My Job Requests',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),

                        DropdownButton<JobStatus?>(
                          value: _clientFilter,
                          isExpanded: true,
                          hint: const Text('Filter jobs (all)'),
                          items: const [
                            DropdownMenuItem<JobStatus?>(
                              value: null,
                              child: Text('All'),
                            ),
                            DropdownMenuItem<JobStatus?>(
                              value: JobStatus.open,
                              child: Text('Open'),
                            ),
                            DropdownMenuItem<JobStatus?>(
                              value: JobStatus.awaitingApproval,
                              child: Text('Awaiting Approval'),
                            ),
                            DropdownMenuItem<JobStatus?>(
                              value: JobStatus.accepted,
                              child: Text('Accepted'),
                            ),
                            DropdownMenuItem<JobStatus?>(
                              value: JobStatus.inProgress,
                              child: Text('In Progress'),
                            ),
                            DropdownMenuItem<JobStatus?>(
                              value: JobStatus.completed,
                              child: Text('Completed'),
                            ),
                            DropdownMenuItem<JobStatus?>(
                              value: JobStatus.cancelled,
                              child: Text('Cancelled'),
                            ),
                          ],
                          onChanged: (v) => setState(() => _clientFilter = v),
                        ),

                        const SizedBox(height: 8),

                        if (clientJobsFiltered.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Text('No job requests yet.'),
                          )
                        else
                          ...clientJobsFiltered.map(
                            (job) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: JobListTile(
                                job: job,
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => JobDetailsPage(
                                        job: job,
                                        role: widget.role,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                );
  }
}
