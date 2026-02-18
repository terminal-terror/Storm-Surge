import 'package:supabase_flutter/supabase_flutter.dart';

class RepairRequestService {
  static Future<List<Map<String, dynamic>>> fetchAllOpenJobs() async {
    final supabase = Supabase.instance.client;

    final response = await supabase
        .from('repair_requests')
        .select()
        .eq('status', 'open')
        .filter('contractor_id', 'is', null) // unassigned
        .order('storm_surge', ascending: false)
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }
}
