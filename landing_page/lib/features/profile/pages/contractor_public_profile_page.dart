import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_application_1/features/profile/pages/edit_contractor_profile_page.dart';
import 'package:flutter_application_1/features/profile/widgets/contractor_reviews_section.dart';

/// Public-facing contractor profile page.
///
/// Thumbtack-style layout goals:
/// - Controlled typography (no surprise huge text on web)
/// - Centered max-width content
/// - Header card with avatar + rating + quick stats + actions
/// - Sticky tab bar (About / Services / Reviews / Credentials)
/// - About tab with left content + right “Business info” card on wide screens
class ContractorPublicProfilePage extends StatefulWidget {
  /// Whose profile to show.
  final String contractorId;

  const ContractorPublicProfilePage({
    super.key,
    required this.contractorId,
  });

  @override
  State<ContractorPublicProfilePage> createState() =>
      _ContractorPublicProfilePageState();
}

class _ContractorPublicProfilePageState
    extends State<ContractorPublicProfilePage> {
  final supabase = Supabase.instance.client;

  // ---- Design constants ----
  static const double _kMaxContentWidth = 960;
  static const double _kCardRadius = 16;
  static const double _kBody = 14;
  static const double _kSmall = 12;
  static const double _kH1 = 22;
  static const double _kH2 = 16;

  bool _loading = true;
  String? _error;

  Map<String, dynamic>? _baseProfile; // profiles
  Map<String, dynamic>? _contractorProfile; // contractor_profiles

  double _avgRating = 0.0;
  int _reviewCount = 0;
  int _jobsCompleted = 0;

  bool get _isViewingOwnProfile {
    final me = supabase.auth.currentUser?.id;
    return me != null && me == widget.contractorId;
  }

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
      // If your RLS requires auth, keep this check.
      final viewer = supabase.auth.currentUser;
      if (viewer == null) throw Exception('User not logged in');

      // 1) Base contractor identity (NOT the viewer)
      _baseProfile = await supabase
          .from('profiles')
          .select('id, first_name, last_name, full_name, role')
          .eq('id', widget.contractorId)
          .maybeSingle();

      // 2) Contractor details
      _contractorProfile = await supabase
          .from('contractor_profiles')
          .select(
            'company_name, services, service_radius_miles, service_zip_codes, business_url, license_number, avatar_url',
          )
          .eq('contractor_id', widget.contractorId)
          .maybeSingle();

      // 3) Rating summary (avg + count)
      final reviewRows = await supabase
          .from('contractor_reviews')
          .select('rating')
          .eq('contractor_id', widget.contractorId);

      final ratings = (reviewRows as List)
          .cast<Map<String, dynamic>>()
          .map((r) => (r['rating'] as num?)?.toDouble() ?? 0.0)
          .toList();

      _reviewCount = ratings.length;
      _avgRating = _reviewCount == 0
          ? 0.0
          : ratings.reduce((a, b) => a + b) / _reviewCount.toDouble();

      // 4) “Hired X times” feel-alike: completed jobs count (best-effort)
      try {
        final completed = await supabase
            .from('repair_requests')
            .select('id')
            .eq('contractor_id', widget.contractorId)
            .eq('status', 'completed');
        _jobsCompleted = (completed as List).length;
      } catch (_) {
        _jobsCompleted = 0;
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

  String _displayName() {
    final company = _val(_contractorProfile?['company_name'], fallback: '');
    final fullName = _val(
      _baseProfile?['full_name'],
      fallback:
          '${_val(_baseProfile?['first_name'], fallback: '')} ${_val(_baseProfile?['last_name'], fallback: '')}'
              .trim(),
    );
    return company.isNotEmpty
        ? company
        : (fullName.isNotEmpty ? fullName : 'Contractor');
  }

  String _subtitleName() {
    final company = _val(_contractorProfile?['company_name'], fallback: '');
    final fullName = _val(
      _baseProfile?['full_name'],
      fallback:
          '${_val(_baseProfile?['first_name'], fallback: '')} ${_val(_baseProfile?['last_name'], fallback: '')}'
              .trim(),
    );
    if (company.isNotEmpty && fullName.isNotEmpty) return fullName;
    return '';
  }

  Future<void> _editContractorProfile() async {
    final result = await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const EditContractorProfilePage()),
    );

    if (result == true || result == null) {
      await _load();
    }
  }

  Future<void> _shareProfile() async {
    // No external share package required.
    // We’ll copy a “profile reference” string to clipboard.
    final url = _val(_contractorProfile?['business_url']);
    final shareText = url != '—' && url.isNotEmpty
        ? url
        : 'Contractor profile: ${_displayName()} (id: ${widget.contractorId})';
    await Clipboard.setData(ClipboardData(text: shareText));

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied to clipboard.')),
    );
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
          color: filled ? Colors.green.shade600 : Colors.black26,
        );
      }),
    );
  }

  String _ratingLabel(double avg) {
    if (_reviewCount == 0) return 'No reviews yet';
    if (avg >= 4.7) return 'Excellent';
    if (avg >= 4.0) return 'Great';
    if (avg >= 3.0) return 'Good';
    if (avg >= 2.0) return 'Fair';
    return 'Needs improvement';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Error:\n\n$_error',
                style: const TextStyle(color: Colors.red),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(onPressed: _load, child: const Text('Try again')),
            ],
          ),
        ),
      );
    }

    final theme = Theme.of(context);
    final avatarUrl = _val(_contractorProfile?['avatar_url'], fallback: '');
    debugPrint('avatar_url loaded on public profile = "$avatarUrl"');

    final name = _displayName();
    final subtitle = _subtitleName();

    final services = _splitServices(_contractorProfile?['services']);
    final radius = _val(_contractorProfile?['service_radius_miles']);
    final zips = _val(_contractorProfile?['service_zip_codes']);
    final url = _val(_contractorProfile?['business_url']);
    final license = _val(_contractorProfile?['license_number']);

    // Flutter Web can inherit very large OS/browser text scaling.
    // This page is a professional listing, so we keep scaling stable.
    return MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: const TextScaler.linear(1.0)),
      child: Scaffold(
        backgroundColor: Colors.grey.shade50,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _kMaxContentWidth),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: DefaultTabController(
                  length: 4,
                  child: NestedScrollView(
                    headerSliverBuilder: (context, innerBoxIsScrolled) {
                      return [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 16, bottom: 12),
                            child: _headerCard(
                              theme: theme,
                              avatarUrl: avatarUrl,
                              name: name,
                              subtitle: subtitle,
                              avgRating: _avgRating,
                              reviewCount: _reviewCount,
                              jobsCompleted: _jobsCompleted,
                              topServices: services.take(3).toList(),
                              onShare: _shareProfile,
                              onEdit: _isViewingOwnProfile
                                  ? _editContractorProfile
                                  : null,
                            ),
                          ),
                        ),

                        // Sticky tab bar
                        SliverPersistentHeader(
                          pinned: true,
                          delegate: _TabBarHeaderDelegate(
                            child: Container(
                              color: Colors.grey.shade50,
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Material(
                                elevation: innerBoxIsScrolled ? 1 : 0,
                                color: Colors.white,
                                borderRadius:
                                    BorderRadius.circular(_kCardRadius),
                                child: const TabBar(
                                  isScrollable: true,
                                  tabs: [
                                    Tab(text: 'About'),
                                    Tab(text: 'Services'),
                                    Tab(text: 'Reviews'),
                                    Tab(text: 'Credentials'),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ];
                    },
                    body: Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: TabBarView(
                        children: [
                          _aboutTab(
                            theme: theme,
                            displayName: name,
                            services: services,
                            jobsCompleted: _jobsCompleted,
                            radius: radius,
                            zips: zips,
                            hasLicense: license != '—',
                            url: url,
                          ),
                          _servicesTab(
                            theme: theme,
                            services: services,
                            radius: radius,
                            zips: zips,
                          ),
                          ContractorReviewsSection(
                              contractorId: widget.contractorId),
                          _credentialsTab(
                            theme: theme,
                            license: license,
                            url: url,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _headerCard({
    required ThemeData theme,
    required String avatarUrl,
    required String name,
    required String subtitle,
    required double avgRating,
    required int reviewCount,
    required int jobsCompleted,
    required List<String> topServices,
    required VoidCallback onShare,
    required VoidCallback? onEdit,
  }) {
    final radiusBorder = BorderRadius.circular(_kCardRadius);

    return Container(
      decoration: BoxDecoration(
        borderRadius: radiusBorder,
        boxShadow: [
          BoxShadow(
            blurRadius: 16,
            offset: const Offset(0, 6),
            color: Colors.black.withValues(alpha: 0.06),
          ),
        ],
      ),
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: radiusBorder),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 40,
                backgroundColor: Colors.grey.shade200,
                backgroundImage:
                    avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                child: avatarUrl.isNotEmpty
                    ? null
                    : Text(
                        name.isNotEmpty ? name[0].toUpperCase() : 'C',
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontSize: _kH1,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontSize: _kBody,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    _ratingRow(theme: theme, avg: avgRating, count: reviewCount),
                    const SizedBox(height: 12),

                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _statPill(
                          icon: Icons.check_circle_outline,
                          label: 'Jobs completed',
                          value: jobsCompleted > 0 ? '$jobsCompleted' : '—',
                        ),
                        if (topServices.isNotEmpty)
                          _statPill(
                            icon: Icons.home_repair_service_outlined,
                            label: 'Top services',
                            value: topServices.join(', '),
                          ),
                      ],
                    ),

                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        FilledButton.icon(
                          onPressed: onShare,
                          icon: const Icon(Icons.share_outlined, size: 18),
                          label: const Text('Share'),
                        ),
                        if (onEdit != null)
                          OutlinedButton.icon(
                            onPressed: onEdit,
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            label: const Text('Edit profile'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ratingRow({
    required ThemeData theme,
    required double avg,
    required int count,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: count == 0 ? Colors.grey.shade100 : Colors.green.shade50,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            _ratingLabel(avg),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontSize: _kSmall,
              fontWeight: FontWeight.w800,
              color: count == 0 ? Colors.black54 : Colors.green.shade700,
            ),
          ),
        ),
        const SizedBox(width: 10),
        if (count > 0) ...[
          Text(
            avg.toStringAsFixed(1),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontSize: _kBody,
              fontWeight: FontWeight.w900,
              color: Colors.green.shade700,
            ),
          ),
          const SizedBox(width: 6),
          _stars(avg),
          const SizedBox(width: 8),
          Text(
            '($count)',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontSize: _kBody,
              color: Colors.black54,
            ),
          ),
        ] else ...[
          Text(
            'Be the first to review',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontSize: _kBody,
              color: Colors.black54,
            ),
          ),
        ]
      ],
    );
  }

  Widget _statPill({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Colors.black54),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: const TextStyle(
              fontSize: _kSmall,
              fontWeight: FontWeight.w800,
              color: Colors.black54,
            ),
          ),
          Flexible(
            child: Text(
              value,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: _kSmall,
                fontWeight: FontWeight.w900,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _aboutTab({
    required ThemeData theme,
    required String displayName,
    required List<String> services,
    required int jobsCompleted,
    required String radius,
    required String zips,
    required bool hasLicense,
    required String url,
  }) {
    final hasServices = services.isNotEmpty;
    final aboutText =
        '$displayName provides ${hasServices ? services.take(3).join(', ') : 'home repair services'} '
        'to help clients keep their homes safe and in great condition.';

    final left = _card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(theme, 'About'),
            const SizedBox(height: 8),
            Text(
              aboutText,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: _kBody,
                height: 1.45,
                color: Colors.black87,
              ),
            ),
            if (hasServices && services.length > 3) ...[
              const SizedBox(height: 6),
              Text(
                '…and more',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: _kBody,
                  color: Colors.blue.shade700,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: 18),
            _sectionTitle(theme, 'Overview'),
            const SizedBox(height: 10),
            _overviewRow(
              icon: Icons.check_circle_outline,
              label: 'Jobs completed',
              value: jobsCompleted > 0 ? '$jobsCompleted' : '—',
            ),
            _overviewRow(
              icon: Icons.my_location_outlined,
              label: 'Service radius',
              value: radius != '—' ? '$radius mi' : '—',
            ),
            _overviewRow(
              icon: Icons.location_on_outlined,
              label: 'Service zip codes',
              value: zips != '—' ? zips : '—',
            ),
            _overviewRow(
              icon: Icons.verified_outlined,
              label: 'Licensed',
              value: hasLicense ? 'Yes' : '—',
            ),
          ],
        ),
      ),
    );

    final right = _card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(theme, 'Business info'),
            const SizedBox(height: 10),
            _infoBlock(
              theme: theme,
              title: 'Business hours',
              body: 'This pro hasn\'t listed their business hours.',
            ),
            const SizedBox(height: 14),
            _infoBlock(
              theme: theme,
              title: 'Website',
              body: url != '—' ? url : '—',
            ),
            const SizedBox(height: 14),
            _infoBlock(
              theme: theme,
              title: 'Social media',
              body: 'Add links in contractor profile settings',
              isLinkHint: true,
            ),
          ],
        ),
      ),
    );

    final isWide = MediaQuery.of(context).size.width >= 900;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 0),
      child: isWide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: left),
                const SizedBox(width: 16),
                SizedBox(width: 340, child: right),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                left,
                const SizedBox(height: 16),
                right,
              ],
            ),
    );
  }

  Widget _servicesTab({
    required ThemeData theme,
    required List<String> services,
    required String radius,
    required String zips,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 0),
      child: _card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle(theme, 'Services'),
              const SizedBox(height: 10),
              if (services.isEmpty)
                Text(
                  'No services listed yet.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontSize: _kBody,
                    color: Colors.black54,
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: services
                      .map(
                        (s) => Chip(
                          label: Text(
                            s,
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(fontSize: _kSmall),
                          ),
                        ),
                      )
                      .toList(),
                ),
              const SizedBox(height: 18),
              _sectionTitle(theme, 'Service area'),
              const SizedBox(height: 10),
              _overviewRow(
                icon: Icons.my_location_outlined,
                label: 'Radius',
                value: radius != '—' ? '$radius mi' : '—',
              ),
              _overviewRow(
                icon: Icons.location_on_outlined,
                label: 'Zip codes',
                value: zips != '—' ? zips : '—',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _credentialsTab({
    required ThemeData theme,
    required String license,
    required String url,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 0),
      child: _card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle(theme, 'Credentials'),
              const SizedBox(height: 10),
              _overviewRow(
                icon: Icons.badge_outlined,
                label: 'License number',
                value: license != '—' ? license : '—',
              ),
              _overviewRow(
                icon: Icons.public_outlined,
                label: 'Business URL',
                value: url != '—' ? url : '—',
              ),
              const SizedBox(height: 12),
              Text(
                'Tip: You can add more credential fields later (insurance, background check, years in business, etc.) '
                'by extending the contractor_profiles table and edit screen.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: _kBody,
                  height: 1.45,
                  color: Colors.black54,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_kCardRadius),
        boxShadow: [
          BoxShadow(
            blurRadius: 16,
            offset: const Offset(0, 6),
            color: Colors.black.withValues(alpha: 0.05),
          ),
        ],
      ),
      child: Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_kCardRadius),
        ),
        child: child,
      ),
    );
  }

  Widget _sectionTitle(ThemeData theme, String text) {
    return Text(
      text,
      style: theme.textTheme.titleLarge?.copyWith(
        fontSize: _kH2,
        fontWeight: FontWeight.w900,
      ),
    );
  }

  Widget _infoBlock({
    required ThemeData theme,
    required String title,
    required String body,
    bool isLinkHint = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontSize: _kBody,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          body,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontSize: _kBody,
            height: 1.45,
            color: isLinkHint ? Colors.blue.shade700 : Colors.black87,
            fontWeight: isLinkHint ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ],
    );
  }

  Widget _overviewRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Colors.black54),
          const SizedBox(width: 10),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(
                  color: Colors.black87,
                  fontSize: _kBody,
                  height: 1.35,
                ),
                children: [
                  TextSpan(
                    text: '$label\n',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  TextSpan(text: value),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabBarHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;

  _TabBarHeaderDelegate({required this.child});

  @override
  double get minExtent => 56;

  @override
  double get maxExtent => 56;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return child;
  }

  @override
  bool shouldRebuild(covariant _TabBarHeaderDelegate oldDelegate) {
    return oldDelegate.child != child;
  }
}
