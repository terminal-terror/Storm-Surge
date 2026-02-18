
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LeaveFeedbackPage extends StatefulWidget {
  final String jobId;
  final String contractorId;
  final String jobTitle;

  const LeaveFeedbackPage({
    super.key,
    required this.jobId,
    required this.contractorId,
    required this.jobTitle,
  });

  @override
  State<LeaveFeedbackPage> createState() => _LeaveFeedbackPageState();
}

class _LeaveFeedbackPageState extends State<LeaveFeedbackPage> {
  int _rating = 5;
  bool _submitting = false;
  final TextEditingController _commentController = TextEditingController();

  Future<void> _submitFeedback() async {
    setState(() => _submitting = true);

    try {
      await Supabase.instance.client.from('contractor_reviews').insert({
        'job_id': widget.jobId,
        'contractor_id': widget.contractorId,
        'homeowner_id': Supabase.instance.client.auth.currentUser!.id,
        'rating': _rating,
        'review_text': _commentController.text.trim(),
      });


      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      debugPrint('REVIEW INSERT ERROR: $e');
      
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to submit feedback: $e')),
      );
}

  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Leave Feedback')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(widget.jobTitle,
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          const Text('Rating', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Row(
            children: List.generate(5, (i) {
              final star = i + 1;
              return IconButton(
                onPressed:
                    _submitting ? null : () => setState(() => _rating = star),
                icon: Icon(
                  star <= _rating ? Icons.star : Icons.star_border,
                  color: star <= _rating ? Colors.amber : null,
                ),
              );
            }),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _commentController,
            enabled: !_submitting,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Comment (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _submitting ? null : _submitFeedback,
            child: _submitting
                ? const CircularProgressIndicator()
                : const Text('Submit Feedback'),
          ),
        ],
      ),
    );
  }
}
