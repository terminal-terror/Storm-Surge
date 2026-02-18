// Reusable UI widget for rendering a job row/tile consistently (title, status, etc.)

import 'package:flutter/material.dart';
import 'package:flutter_application_1/features/jobs/models/job.dart';

class JobListTile extends StatelessWidget {
  final Job job;
  final VoidCallback? onTap;

  const JobListTile({
    super.key,
    required this.job,
    this.onTap,
  });

  Color _statusColor(JobStatus status) {
    switch (status) {
      case JobStatus.open:
        return Colors.green;
      case JobStatus.awaitingApproval:
        return Colors.orange;
      case JobStatus.active:
        return Colors.blue;
      case JobStatus.accepted:
        return Colors.blueGrey;
      case JobStatus.inProgress:
        return Colors.indigo;
      case JobStatus.completed:
        return Colors.grey;
      case JobStatus.cancelled:
        return Colors.red;
      case JobStatus.unknown:
        return Colors.black45;
    }
  }

  String _statusText(JobStatus status) {
    switch (status) {
      case JobStatus.open:
        return 'Open';
      case JobStatus.awaitingApproval:
        return 'Awaiting Approval';
      case JobStatus.active:
        return 'Active';
      case JobStatus.accepted:
        return 'Accepted';
      case JobStatus.inProgress:
        return 'In Progress';
      case JobStatus.completed:
        return 'Completed';
      case JobStatus.cancelled:
        return 'Cancelled';
      case JobStatus.unknown:
        return 'Unknown';
    }
  }

  IconData _statusIcon(JobStatus status) {
    switch (status) {
      case JobStatus.open:
        return Icons.lock_open;
      case JobStatus.awaitingApproval:
        return Icons.hourglass_top;
      case JobStatus.active:
        return Icons.play_circle_outline;
      case JobStatus.accepted:
        return Icons.check_circle_outline;
      case JobStatus.inProgress:
        return Icons.build_circle_outlined;
      case JobStatus.completed:
        return Icons.check_circle;
      case JobStatus.cancelled:
        return Icons.cancel;
      case JobStatus.unknown:
        return Icons.help_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(job.status);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      elevation: 2,
      child: ListTile(
        onTap: onTap,
        leading: Icon(_statusIcon(job.status), color: color),
        title: Text(job.title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (job.description.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  job.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            const SizedBox(height: 6),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(_statusIcon(job.status), size: 14, color: color),
                      const SizedBox(width: 4),
                      Text(
                        _statusText(job.status),
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(_formatDate(job.createdAt), style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }

  String _formatDate(DateTime date) => '${date.month}/${date.day}/${date.year}';
}
