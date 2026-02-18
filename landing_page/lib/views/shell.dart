// The main “container” of the app once logged in.
// Shows the top app bar (Messages/Alerts/Profile) + persistent bottom nav (Home/Jobs/Properties).
// Loads the user’s role and routes them to the right landing experience.

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_application_1/ui/app_theme.dart';

import 'package:flutter_application_1/features/jobs/pages/jobs_page.dart';
import 'package:flutter_application_1/features/jobs/pages/request_job_form_page.dart';
import 'package:flutter_application_1/features/messages/pages/messages_page.dart';
import 'package:flutter_application_1/features/notifications/pages/notifications_page.dart';
import 'package:flutter_application_1/features/profile/pages/profile_page.dart';
import 'package:flutter_application_1/ui/widgets/app_avatar.dart';

import 'package:flutter_application_1/features/jobs/pages/client_landing_page.dart';
import 'package:flutter_application_1/features/jobs/pages/contractor_landing_page.dart';
import 'package:flutter_application_1/features/properties/pages/properties_page.dart';

enum _ShellTab {
  home,
  jobs,
  properties,
  messages,
  notifications,
  profile,
}

class Shell extends StatefulWidget {
  /// If true, the Shell opens directly into the Request Service form (while keeping the
  /// logo + navigation visible).
  final bool initialShowRequestForm;

  /// Backwards-compatible initial index mapping:
  /// 0=Home, 1=Jobs, 2=Messages, 3=Profile, 4=Properties (clients only), 5=Notifications
  final int initialIndex;

  const Shell({
    super.key,
    this.initialShowRequestForm = false,
    this.initialIndex = 0,
  });

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  static const Color stormSurgeBlue = Color(0xFF2563EB);

  _ShellTab _tab = _ShellTab.home;

  String? _role;
  bool _loadingRole = true;

  bool _showRequestForm = false;

  int _unreadNotifications = 0;

  String _displayName = '';
  String _email = '';

  String? _myAvatarUrl; // contractor avatar (contractor_profiles.avatar_url)
  bool _loadingAvatar = false;

  /// Tracks which "main" bottom tab the user last selected (Home/Jobs/Properties),
  /// so when they jump to Messages/Profile/Alerts, the bottom bar still highlights
  /// the last main area.
  int _lastMainBottomIndex = 0;

  @override
  void initState() {
    super.initState();
    _showRequestForm = widget.initialShowRequestForm;
    _tab = _tabFromLegacyIndex(widget.initialIndex);

    // Seed last main index based on initial tab
    _lastMainBottomIndex = _mainIndexFromTab(_tab);

    _loadRoleAndName();
    _refreshUnreadNotifications();
  }

  Future<void> _refreshMyAvatar() async {
    if (_loadingAvatar) return;

    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    // Only contractors currently have avatars.
    final role = _role ?? '';
    if (role != 'contractor') {
      if (!mounted) return;
      setState(() => _myAvatarUrl = null);
      return;
    }

    try {
      _loadingAvatar = true;
      final row = await Supabase.instance.client
          .from('contractor_profiles')
          .select('avatar_url')
          .eq('contractor_id', user.id)
          .maybeSingle();

      if (!mounted) return;
      setState(() {
        _myAvatarUrl = (row?['avatar_url'] ?? '').toString().trim();
        if (_myAvatarUrl != null && _myAvatarUrl!.isEmpty) _myAvatarUrl = null;
      });
    } catch (_) {
      // ignore; we'll just show initials
    } finally {
      _loadingAvatar = false;
    }
  }

  _ShellTab _tabFromLegacyIndex(int i) {
    switch (i) {
      case 1:
        return _ShellTab.jobs;
      case 2:
        return _ShellTab.messages;
      case 3:
        return _ShellTab.profile;
      case 4:
        return _ShellTab.properties;
      case 5:
        return _ShellTab.notifications;
      case 0:
      default:
        return _ShellTab.home;
    }
  }

  int _mainIndexFromTab(_ShellTab t) {
    switch (t) {
      case _ShellTab.home:
        return 0;
      case _ShellTab.jobs:
        return 1;
      case _ShellTab.properties:
        return 2;
      default:
        return 0;
    }
}

  Future<void> _refreshUnreadNotifications() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;

      final rows = await Supabase.instance.client
          .from('notifications')
          .select('id')
          .eq('user_id', user.id)
          .filter('read_at', 'is', null)
          .limit(200);

      if (!mounted) return;
      setState(() => _unreadNotifications = (rows as List).length);
    } catch (_) {
      if (!mounted) return;
      setState(() => _unreadNotifications = 0);
    }
  }

  Future<void> _loadRoleAndName() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) {
        setState(() => _loadingRole = false);
        return;
      }

      _email = user.email ?? '';

      final profile = await Supabase.instance.client
          .from('profiles')
          .select('role, full_name')
          .eq('id', user.id)
          .maybeSingle();

      setState(() {
        _role = profile?['role']?.toString().toLowerCase() ?? 'client';
        _displayName = (profile?['full_name'] ?? '').toString();
        _loadingRole = false;
      });

      // Load avatar once we know role.
      await _refreshMyAvatar();
    } catch (_) {
      setState(() {
        _role = 'client';
        _loadingRole = false;
      });
    }
  }

  void _goToJobsBrowse() {
    setState(() {
      _showRequestForm = false;
      _tab = _ShellTab.jobs;
      _lastMainBottomIndex = 1;
    });
  }

  void _openRequestForm() {
    setState(() => _showRequestForm = true);
  }

  void _closeRequestForm() {
    setState(() => _showRequestForm = false);
  }

  String _userInitial() {
    final s = _displayName.trim().isNotEmpty ? _displayName.trim() : _email.trim();
    if (s.isEmpty) return '?';
    return s.substring(0, 1).toUpperCase();
  }

  // Bottom nav: choose which tab is highlighted
  int _bottomIndexForRole(String role) {
    switch (_tab) {
      case _ShellTab.home:
        return 0;
      case _ShellTab.jobs:
        return 1;
      case _ShellTab.properties:
        return role == 'contractor' ? 0 : 2;
      default:
        return _lastMainBottomIndex; // keep highlight stable on other tabs
    }
  }


  void _onBottomNavTap(String role, int index) {
    setState(() {
      _showRequestForm = false;

      if (index == 0) {
        _tab = _ShellTab.home;
        _lastMainBottomIndex = 0;
        return;
      }

      if (index == 1) {
        _tab = _ShellTab.jobs;
        _lastMainBottomIndex = 1;
        return;
      }

      if (index == 2 && role != 'contractor') {
        _tab = _ShellTab.properties;
        _lastMainBottomIndex = 2;
        return;
      }
    });

    _refreshUnreadNotifications();
  }


  Widget _tabBody(String role) {
    if (_showRequestForm) {
      return JobRequestFormPage(onBack: _closeRequestForm);
    }

    switch (_tab) {
      case _ShellTab.home:
        return role == 'contractor'
            ? ContractorLandingPage(onBrowseJobs: _goToJobsBrowse)
            : ClientLandingPage(onRequestService: _openRequestForm);

      case _ShellTab.jobs:
        return JobsPage(role: role);

      case _ShellTab.properties:
        return role == 'contractor' ? JobsPage(role: role) : const PropertiesPage();

      case _ShellTab.messages:
        return const MessagesPage();

      case _ShellTab.notifications:
        return const NotificationsPage();

      case _ShellTab.profile:
        return const ProfilePage();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingRole) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final role = _role ?? 'client';

   

    final body = _tabBody(role);

    return Scaffold(
      backgroundColor: AppTheme.pageBg,
      appBar: AppBar(
        backgroundColor: stormSurgeBlue,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: ColorFiltered(
          colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
          child: Image.asset(
            'assets/new_logo_text.png',
            height: 32,
            fit: BoxFit.contain,
          ),
        ),
        actions: [
          // Messages (top-right)
          IconButton(
            tooltip: 'Messages',
            onPressed: () {
              setState(() {
                _showRequestForm = false;
                _tab = _ShellTab.messages;
              });
            },
            icon: const Icon(Icons.chat_bubble_outline, color: Colors.white),
          ),

          // Notifications / Alerts (top-right)
          IconButton(
            tooltip: 'Alerts',
            onPressed: () {
              setState(() {
                _showRequestForm = false;
                _tab = _ShellTab.notifications;
              });
              _refreshUnreadNotifications();
            },
            icon: _NotificationIconBadge(count: _unreadNotifications),
          ),

          // Profile avatar (top-right)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () {
                setState(() {
                  _showRequestForm = false;
                  _tab = _ShellTab.profile;
                });
                _refreshMyAvatar();
              },
              child: AppAvatar(
                radius: 16,
                imageUrl: _myAvatarUrl,
                fallbackText: _userInitial(),
              ),
            ),
          ),
        ],
      ),

      // ✅ Main content area with rounded card + bottom nav inside
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 18,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              children: [
                // Page content
                Expanded(child: body),

                // Divider above bottom nav
                const Divider(height: 1),

                // Persistent bottom nav (always visible)
                SafeArea(
                  top: false,
                  child: BottomNavigationBar(
                    backgroundColor: stormSurgeBlue,
                    currentIndex: _bottomIndexForRole(role),
                    onTap: (i) => _onBottomNavTap(role, i),
                    type: BottomNavigationBarType.fixed,
                    selectedItemColor: Colors.white,
                    unselectedItemColor: Colors.white70,
                    items: [
                      const BottomNavigationBarItem(
                        icon: Icon(Icons.search),
                        label: 'Home',
                      ),
                      const BottomNavigationBarItem(
                        icon: Icon(Icons.work_outline),
                        label: 'Jobs',
                      ),
                      if (role != 'contractor')
                        const BottomNavigationBarItem(
                          icon: Icon(Icons.home_work_outlined),
                          label: 'Properties',
                        ),
                    ],
                  ),

                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Small bell icon with an optional unread dot.
class _NotificationIconBadge extends StatelessWidget {
  final int count;  const _NotificationIconBadge({
    required this.count,  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        const Icon(Icons.notifications_none, color: Colors.white),
        if (count > 0)
          Positioned(
            right: -1,
            top: -1,
            child: Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
      ],
    );
  }
}
