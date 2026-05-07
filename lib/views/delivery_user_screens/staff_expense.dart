import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:jms/helper/style.dart';
import 'package:jms/view_models/staff_view_model.dart';
import 'package:provider/provider.dart';
import 'package:rflutter_alert/rflutter_alert.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

class ExpensesPage extends StatefulWidget {
  const ExpensesPage({super.key});

  @override
  State<ExpensesPage> createState() => _ExpensesState();
}

class _ExpensesState extends State<ExpensesPage> {
  File? _imageFile;
  String? _imagePath;
  bool isVisible = false;
  bool isLoadingCategories = true;

  final _formKey = GlobalKey<FormState>();

  TextEditingController amountController = TextEditingController();
  TextEditingController descriptionNotes = TextEditingController();

  DateTime selectedDate = DateTime.now();
  Categories? selectedCategory;

  List<Categories> categoriesList = [];

  // ── Design constants ──
  static const _blue = Color(0xFF1A3A5C);
  static const _blueLight = Color(0xFFEEF2FF);
  static const _fieldBg = Color(0xFFF8F8FC);
  static const _labelColor = Color(0xFF7C7C9A);
  static const _valueColor = Color(0xFF1E1E3A);
  static const _borderColor = Color(0xFFE4E4F0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => fetchData());
  }

  Future<File?> compressImage(File file) async {
    final filePath = file.absolute.path;
    final lastIndex = filePath.lastIndexOf('.');
    final targetPath = filePath.substring(0, lastIndex) + "_compressed.jpg";

    final XFile? compressedXFile =
        await FlutterImageCompress.compressAndGetFile(
      file.absolute.path,
      targetPath,
      quality: 60,
    );

    if (compressedXFile == null) return null;
    return File(compressedXFile.path);
  }

  Future<void> fetchData() async {
    try {
      final staffViewModel =
          Provider.of<StaffViewModel>(context, listen: false);
      final refrelCode = staffViewModel.currentStaff?.refrel_code;

      if (refrelCode == null || refrelCode.isEmpty) {
        print('❌ No refrel code found for current staff');
        setState(() => isLoadingCategories = false);
        return;
      }

      print('📡 Fetching categories for refrel_code=$refrelCode');

      final response = await http.get(Uri.parse(
          'https://jaldemo.bssstageserverforpanels.xyz/api/expense_category?refrel_code=$refrelCode'));

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body);
        final List<dynamic> data = jsonResponse['data'] ?? [];
        List<Categories> categories =
            data.map((item) => Categories.fromJson(item)).toList();

        setState(() {
          categoriesList = categories;
          isLoadingCategories = false;
        });

        print('✅ Categories loaded: ${categoriesList.length}');
      } else {
        print('❌ Failed to load categories. Status: ${response.statusCode}');
        setState(() => isLoadingCategories = false);
      }
    } catch (e) {
      print('❌ Error fetching categories: $e');
      setState(() => isLoadingCategories = false);
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2015, 8),
      lastDate: DateTime(2101),
      builder: (context, child) => Theme(
        data: ThemeData.light().copyWith(
          colorScheme: const ColorScheme.light(primary: _blue),
        ),
        child: child!,
      ),
    );
    if (picked != null && picked != selectedDate) {
      setState(() => selectedDate = picked);
    }
  }

  Future<void> pickImage(ImageSource source) async {
    final pickedFile = await ImagePicker().pickImage(
      source: source,
      imageQuality: 70,
    );

    if (pickedFile != null) {
      File originalFile = File(pickedFile.path);
      File? compressedFile = await compressImage(originalFile);
      if (compressedFile != null) {
        int fileSize = await compressedFile.length();

        if (fileSize > 2 * 1024 * 1024) {
          print("❌ Image still too large");
          Alert(
            context: context,
            type: AlertType.error,
            title: "Image Too Large",
            desc: "Please select an image under 2MB.",
            buttons: [
              DialogButton(
                child: const Text("OK", style: TextStyle(color: Colors.white)),
                onPressed: () => Navigator.of(context).pop(),
                color: Colors.red,
              ),
            ],
          ).show();
          return;
        }

        setState(() {
          _imageFile = compressedFile;
          _imagePath = compressedFile.path;
          isVisible = true;
        });
      }
    }
  }

  Future<void> _sendExpenses() async {
    if (!_formKey.currentState!.validate()) return;

    final staffViewModel = Provider.of<StaffViewModel>(context, listen: false);
    final staffId = staffViewModel.currentStaff?.id;

    if (staffId == null) {
      print('❌ User not logged in');
      return;
    }

    String date = '${selectedDate.toLocal()}'.split(' ')[0];
    int categoryId = selectedCategory?.id ?? 0;
    String amount = amountController.text;
    String notes = descriptionNotes.text;

    var request = http.MultipartRequest(
      'POST',
      Uri.parse('https://jaldemo.bssstageserverforpanels.xyz/api/add_expense'),
    );

    request.fields['date'] = date;
    request.fields['category_id'] = categoryId.toString();
    request.fields['staff_id'] = staffId.toString();
    request.fields['amount'] = amount;
    request.fields['note'] = notes;

    if (_imageFile != null) {
      request.files.add(
          await http.MultipartFile.fromPath('expense_img', _imageFile!.path));
    }

    print('📤 Sending expense: $date, $categoryId, $staffId, $amount');

    try {
      Alert(
        context: context,
        type: AlertType.none,
        title: "Sending Expense...",
        content: const Column(
          children: [
            SizedBox(height: 10),
            CircularProgressIndicator(color: _blue),
          ],
        ),
        style:
            const AlertStyle(isOverlayTapDismiss: false, isCloseButton: false),
        buttons: [],
      ).show();

      final response = await request.send();
      final responseBody = await response.stream.bytesToString();
      Navigator.of(context).pop();

      if (response.statusCode == 200) {
        print('✅ Expense submitted successfully: $responseBody');
        Alert(
          context: context,
          type: AlertType.success,
          title: "Success",
          desc: "Expense sent successfully.",
          buttons: [
            DialogButton(
              child: const Text("OK", style: TextStyle(color: Colors.white)),
              onPressed: () {
                Navigator.of(context).pop();
                amountController.clear();
                descriptionNotes.clear();
                setState(() {
                  selectedDate = DateTime.now();
                  selectedCategory = null;
                  _imageFile = null;
                  _imagePath = null;
                  isVisible = false;
                });
              },
              color: Colors.green,
            ),
          ],
        ).show();
      } else {
        print('❌ Failed to submit expense: ${response.statusCode}');
        print('Response: $responseBody');
        Alert(
          context: context,
          type: AlertType.error,
          title: "Error",
          desc: "Failed to submit expense. Please try again.",
          buttons: [
            DialogButton(
              child: const Text("OK", style: TextStyle(color: Colors.white)),
              onPressed: () => Navigator.of(context).pop(),
              color: Colors.red,
            ),
          ],
        ).show();
      }
    } catch (e) {
      Navigator.of(context).pop();
      print('❌ Error submitting expense: $e');
      Alert(
        context: context,
        type: AlertType.error,
        title: "Error",
        desc: "Unexpected error occurred. Try again later.",
        buttons: [
          DialogButton(
            child: const Text("OK", style: TextStyle(color: Colors.white)),
            onPressed: () => Navigator.of(context).pop(),
            color: Colors.red,
          ),
        ],
      ).show();
    }
  }

  // ── Format date nicely ──
  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final dayName = days[date.weekday - 1];
    return '$dayName, ${date.day} ${months[date.month - 1]} ${date.year}';
  }

  // ── Reusable field label ──
  Widget _fieldLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: _labelColor,
          letterSpacing: 0.7,
        ),
      ),
    );
  }

  // ── Reusable tappable field (date, category) ──
  Widget _tappableField({
    required String value,
    required bool isEmpty,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: _fieldBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 13.5,
                color: isEmpty ? _labelColor : _valueColor,
                fontWeight: isEmpty ? FontWeight.w400 : FontWeight.w500,
              ),
            ),
            trailing ??
                const Icon(Icons.keyboard_arrow_down_rounded,
                    size: 18, color: _labelColor),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F5F7),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFF1A2340),
        foregroundColor: Colors.white,
        automaticallyImplyLeading: true,
        title: const Text(
          'Expenses',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: false,
      ),
      body: Column(
        children: [
          // ── Scrollable Form Body ──
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── DATE ──
                    _fieldLabel('DATE'),
                    _tappableField(
                      value: _formatDate(selectedDate),
                      isEmpty: false,
                      onTap: () => _selectDate(context),
                      trailing: const Icon(Icons.calendar_today_rounded,
                          size: 15, color: _blue),
                    ),
                    const SizedBox(height: 16),

                    // ── CATEGORY ──
                    _fieldLabel('CATEGORY'),
                    isLoadingCategories
                        ? Container(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              color: _fieldBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: _borderColor),
                            ),
                            child: const Center(
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: _blue),
                              ),
                            ),
                          )
                        : DropdownButtonFormField<Categories>(
                            value: selectedCategory,
                            onChanged: (Categories? newValue) =>
                                setState(() => selectedCategory = newValue),
                            items: categoriesList.map((category) {
                              return DropdownMenuItem(
                                value: category,
                                child: Text(
                                  category.name,
                                  style: const TextStyle(
                                      fontSize: 13.5, color: _valueColor),
                                ),
                              );
                            }).toList(),
                            dropdownColor: Colors.white,
                            icon: const Icon(Icons.keyboard_arrow_down_rounded,
                                size: 18, color: _labelColor),
                            style: const TextStyle(
                                fontSize: 13.5, color: _valueColor),
                            decoration: InputDecoration(
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              filled: true,
                              fillColor: _fieldBg,
                              hintText: 'Select category',
                              hintStyle: const TextStyle(
                                  fontSize: 13.5, color: _labelColor),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide:
                                    const BorderSide(color: _borderColor),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide:
                                    const BorderSide(color: _borderColor),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide:
                                    const BorderSide(color: _blue, width: 1.5),
                              ),
                              errorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(color: Colors.red),
                              ),
                              focusedErrorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                    color: Colors.red, width: 1.5),
                              ),
                            ),
                            validator: (value) => value == null
                                ? 'Please select a category'
                                : null,
                          ),
                    const SizedBox(height: 16),

                    // ── AMOUNT ──
                    _fieldLabel('AMOUNT'),
                    TextFormField(
                      controller: amountController,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(
                          fontSize: 13.5,
                          color: _valueColor,
                          fontWeight: FontWeight.w500),
                      decoration: InputDecoration(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        filled: true,
                        fillColor: _fieldBg,
                        hintText: 'Enter amount',
                        hintStyle:
                            const TextStyle(fontSize: 13.5, color: _labelColor),
                        prefixText: 'PKR  ',
                        prefixStyle: const TextStyle(
                            fontSize: 13.5,
                            color: _labelColor,
                            fontWeight: FontWeight.w500),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: _borderColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: _borderColor),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide:
                              const BorderSide(color: _blue, width: 1.5),
                        ),
                        errorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Colors.red),
                        ),
                        focusedErrorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide:
                              const BorderSide(color: Colors.red, width: 1.5),
                        ),
                      ),
                      validator: (value) => value == null || value.isEmpty
                          ? 'Please enter amount'
                          : null,
                    ),
                    const SizedBox(height: 16),

                    // ── DESCRIPTION / NOTES ──
                    _fieldLabel('DESCRIPTION / NOTES'),
                    TextFormField(
                      controller: descriptionNotes,
                      maxLines: 3,
                      style:
                          const TextStyle(fontSize: 13.5, color: _valueColor),
                      decoration: InputDecoration(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        filled: true,
                        fillColor: _fieldBg,
                        hintText: 'Add any notes or description...',
                        hintStyle:
                            const TextStyle(fontSize: 13.5, color: _labelColor),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: _borderColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: _borderColor),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide:
                              const BorderSide(color: _blue, width: 1.5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // ── RECEIPT IMAGE ──
                    _fieldLabel('RECEIPT IMAGE'),

                    if (isVisible && _imagePath != null) ...[
                      Container(
                        width: double.infinity,
                        height: 160,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _blue.withOpacity(0.3)),
                          color: _blueLight,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.file(
                                File(_imagePath!),
                                fit: BoxFit.cover,
                              ),
                              // Remove button top-right
                              Positioned(
                                top: 8,
                                right: 8,
                                child: GestureDetector(
                                  onTap: () => setState(() {
                                    _imageFile = null;
                                    _imagePath = null;
                                    isVisible = false;
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.all(5),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withOpacity(0.55),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Icon(Icons.close_rounded,
                                        color: Colors.white, size: 14),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      // ── CHANGE: Retake directly opens camera ──
                      GestureDetector(
                        onTap: () => pickImage(ImageSource.camera),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _blueLight,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: _blue.withOpacity(0.25)),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.refresh_rounded,
                                  size: 16, color: _blue),
                              SizedBox(width: 6),
                              Text(
                                'Retake Photo',
                                style: TextStyle(
                                    fontSize: 13,
                                    color: _blue,
                                    fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ] else ...[
                      // ── CHANGE: Upload zone directly opens camera ──
                      GestureDetector(
                        onTap: () => pickImage(ImageSource.camera),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 28),
                          decoration: BoxDecoration(
                            color: _blueLight,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _blue.withOpacity(0.3),
                              strokeAlign: BorderSide.strokeAlignInside,
                            ),
                          ),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: _blue.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(Icons.camera_alt_rounded,
                                    color: _blue, size: 24),
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'Tap to capture receipt',
                                style: TextStyle(
                                    fontSize: 13,
                                    color: _blue,
                                    fontWeight: FontWeight.w500),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Opens Camera',
                                style: TextStyle(
                                    fontSize: 11,
                                    color: _blue.withOpacity(0.55)),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (!isVisible)
                        Padding(
                          padding: const EdgeInsets.only(top: 6, left: 2),
                          child: Text(
                            'Please add a receipt image',
                            style: TextStyle(
                                fontSize: 11, color: Colors.red.shade400),
                          ),
                        ),
                    ],

                    const SizedBox(height: 32),

                    // ── SUBMIT BUTTON ──
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _sendExpenses,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _blue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        child: const Text(
                          'Submit Expense',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class Categories {
  final int id;
  final String name;
  Categories({required this.id, required this.name});

  factory Categories.fromJson(Map<String, dynamic> json) {
    return Categories(id: json['id'], name: json['name']);
  }
}
