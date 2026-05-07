import 'package:animated_text_kit/animated_text_kit.dart';
import 'package:flutter/material.dart';
import 'package:jms/helper/style.dart';
import 'package:jms/routes/app_routes.dart';
import 'package:jms/view_models/auth/user_view_model.dart';
import 'package:jms/view_models/staff_view_model.dart';
import 'package:jms/widgets/pass_field.dart';
import 'package:jms/widgets/simple_btn.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../helper/style.dart' as style;

class LoginPage extends StatefulWidget {
  const LoginPage({Key? key, Title? title}) : super(key: key);
  final String title = '';
  static const String page_id = 'Login';

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  String? _errorMessage;
  bool isloading = false;

  // ── ALL LOGIC SAME (untouched) ──────────────────────────────
  @override
  void initState() {
    super.initState();
    _checkLoginStatus();
  }

  Future<void> _checkLoginStatus() async {
    final userViewModel = Provider.of<UserViewModel>(context, listen: false);
    final staffViewModel = Provider.of<StaffViewModel>(context, listen: false);
    await userViewModel.loadUserFromPreferences();
    if (userViewModel.currentUser != null) {
      Navigator.pushReplacementNamed(context, AppRoutes.userTabs);
      return;
    }
    await staffViewModel.loadStaffFromPreferences();
    if (staffViewModel.currentStaff != null) {
      Navigator.pushReplacementNamed(context, AppRoutes.deliveryTabs);
      return;
    }
  }

  Future<void> loginUser() async {
    setState(() {
      _errorMessage = null;
      isloading = true;
    });
    final email = emailController.text.trim();
    final password = passwordController.text.trim();
    if (email.isEmpty || password.isEmpty) {
      setState(() {
        _errorMessage = 'Enter both email and password';
        isloading = false;
      });
      return;
    }
    final userViewModel = Provider.of<UserViewModel>(context, listen: false);
    final result = await userViewModel.loginUser(email, password);
    if (result['status'] == 'success') {
      Navigator.pushReplacementNamed(context, AppRoutes.userTabs);
      isloading = false;
    } else {
      setState(() {
        _errorMessage = result['message'];
        isloading = false;
      });
    }
  }

  Future<void> loginStaff() async {
    setState(() {
      _errorMessage = null;
      isloading = true;
    });
    final email = emailController.text.trim();
    final password = passwordController.text.trim();
    if (email.isEmpty || password.isEmpty) {
      setState(() {
        _errorMessage = 'Enter both email and password';
      });
      return;
    }
    final staffViewModel = Provider.of<StaffViewModel>(context, listen: false);
    final result = await staffViewModel.loginStaff(email, password);
    if (result['status'] == 'success') {
      final staffId = staffViewModel.currentStaff?.id.toString();
      if (staffId != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('staff_id', staffId);
        await prefs.setStringList('previous_orders', []);
        print('Saved staff ID: $staffId to SharedPreferences');
      } else {
        print('Warning: No staff ID found after login');
      }
      Navigator.pushReplacementNamed(context, AppRoutes.deliveryTabs);
    } else {
      setState(() {
        _errorMessage = result['message'];
        isloading = false;
      });
    }
  }
  // ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE8EDF5), // light blue-gray bg
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    return SingleChildScrollView(
      child: Container(
        margin: const EdgeInsets.only(top: 30),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 35),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // ── Logo ──
              Image.asset('assets/images/app_icon_rider.png', width: 140),

              const SizedBox(height: 15),

              // ── White Card ──
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 20,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    const Text(
                      'Sign In',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1A2D4F),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Enter your credentials to continue',
                      style: TextStyle(fontSize: 14, color: Color(0xFF8A90A0)),
                    ),
                    const SizedBox(height: 28),
                    _buildTextField(
                      controller: emailController,
                      hint: 'Email',
                      icon: Icons.mail_outline_rounded,
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 16),
                    _buildPasswordWrapper(),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _errorMessage!,
                        style: const TextStyle(color: Colors.red, fontSize: 13),
                        textAlign: TextAlign.center,
                      ),
                    ],
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        onPressed: isloading ? null : loginStaff,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1A2D4F),
                          disabledBackgroundColor:
                              const Color(0xFF1A2D4F).withOpacity(0.7),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 0,
                        ),
                        child: isloading
                            ? const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                        color: Colors.white, strokeWidth: 2),
                                  ),
                                  SizedBox(width: 12),
                                  Text('SIGN IN',
                                      style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 1.2,
                                          color: Colors.white)),
                                ],
                              )
                            : const Text('SIGN IN',
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.2,
                                    color: Colors.white)),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // ── Don't have an account ──
              // Row(
              //   mainAxisAlignment: MainAxisAlignment.center,
              //   children: [
              //     const Text("Don't have an account? ",
              //         style: TextStyle(color: Color(0xFF8A90A0), fontSize: 14)),
              //     GestureDetector(
              //       onTap: () {},
              //       child: const Text('Sign up',
              //           style: TextStyle(
              //               color: Color(0xFF1A2D4F),
              //               fontSize: 14,
              //               fontWeight: FontWeight.w700)),
              //     ),
              //   ],
              // ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Custom TextField — modern look ──
  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: const TextStyle(
        fontSize: 15,
        color: Color(0xFF1A2D4F),
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(
          color: Color(0xFF8A90A0),
          fontSize: 15,
        ),
        prefixIcon: Icon(icon, color: const Color(0xFF8A90A0), size: 20),
        filled: true,
        fillColor: const Color(0xFFF0F2F8),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: Color(0xFF1A2D4F),
            width: 1.5,
          ),
        ),
      ),
    );
  }

  // PasswordField widget same raha — bas styling wrap
  Widget _buildPasswordWrapper() {
    return Theme(
      data: Theme.of(context).copyWith(
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF0F2F8),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: Color(0xFF1A2D4F),
              width: 1.5,
            ),
          ),
          hintStyle: const TextStyle(
            color: Color(0xFF8A90A0),
            fontSize: 15,
          ),
        ),
      ),
      child: PasswordField(
        controller: passwordController,
        label: 'Password',
      ),
    );
  }
}
