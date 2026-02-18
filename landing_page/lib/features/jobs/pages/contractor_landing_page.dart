import 'package:flutter/material.dart';
import 'package:flutter_application_1/ui/app_theme.dart';

/// Home screen for CONTRACTOR accounts.
///
/// Contractors typically want to browse and accept jobs.
class ContractorLandingPage extends StatelessWidget {
  final VoidCallback onBrowseJobs;

  const ContractorLandingPage({
    super.key,
    required this.onBrowseJobs,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final contentWidth = width >= 900 ? 900.0 : (width >= 600 ? 600.0 : width);

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFEAF2FF),
            Color(0xFFF7FAFF),
          ],
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: contentWidth),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: _HeroCard(onBrowseJobs: onBrowseJobs),
          ),
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final VoidCallback onBrowseJobs;

  const _HeroCard({required this.onBrowseJobs});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 42),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 30,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Find jobs. Get paid. No hassle.',
            textAlign: TextAlign.center,
            style: t.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w900,
              color: AppTheme.textDark,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Browse open requests in your area and accept work in minutes.',
            textAlign: TextAlign.center,
            style: t.textTheme.bodyMedium?.copyWith(
              color: AppTheme.muted,
              fontSize: 16,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 26),

          // Primary CTA (gradient)
          SizedBox(
            width: double.infinity,
            height: 64,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [AppTheme.blueB, AppTheme.blueA],
                ),
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.blueA.withValues(alpha: 0.28),
                    blurRadius: 24,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: ElevatedButton(
                onPressed: onBrowseJobs,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: const StadiumBorder(),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Text(
                      'Browse Jobs',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.2,
                      ),
                    ),
                    SizedBox(width: 10),
                    Icon(Icons.chevron_right_rounded, size: 26),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Secondary action
          OutlinedButton.icon(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Coming soon: availability & service radius settings.'),
                ),
              );
            },
            icon: const Icon(Icons.tune),
            label: const Text(''),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.blueA,
              side: BorderSide(color: AppTheme.blueA.withValues(alpha: 0.35)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              textStyle: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}
