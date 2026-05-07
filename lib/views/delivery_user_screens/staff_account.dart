import 'package:flutter/material.dart';
import 'package:jms/models/staff_model.dart';
import 'package:jms/routes/app_routes.dart';
import 'package:jms/view_models/staff_view_model.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

class StaffAccountPage extends StatefulWidget {
  StaffAccountPage({Key? key, Title? title}) : super(key: key);
  final String title = '';
  static const String page_id = 'Account';

  @override
  State<StaffAccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<StaffAccountPage> {
  static const _indigo = Color(0xFF3730A3);
  static const _indigoLight = Color(0xFFEEF2FF);
  static const _bgColor = Color(0xFFF8F8FC);
  static const _valueColor = Color(0xFF1A1A2E);
  static const _labelColor = Color(0xFF9090A8);
  static const _borderColor = Color(0xFFEBEBF0);

  final Uri _url = Uri.parse('https://jaldemo.bssstageserverforpanels.xyz/');

  Future<void> _launchUrl() async {
    if (!await launchUrl(_url)) {
      throw Exception('Could not launch $_url');
    }
  }

  String _getInitials(String? name) {
    if (name == null || name.trim().isEmpty) return '??';
    final parts = name.trim().split(' ');
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final staffViewModel = Provider.of<StaffViewModel>(context);
    final staff = staffViewModel.currentStaff;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFF1A2340),
        foregroundColor: Colors.white,
        automaticallyImplyLeading: true,
        title: const Text(
          'Account',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: false,
      ),
      body: _buildBody(staff, staffViewModel),
    );
  }

  Widget _buildBody(Staff? staff, StaffViewModel staffViewModel) {
    if (staff == null) {
      return const Center(child: Text('No user data available'));
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Profile Card ──
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: _bgColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE8E8F2)),
              ),
              child: Row(
                children: [
                  // Avatar circle
                  Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: _indigo,
                    ),
                    child: Center(
                      child: Text(
                        _getInitials(staff.name),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  // Name & subtitle
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          staff.name ?? 'Staff Member',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF111111),
                          ),
                        ),
                        const SizedBox(height: 3),
                        const Text(
                          'Field Staff · JMS',
                          style: TextStyle(
                            fontSize: 12,
                            color: _labelColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Menu Items ──
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 20, 14, 24),
            child: Column(
              children: [
                _buildMenuItem(
                  icon: Icons.person_outline_rounded,
                  label: 'Personal Info',
                  onTap: () => Navigator.pushNamed(
                      context, AppRoutes.staffPersonalInfoPage),
                ),
                const SizedBox(height: 8),
                _buildMenuItem(
                  icon: Icons.language_rounded,
                  label: 'About',
                  onTap: () => _launchUrl(),
                ),
                const SizedBox(height: 8),
                _buildMenuItem(
                  icon: Icons.help_outline_rounded,
                  label: 'Help',
                  onTap: () => Navigator.pushNamed(context, AppRoutes.helpPage),
                ),
                const SizedBox(height: 8),
                _buildMenuItem(
                  icon: Icons.logout_rounded,
                  label: 'Logout',
                  labelColor: const Color(0xFFD14343),
                  iconColor: const Color(0xFFD14343),
                  borderColor: const Color(0xFFFDE0E0),
                  onTap: () async {
                    await staffViewModel.logoutStaff();
                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      AppRoutes.loginPage,
                      (route) => false,
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? labelColor,
    Color? iconColor,
    Color? borderColor,
  }) {
    final effectiveIconColor = iconColor ?? _indigo;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderColor ?? _borderColor),
        ),
        child: Row(
          children: [
            // Icon
            Icon(icon, size: 19, color: effectiveIconColor),
            const SizedBox(width: 12),
            // Label
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  color: labelColor ?? _valueColor,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
            // Arrow
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: labelColor != null
                  ? labelColor.withOpacity(0.4)
                  : const Color(0xFFCCCCCC),
            ),
          ],
        ),
      ),
    );
  }
}
