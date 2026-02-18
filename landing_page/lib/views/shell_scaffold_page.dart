import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_application_1/features/jobs/pages/jobs_page.dart';
import 'package:flutter_application_1/features/jobs/pages/client_landing_page.dart';
import 'package:flutter_application_1/features/jobs/pages/contractor_landing_page.dart';
import 'package:flutter_application_1/features/messages/pages/messages_page.dart';
import 'package:flutter_application_1/features/notifications/pages/notifications_page.dart';
import 'package:flutter_application_1/features/profile/pages/profile_page.dart';
import 'package:flutter_application_1/features/properties/pages/properties_page.dart';

/// The tabs available in the bottom navigation.
///
/// Note: [properties] is CLIENT-ONLY and will not be shown for contractors.
enum ShellTab {
  home,
  jobs,
  properties,
  messages,
  alerts,
  profile,
}

/// A lightweight "shell" wrapper that provides the persistent bottom nav.
class ShellScaffoldPage extends StatefulWidget {
  final Widget child;
  final ShellTab selectedTab;

  const ShellScaffoldPage({
    super.key,
    required this.child,
    this.selectedTab = ShellTab.home,
  });

  @override
  State<ShellScaffoldPage> createState() => _ShellScaffoldPageState();
}

class _ShellScaffoldPageState extends State<ShellScaffoldPage> {
  String _role = 'client';
  bool _loadingRole = true;

  @override
  void initState() {
    super.initState();
    _loadRole();
  }

  Future<void> _loadRole() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) {
        if (!mounted) return;
        setState(() {
          _role = 'client';
          _loadingRole = false;
        });
        return;
      }

      final profile = await Supabase.instance.client
          .from('profiles')
          .select('role')
          .eq('id', user.id)
          .maybeSingle();

      final role = profile?['role']?.toString().toLowerCase().trim();

      if (!mounted) return;
      setState(() {
        _role = (role == 'contractor') ? 'contractor' : 'client';
        _loadingRole = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _role = 'client';
        _loadingRole = false;
      });
    }
  }

  bool get _isContractor => _role == 'contractor';

  List<ShellTab> _tabsForRole() {
    if (_isContractor) {
      return const [
        ShellTab.home,
        ShellTab.jobs,
        ShellTab.messages,
        ShellTab.alerts,
        ShellTab.profile,
      ];
    }
    return const [
      ShellTab.home,
      ShellTab.jobs,
      ShellTab.properties,
      ShellTab.messages,
      ShellTab.alerts,
      ShellTab.profile,
    ];
  }

  int _indexForTab(List<ShellTab> tabs, ShellTab tab) {
    final i = tabs.indexOf(tab);
    return (i < 0) ? 0 : i;
  }

  BottomNavigationBarItem _itemForTab(ShellTab tab) {
    switch (tab) {
      case ShellTab.home:
        return const BottomNavigationBarItem(
          icon: Icon(Icons.home_outlined),
          label: 'Home',
        );
      case ShellTab.jobs:
        return const BottomNavigationBarItem(
          icon: Icon(Icons.work_outline),
          label: 'Jobs',
        );
      case ShellTab.properties:
        return const BottomNavigationBarItem(
          icon: Icon(Icons.apartment_outlined),
          label: 'Properties',
        );
      case ShellTab.messages:
        return const BottomNavigationBarItem(
          icon: Icon(Icons.message_outlined),
          label: 'Messages',
        );
      case ShellTab.alerts:
        return const BottomNavigationBarItem(
          icon: Icon(Icons.notifications_outlined),
          label: 'Alerts',
        );
      case ShellTab.profile:
        return const BottomNavigationBarItem(
          icon: Icon(Icons.person_outline),
          label: 'Profile',
        );
    }
  }

  Widget _pageForTab(ShellTab tab) {
    switch (tab) {
      case ShellTab.home:
        return _isContractor
            ? ContractorLandingPage(onBrowseJobs: () {})
            : ClientLandingPage(onRequestService: () {});
      case ShellTab.jobs:
        return JobsPage(role: _role);
      case ShellTab.properties:
        return PropertiesPage();
      case ShellTab.messages:
        return const MessagesPage();
      case ShellTab.alerts:
        return const NotificationsPage();
      case ShellTab.profile:
        return const ProfilePage();
    }
  }

  void _onNavTap(BuildContext context, List<ShellTab> tabs, int index) {
    final tab = tabs[index];

    // If user taps the current tab, do nothing.
    if (tab == widget.selectedTab) return;

    // Safety: contractors should never navigate to Properties.
    if (_isContractor && tab == ShellTab.properties) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ShellScaffoldPage(
          selectedTab: tab,
          child: _pageForTab(tab),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = _tabsForRole();
    final currentIndex = _indexForTab(tabs, widget.selectedTab);

    return Scaffold(
      body: SafeArea(
        child: _loadingRole
            ? const Center(child: CircularProgressIndicator())
            : widget.child,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: currentIndex,
        onTap: (i) => _onNavTap(context, tabs, i),
        type: BottomNavigationBarType.fixed,
        items: tabs.map(_itemForTab).toList(),
      ),
    );
  }
}
