// “Business logic” helper methods for job workflows
// Example: accept a job and create a chat thread, client approval actions,

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_application_1/features/jobs/models/job.dart';

class JobService {
  final SupabaseClient _db;

  JobService({SupabaseClient? client})
      : _db = client ?? Supabase.instance.client;

  Future<List<Job>> getOpenRepairRequests() async {
    final rows = await _db
        .from('repair_requests')
        .select()
        .eq('status', 'open')
        .order('created_at', ascending: false);

    return (rows as List)
        .map((r) => Job.fromMap(r as Map<String, dynamic>))
        .toList();
  }

  Future<List<Job>> getRepairRequestsForClient(String clientId) async {
    final rows = await _db
        .from('repair_requests')
        .select()
        .eq('homeowner_id', clientId)
        .order('created_at', ascending: false);

    return (rows as List)
        .map((r) => Job.fromMap(r as Map<String, dynamic>))
        .toList();
  }

  Future<List<Job>> getJobsForContractor(String contractorId) async {
    final rows = await _db
        .from('repair_requests')
        .select()
        .eq('contractor_id', contractorId)
        .order('created_at', ascending: false);

    return (rows as List)
        .map((r) => Job.fromMap(r as Map<String, dynamic>))
        .toList();
  }

  /// RPC: accept_job_and_create_thread(p_job_id uuid) -> uuid
  Future<String> acceptJobAndCreateThread({required String jobId}) async {
    final res = await _db.rpc(
      'accept_job_and_create_thread',
      params: {'p_job_id': jobId},
    );
    return res.toString();
  }

  /// RPC: client_approve_job(p_job_id uuid) -> void
  Future<void> clientApproveJob({required String jobId}) async {
    await _db.rpc(
      'client_approve_job',
      params: {'p_job_id': jobId},
    );
  }
}
