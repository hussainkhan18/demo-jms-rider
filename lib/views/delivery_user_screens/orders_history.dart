import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:jms/models/staff_model.dart';
import 'package:jms/view_models/staff_view_model.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
// import 'package:rflutter_alert/rflutter_alert.dart';
import 'package:path_provider/path_provider.dart';
// import '/helper/style.dart' as style;

class OrderHistoryPage extends StatefulWidget {
  const OrderHistoryPage({super.key});

  @override
  State<OrderHistoryPage> createState() => _OrderHistoryPageState();
}

class _OrderHistoryPageState extends State<OrderHistoryPage> {
  Future<List<Order>>? futureOrders;
  bool _isLoading = false;

  static const Color _blue = Color(0xFF1A3A5C);
  // static const Color _bgColor = Color(0xFFF0F4F8);
  static const Color _green = Color(0xFF1D9E75);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final staffViewModel =
          Provider.of<StaffViewModel>(context, listen: false);
      final user = staffViewModel.currentStaff;
      if (user != null) {
        setState(() {
          futureOrders = fetchOrders(user.id.toString());
        });
      } else {
        setState(() {
          futureOrders = Future.error('User is not logged in');
        });
      }
    });
  }

  Future<List<Order>> fetchOrders(String staffId) async {
    final response = await http.get(Uri.parse(
        'https://jaldemo.bssstageserverforpanels.xyz/api/get_orders/$staffId'));

    if (response.statusCode == 200) {
      Map<String, dynamic> json = jsonDecode(response.body);
      if (json['success']) {
        List<dynamic> data = json['data'];
        return data.map((order) => Order.fromJson(order)).toList();
      } else {
        throw Exception('Failed to load orders');
      }
    } else {
      throw Exception('Failed to load orders');
    }
  }

  @override
  Widget build(BuildContext context) {
    final staffViewModel = Provider.of<StaffViewModel>(context, listen: false);
    final staff = staffViewModel.currentStaff;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F5F7),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFF1A2340),
        foregroundColor: Colors.white,
        automaticallyImplyLeading: true,
        title: const Text(
          'History',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: false,
      ),
      body: SafeArea(
        child: Stack(
          children: [
            FutureBuilder<List<Order>>(
              future: futureOrders,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                      child: CircularProgressIndicator(color: _blue));
                } else if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Center(child: Text('No orders found'));
                } else {
                  List<Order> completedOrders =
                      snapshot.data!.where((o) => o.status == 4).toList();

                  if (completedOrders.isEmpty) {
                    return const Center(
                        child: Text('No completed orders found'));
                  }

                  completedOrders.sort((a, b) {
                    if (a.deliveredAt == null && b.deliveredAt == null)
                      return 0;
                    if (a.deliveredAt == null) return 1;
                    if (b.deliveredAt == null) return -1;
                    return b.deliveredAt!.compareTo(a.deliveredAt!);
                  });

                  return CustomScrollView(
                    slivers: [
                      // ── APP BAR ──────────────────────────────
                      // SliverAppBar(
                      //   backgroundColor: Colors.white,
                      //   elevation: 0,
                      //   pinned: true,
                      //   iconTheme: const IconThemeData(color: _blue),
                      //   title: const Text(
                      //     'Order History',
                      //     style: TextStyle(
                      //       color: _blue,
                      //       fontSize: 17,
                      //       fontWeight: FontWeight.w700,
                      //     ),
                      //   ),
                      //   actions: [
                      //     Container(
                      //       margin: const EdgeInsets.only(right: 16),
                      //       padding: const EdgeInsets.symmetric(
                      //           horizontal: 12, vertical: 5),
                      //       decoration: BoxDecoration(
                      //         color: _blue,
                      //         borderRadius: BorderRadius.circular(20),
                      //       ),
                      //       child: Text(
                      //         '${completedOrders.length} orders',
                      //         style: const TextStyle(
                      //           color: Colors.white,
                      //           fontSize: 11,
                      //           fontWeight: FontWeight.w600,
                      //         ),
                      //       ),
                      //     ),
                      //   ],
                      //   bottom: PreferredSize(
                      //     preferredSize: const Size.fromHeight(0.5),
                      //     child:
                      //         Container(height: 0.5, color: Colors.grey.shade200),
                      //   ),
                      // ),

                      // ── RECEIPT LIST ─────────────────────────
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(14, 16, 14, 24),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: _buildReceiptCard(
                                  context, completedOrders[index], staff),
                            ),
                            childCount: completedOrders.length,
                          ),
                        ),
                      ),
                    ],
                  );
                }
              },
            ),
            if (_isLoading)
              Container(
                color: Colors.black54,
                child: const Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
  }

  // ── RECEIPT CARD ───────────────────────────────────────
  Widget _buildReceiptCard(BuildContext context, Order order, Staff? staff) {
    final deliveredDate = order.deliveredAt != null
        ? DateFormat('dd MMM yyyy').format(order.deliveredAt!)
        : '';

    return GestureDetector(
      onTap: () => _showOrderDialog(context, order, staff),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header ──────────────────────────────────────
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: Color(0xFF1A3A5C),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Order #${order.id}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        deliveredDate,
                        style: const TextStyle(
                            fontSize: 11, color: Colors.white60),
                      ),
                      const SizedBox(height: 2),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: _green.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'Delivered',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: _green,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // ── Body ────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Address
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.location_on_outlined,
                          size: 14, color: _blue.withOpacity(0.6)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          order.address,
                          style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                              height: 1.4),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),
                  Divider(color: Colors.grey.shade100, height: 1),
                  const SizedBox(height: 12),

                  // Items
                  ...order.itemNames.asMap().entries.map((entry) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              entry.value,
                              style: TextStyle(
                                  fontSize: 13, color: Colors.grey.shade700),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            'Rs.${order.unitPrices[entry.key].toStringAsFixed(2)}',
                            style: TextStyle(
                                fontSize: 13, color: Colors.grey.shade500),
                          ),
                        ],
                      ),
                    );
                  }),

                  const SizedBox(height: 10),
                  Divider(color: Colors.grey.shade100, height: 1),
                  const SizedBox(height: 12),

                  // Totals
                  _buildTotalRow('Total billed',
                      'Rs.${order.totalAmount.toStringAsFixed(2)}'),
                  const SizedBox(height: 6),
                  _buildTotalRow('Cash received',
                      'Rs.${order.cashReceived.toStringAsFixed(2)}'),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Balance',
                          style: TextStyle(
                              fontSize: 13, color: Colors.grey.shade500)),
                      Text(
                        'Rs.${order.balance.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _green,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),
                  Divider(color: Colors.grey.shade100, height: 1),
                  const SizedBox(height: 12),

                  // Footer
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0F2F8),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.water_drop_outlined,
                                size: 12, color: Colors.grey.shade500),
                            const SizedBox(width: 4),
                            Text(
                              'Empty bottles: ${order.bottles}',
                              style: TextStyle(
                                  fontSize: 11, color: Colors.grey.shade500),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _showOrderDialog(context, order, staff),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE6F1FB),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.picture_as_pdf_outlined,
                                  size: 13, color: Color(0xFF185FA5)),
                              SizedBox(width: 5),
                              Text(
                                'Generate PDF',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF185FA5),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTotalRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
        Text(value,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF333333))),
      ],
    );
  }

  // ── DIALOG ────────────────────────────────────────────
  // ── DIALOG ────────────────────────────────────────────
  void _showOrderDialog(BuildContext context, Order order, Staff? staff) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── Info icon ──
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: _blue, width: 2),
                ),
                child: const Center(
                  child: Text(
                    'i',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: _blue,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // ── Title ──
              Text(
                'Order #${order.id}',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),

              // ── Description ──
              const Text(
                'Would you like to generate a PDF for this order?',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: Colors.black54),
              ),
              const SizedBox(height: 24),

              // ── Buttons ──
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      style: TextButton.styleFrom(
                        backgroundColor: Colors.grey.shade400,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextButton(
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        setState(() => _isLoading = true);
                        await _makePdf(order, staff);
                        setState(() => _isLoading = false);
                      },
                      style: TextButton.styleFrom(
                        backgroundColor: _blue,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Text(
                        'Make PDF',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── PDF — 100% SAME ───────────────────────────────────
  Future<void> _makePdf(Order order, Staff? staff) async {
    final doc = pw.Document();
    final dateFormatter = DateFormat('yyyy-MM-dd');
    final deliveredDate = order.deliveredAt != null
        ? dateFormatter.format(order.deliveredAt!)
        : '';
    List<String> quantities =
        order.quantity.split(',').map((q) => q.trim()).toList();

    final imageUrl = staff!.companyImg;
    final response = await http.get(Uri.parse(imageUrl));
    if (response.statusCode == 200) {
      final Uint8List imageData = response.bodyBytes;
      final image = pw.MemoryImage(imageData);

      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('${staff.companyName}',
                        style: pw.TextStyle(fontSize: 32)),
                    pw.Container(
                      width: 120,
                      height: 120,
                      child: pw.Image(image),
                    ),
                  ],
                ),
                pw.Text('Order #${order.id}',
                    style: pw.TextStyle(fontSize: 20)),
                pw.SizedBox(height: 6),
                pw.Text('Address: ${order.address}',
                    style: pw.TextStyle(fontSize: 20)),
                pw.SizedBox(height: 2),
                pw.Text('Customer Name: ${order.customerName}',
                    style: pw.TextStyle(fontSize: 20)),
                pw.Text('Delivered By: ${staff.name}',
                    style: pw.TextStyle(fontSize: 20)),
                pw.SizedBox(height: 2),
                pw.Text('Customer Empty Bottles: ${order.bottles}',
                    style: pw.TextStyle(fontSize: 20)),
                pw.SizedBox(height: 2),
                pw.Text('Delivered At: $deliveredDate',
                    style: pw.TextStyle(fontSize: 20)),
                pw.SizedBox(height: 2),
                pw.Text('Order Details:',
                    style: pw.TextStyle(
                        fontSize: 20, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 2),
                pw.Table.fromTextArray(
                  headers: ['Item Name', 'Qty', 'Unit Price'],
                  data: List.generate(order.itemNames.length, (index) {
                    return [
                      order.itemNames[index],
                      quantities[index],
                      'Rs.${order.unitPrices[index].toStringAsFixed(2)}',
                    ];
                  }),
                  cellAlignment: pw.Alignment.centerLeft,
                  headerStyle: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold, fontSize: 28),
                  cellStyle: pw.TextStyle(fontSize: 28),
                ),
                pw.SizedBox(height: 5),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Build Amount : ',
                        style: pw.TextStyle(fontSize: 26)),
                    pw.Text('Rs.${order.totalAmount.toStringAsFixed(2)}',
                        style: pw.TextStyle(fontSize: 26)),
                  ],
                ),
                pw.Divider(),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Received Amount: ',
                        style: pw.TextStyle(fontSize: 26)),
                    pw.Text('Rs.${order.cashReceived.toStringAsFixed(2)}',
                        style: pw.TextStyle(fontSize: 26)),
                  ],
                ),
                pw.Divider(),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Total Balance: ',
                        style: pw.TextStyle(
                            fontSize: 26, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Rs.${order.balance.toStringAsFixed(2)}',
                        style: pw.TextStyle(
                            fontSize: 26, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
              ],
            );
          },
        ),
      );

      final output = await getTemporaryDirectory();
      final file = File('${output.path}/order_${order.id}.pdf');
      await file.writeAsBytes(await doc.save());
      await Printing.sharePdf(
          bytes: await doc.save(), filename: 'order_${order.id}.pdf');
    } else {
      print('Failed to load image');
    }
  }
}
