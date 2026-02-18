import 'package:flutter/material.dart';
import 'package:flutter_application_1/features/jobs/models/job.dart';

class ContractorJobsMapPage extends StatelessWidget {
  final List<Job> myJobs;
  final List<Job> availableJobs;

  const ContractorJobsMapPage({
    super.key,
    required this.myJobs,
    required this.availableJobs,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Jobs Map')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Available Jobs',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (availableJobs.isEmpty)
            const Text('No available jobs to show.')
          else
            ...availableJobs.map(
              (j) => Card(
                child: ListTile(
                  title: Text(j.title),
                  subtitle: Text(
                    [
                      if (j.address.isNotEmpty) j.address,
                      if ((j.zip ?? '').isNotEmpty) 'ZIP: ${j.zip}',
                      if (j.stormSurge) 'Storm Surge',
                    ].join(' • '),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 24),
          const Text(
            'My Jobs',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (myJobs.isEmpty)
            const Text('No assigned jobs to show.')
          else
            ...myJobs.map(
              (j) => Card(
                child: ListTile(
                  title: Text(j.title),
                  subtitle: Text(
                    [
                      if (j.address.isNotEmpty) j.address,
                      if ((j.zip ?? '').isNotEmpty) 'ZIP: ${j.zip}',
                      j.status.name,
                    ].join(' • '),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
