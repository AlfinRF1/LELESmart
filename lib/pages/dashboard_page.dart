import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../models/kolam_models.dart';
import '../services/railway_service.dart';
import 'home_monitoring_tab.dart';
import 'scan_yolo_tab.dart';
import 'notification_tab.dart';

class MainDashboardPage extends StatefulWidget {
  const MainDashboardPage({super.key});

  @override
  State<MainDashboardPage> createState() => _MainDashboardPageState();
}

class _MainDashboardPageState extends State<MainDashboardPage> {
  final PageController _pageController = PageController();
  final RailwayService _railway = RailwayService();

  int _currentTabIndex = 0;
  int _unreadNotifications = 0;
  bool _isOnline = false;
  bool _isFetching = false;
  Timer? _realtimeTicker;

  KolamStatus _status = const KolamStatus();

  @override
  void initState() {
    super.initState();
    _fetchRealtimeKolam();
    _realtimeTicker = Timer.periodic(
      const Duration(milliseconds: 2500),
      (_) => _fetchRealtimeKolam(),
    );
  }

  @override
  void dispose() {
    _realtimeTicker?.cancel();
    _railway.dispose();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _fetchRealtimeKolam() async {
    if (_isFetching) return;
    _isFetching = true;

    try {
      final latest = await _railway.fetchStatusKolam();
      if (!mounted) return;
      setState(() {
        _isOnline = true;
        _status = latest;
        if (latest.amoniaPpm >= 5.0 && _currentTabIndex != 2) {
          _unreadNotifications = 1;
        }
      });
    } catch (_) {
      if (mounted) setState(() => _isOnline = false);
    } finally {
      _isFetching = false;
    }
  }

  void _onTabSelected(int index) {
    setState(() {
      _currentTabIndex = index;
      if (index == 2) _unreadNotifications = 0;
    });
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageView(
        controller: _pageController,
        onPageChanged: (index) {
          setState(() {
            _currentTabIndex = index;
            if (index == 2) _unreadNotifications = 0;
          });
        },
        children: [
          HomeMonitoringTab(
            status: _status,
            isOnline: _isOnline,
            railway: _railway,
            onRefresh: _fetchRealtimeKolam,
          ),
          ScanYoloTab(railway: _railway),
          NotificationTab(
            status: _status,
            railway: _railway,
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  Widget _buildBottomBar() {
    const activeColor = Color(0xFF1D6CE6);
    const inactiveColor = Color(0xFF64748B);

    final items = [
      (
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
        label: 'Home',
        badge: 0,
      ),
      (
        icon: Icons.crop_free_rounded,
        activeIcon: Icons.crop_free_rounded,
        label: 'Scan Lele (YOLO)',
        badge: 0,
      ),
      (
        icon: Icons.history_rounded,
        activeIcon: Icons.history_rounded,
        label: 'Riwayat & Log',
        badge: _unreadNotifications,
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: List.generate(items.length, (index) {
              final item = items[index];
              final isSelected = _currentTabIndex == index;
              final color = isSelected ? activeColor : inactiveColor;

              Widget iconWidget = Icon(
                isSelected ? item.activeIcon : item.icon,
                size: 24,
                color: color,
              );

              if (item.badge > 0) {
                iconWidget = Badge(
                  backgroundColor: const Color(0xFFDC2626),
                  textColor: Colors.white,
                  label: Text(
                    '${item.badge}',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  child: iconWidget,
                );
              }

              return Expanded(
                child: InkWell(
                  onTap: () => _onTabSelected(index),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 4),
                      iconWidget,
                      const SizedBox(height: 3),
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: color,
                        ),
                      ),
                      const SizedBox(height: 4),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        height: 3,
                        width: isSelected ? 46 : 0,
                        decoration: BoxDecoration(
                          color: activeColor,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}