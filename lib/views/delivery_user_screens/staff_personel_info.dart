import 'package:flutter/material.dart';
import 'package:jms/models/staff_model.dart';
import 'package:jms/view_models/staff_view_model.dart';
import '/helper/style.dart' as style;
import 'package:provider/provider.dart';

class StaffPersonalInfoPage extends StatefulWidget {
  StaffPersonalInfoPage({Key? key}) : super(key: key);

  @override
  State<StaffPersonalInfoPage> createState() => _PersonalInfoPageState();
}

class _PersonalInfoPageState extends State<StaffPersonalInfoPage> {
  @override
  Widget build(BuildContext context) {
    final staffViewModel = Provider.of<StaffViewModel>(context, listen: false);
    final staff = staffViewModel.currentStaff;
    print("staff id $staff");

    return Scaffold(
      backgroundColor: const Color(0xFFF4F5F7),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFF1A2340),
        foregroundColor: Colors.white,
        automaticallyImplyLeading: true,
        title: const Text(
          'Personal Info',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: false,
      ),
      body: _buildBody(staff),
    );
  }

  Widget _buildBody(Staff? staff) {
    if (staff == null) {
      return const Center(child: Text('No user data available'));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Profile Card ──
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF0F8),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.person_outline_rounded,
                    size: 28,
                    color: Color(0xFF1A2340),
                  ),
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      staff.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1A2340),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      staff.companyName,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF8A90A0),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ── Info Rows Card ──
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                _buildInfoRow(
                  icon: Icons.mail_outline_rounded,
                  label: 'EMAIL',
                  value: staff.email,
                  isFirst: true,
                ),
                _buildInfoRow(
                  icon: Icons.location_on_outlined,
                  label: 'ADDRESS',
                  value: staff.address,
                ),
                _buildInfoRow(
                  icon: Icons.phone_outlined,
                  label: 'PHONE NUMBER',
                  value: staff.phoneNumber,
                ),
                _buildInfoRow(
                  icon: Icons.credit_card_outlined,
                  label: 'ID CARD NO',
                  value: staff.idCardNo,
                  isLast: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
    bool isFirst = false,
    bool isLast = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(
                bottom: BorderSide(color: Color(0xFFF0F1F5), width: 1),
              ),
      ),
      child: Row(
        children: [
          // Icon
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFEEF0F8),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: const Color(0xFF1A2340)),
          ),
          const SizedBox(width: 14),
          // Label + Value
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF8A90A0),
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF1A2340),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
