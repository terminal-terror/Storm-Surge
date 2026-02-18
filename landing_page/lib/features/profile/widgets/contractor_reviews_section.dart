import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';




class ContractorReviewsSection extends StatefulWidget {
  final String contractorId;

  const ContractorReviewsSection({super.key, required this.contractorId});

  @override
  State<ContractorReviewsSection> createState() =>
      _ContractorReviewsSectionState();
}


class _ContractorReviewsSectionState extends State<ContractorReviewsSection> {
  final _db = Supabase.instance.client;

  bool _loading = true;
  String? _error;

  double _avg = 0.0;
  int _count = 0;

  // Each review row will include an extra key: 'rater_profile'
  List<Map<String, dynamic>> _reviews = [];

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
      if (user == null) throw 'Not signed in';
      // 1) Fetch reviews written ABOUT this contractor (ratee_id = contractor)
      final rows = await Supabase.instance.client
          .from('contractor_reviews') // <-- use your real table name
          .select('id, contractor_id, homeowner_id, rating, review_text, comment, created_at')

          .eq('contractor_id', widget.contractorId)
          .order('created_at', ascending: false);

      final reviews = (rows as List).cast<Map<String, dynamic>>();

      // 2) Collect unique rater IDs
      final raterIds = reviews
          .map((r) => r['homeowner_id'])
          .where((v) => v != null)
          .map((v) => v.toString())
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList();


      // 3) Fetch rater profiles
      final Map<String, Map<String, dynamic>> raterProfiles = {};

      if (raterIds.isNotEmpty) {
        final profileRows = await _db
            .from('profiles')
            .select('id, first_name, last_name, business_name')
            .filter('id', 'in', '(${raterIds.map((e) => '"$e"').join(',')})');

        for (final p in (profileRows as List)) {
          final m = p as Map<String, dynamic>;
          final id = (m['id'] ?? '').toString();
          if (id.isNotEmpty) raterProfiles[id] = m;
        }
      }

      // 4) Enrich reviews with rater profile
      final enriched = reviews.map((r) {
        final rid = (r['homeowner_id'] ?? '').toString();
        return <String, dynamic>{
          ...r,
          'rater_profile': raterProfiles[rid],
        };
      }).toList();

      // 5) Compute average rating
      final ratings = enriched
          .map((r) => (r['rating'] as num?)?.toDouble() ?? 0.0)
          .toList();

      final count = ratings.length;
      final avg = count == 0
          ? 0.0
          : ratings.reduce((a, b) => a + b) / count.toDouble();

      if (!mounted) return;
      setState(() {
        _reviews = enriched;
        _count = count;
        _avg = avg;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Widget _stars(double value) {
    final v = value.isNaN ? 0.0 : value;
    final full = v.floor().clamp(0, 5);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final filled = i < full;
        return Icon(
          filled ? Icons.star : Icons.star_border,
          size: 18,
        );
      }),
    );
  }

  String _raterDisplayName(Map<String, dynamic> review) {
    final prof = review['rater_profile'];
    if (prof is Map<String, dynamic>) {
      final business = (prof['business_name'] ?? '').toString().trim();
      final first = (prof['first_name'] ?? '').toString().trim();
      final last = (prof['last_name'] ?? '').toString().trim();
      final name = ('$first $last').trim();

      if (business.isNotEmpty) return business;
      if (name.isNotEmpty) return name;
    }
    return 'Client';
  }

  String _formatDate(dynamic createdAt) {
    // Keep it simple & dependency-free: show raw ISO if present.
    // You can swap this later with intl for nicer formatting.
    if (createdAt == null) return '';
    return createdAt.toString();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Reviews', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 8),
            ElevatedButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Reviews', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),

          // Summary card
          Card(
            elevation: 1,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Text(
                    _avg.toStringAsFixed(1),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(width: 12),
                  _stars(_avg),
                  const Spacer(),
                  Text(
                    '$_count review${_count == 1 ? '' : 's'}',
                    style: const TextStyle(color: Colors.black54),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          if (_reviews.isEmpty)
            const Text('No reviews yet.')
          else
            ..._reviews.map((review) {
              final rating = (review['rating'] as num?)?.toInt() ?? 0;
              final comment = (review['review_text'] ?? review['comment'] ?? '')
                  .toString()
                  .trim();

              final createdAt = _formatDate(review['created_at']);
              final name = _raterDisplayName(review);

              return Card(
                elevation: 1,
                child: ListTile(
                  title: Text(name),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Row(
                        children: List.generate(5, (i) {
                          final filled = i < rating;
                          return Icon(
                            filled ? Icons.star : Icons.star_border,
                            size: 16,
                          );
                        }),
                      ),
                      if (comment.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(comment),
                      ],
                      if (createdAt.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          createdAt,
                          style: const TextStyle(
                            color: Colors.black45,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),

          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
