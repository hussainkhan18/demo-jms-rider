import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:jms/models/staff_model.dart';
import 'package:jms/services/notification_service.dart';
import 'package:jms/view_models/riderlocation_view_model.dart';
import 'package:jms/view_models/staff_view_model.dart';
import 'package:jms/views/delivery_user_screens/orders_history.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'package:rflutter_alert/rflutter_alert.dart';
import 'package:url_launcher/url_launcher.dart';

class OngoingOrders extends StatefulWidget {
  @override
  State<OngoingOrders> createState() => _OngoingOrdersState();
}

class _OngoingOrdersState extends State<OngoingOrders> {
  Future<List<Order>>? futureOrders;
  List<Order> deliveredOrders = [];
  StreamSubscription<Position>? _positionStreamSubscription;
  double? _latitude;
  double? _longitude;
  Timer? locationUpdateTimer;
  Set<int> _updatingOrders = {};

  late final riderId;

  static const Color _blue = Color(0xFF1A3A5C);
  static const Color _bgColor = Color(0xFFEFF3F8);

  // ── INLINE STATUS HELPERS ──────────────────────────────
  String _getStatusText(int status) {
    switch (status) {
      case 0:
        return 'Ordered';
      case 1:
        return 'Assigned';
      case 2:
        return 'Preparing';
      case 3:
        return 'Dispatched';
      case 4:
        return 'Delivered';
      default:
        return 'Unknown';
    }
  }

  Color _getStatusBgColor(int status) {
    switch (status) {
      case 0:
        return const Color(0xFFE8F5E9);
      case 1:
        return const Color(0xFFE3F2FD);
      case 2:
        return const Color(0xFFFFF8E1);
      case 3:
        return const Color(0xFFFFEBEE);
      case 4:
        return const Color(0xFFE8F5E9);
      default:
        return Colors.grey;
    }
  }

  Color _getStatusTextClr(int status) {
    switch (status) {
      case 0:
        return const Color(0xFF2E7D32);
      case 1:
        return const Color(0xFF1565C0);
      case 2:
        return const Color(0xFFF57F17);
      case 3:
        return const Color(0xFFC62828);
      case 4:
        return const Color(0xFF2E7D32);
      default:
        return Colors.grey;
    }
  }

  Color _getStatusButtonBgColor(int status) {
    switch (status) {
      case 2:
        return const Color(0xFFFFF8E1);
      case 3:
        return const Color(0xFFFFEBEE);
      case 4:
        return const Color(0xFFE8F5E9);
      default:
        return Colors.white;
    }
  }

  // ── INIT ───────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    final staffViewModel = Provider.of<StaffViewModel>(context, listen: false);
    final user = staffViewModel.currentStaff;
    riderId = staffViewModel.currentStaff?.id;
    if (user != null) {
      futureOrders = fetchOrders(user.id.toString());
      _initializeLocationServices();
    } else {
      futureOrders = Future.error('User is not logged in');
    }
  }

  @override
  void dispose() {
    _stopLocationUpdates();
    stopLocationUpdateTimer();
    super.dispose();
  }

  // ── ALL LOGIC 100% SAME ────────────────────────────────

  void _initializeLocationServices() async {
    try {
      await _getCurrentLocationUpdate();
    } catch (e) {
      print('Error initializing location services: $e');
    }
  }

  Future<List<Order>> fetchOrders(String staffId) async {
    try {
      final response = await http.get(
        Uri.parse(
            'https://jaldemo.bssstageserverforpanels.xyz/api/get_orders/$staffId'),
        headers: {'Content-Type': 'application/json'},
      );
      if (response.statusCode == 200) {
        Map<String, dynamic> json = jsonDecode(response.body);
        if (json['success']) {
          List<dynamic> data = json['data'];
          return data.map((order) => Order.fromJson(order)).toList();
        } else {
          throw Exception('API returned success: false');
        }
      } else {
        throw Exception('HTTP ${response.statusCode}');
      }
    } catch (e) {
      print('Error fetching orders: $e');
      throw Exception('Failed to load orders: $e');
    }
  }

  Future<void> _getCurrentLocationUpdate() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception('Location permissions are denied');
        }
      }
      if (permission == LocationPermission.deniedForever) {
        throw Exception('Location permissions are permanently denied');
      }
      const LocationSettings locationSettings = LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      );
      _positionStreamSubscription?.cancel();
      _positionStreamSubscription =
          Geolocator.getPositionStream(locationSettings: locationSettings)
              .listen(
        (Position position) {
          if (mounted) {
            setState(() {
              _latitude = position.latitude;
              _longitude = position.longitude;
            });
          }
        },
        onError: (error) => print("Location stream error: $error"),
      );
    } catch (e) {
      print('Error getting location: $e');
    }
  }

  void refreshPage() {
    if (mounted) {
      setState(() {
        final staffId = Provider.of<StaffViewModel>(context, listen: false)
            .currentStaff
            ?.id
            .toString();
        if (staffId != null) {
          futureOrders = fetchOrders(staffId);
        }
      });
    }
  }

  void startLocationUpdateTimer(Order order, int status) {
    stopLocationUpdateTimer();
    locationUpdateTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      _getCurrentLocationUpdate();
      if (_latitude != null && _longitude != null) {
        _updateOrderLocation(order);
      }
    });
  }

  Future<void> _updateOrderLocation(Order order) async {
    if (_latitude == null || _longitude == null) return;
    try {
      await http.post(
        Uri.parse(
            'https://jaldemo.bssstageserverforpanels.xyz/api/update_location/${order.id}'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'longitude': _longitude.toString(),
          'latitude': _latitude.toString(),
        }),
      );
    } catch (e) {
      print('Error updating location: $e');
    }
  }

  void stopLocationUpdateTimer() {
    locationUpdateTimer?.cancel();
    locationUpdateTimer = null;
  }

  void _stopLocationUpdates() {
    _positionStreamSubscription?.cancel();
    _positionStreamSubscription = null;
  }

  Future<void> updateOrderStatus(
    Order order,
    int status, {
    String? emptyBottles,
    double? cashReceived,
    double? balance,
  }) async {
    if (_updatingOrders.contains(order.id)) return;
    _updatingOrders.add(order.id);
    try {
      final requestData = <String, dynamic>{'status': status};
      switch (status) {
        case 2:
          requestData['process_at'] = order.processAt?.toIso8601String() ??
              DateTime.now().toIso8601String();
          break;
        case 3:
          requestData['dispatched_at'] =
              order.dispatchedAt?.toIso8601String() ??
                  DateTime.now().toIso8601String();
          if (_latitude != null && _longitude != null) {
            final riderLocationProvider =
                Provider.of<RiderLocationProvider>(context, listen: false);
            riderLocationProvider.startLocationUpdatesByTime(riderId, order.id);
          }
          break;
        case 4:
          requestData['delivered_at'] = order.deliveredAt?.toIso8601String() ??
              DateTime.now().toIso8601String();
          break;
      }
      if (emptyBottles != null) requestData['bottle_recieved'] = emptyBottles;
      if (cashReceived != null) requestData['cash_received'] = cashReceived;
      if (balance != null) requestData['balance'] = balance;
      if (_longitude != null) requestData['longitude'] = _longitude.toString();
      if (_latitude != null) requestData['latitude'] = _latitude.toString();

      final response = await http
          .post(
            Uri.parse(
                'https://jaldemo.bssstageserverforpanels.xyz/api/status/${order.id}'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(requestData),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        if (json['success'] == 'true' || json['success'] == true) {
          if (mounted) {
            refreshPage();
            _showSnackbar(context, 'Order status updated successfully');
          }
        } else {
          throw Exception('API returned success: false');
        }
      } else {
        throw Exception('HTTP ${response.statusCode}');
      }
    } catch (e) {
      print('Error updating order status: $e');
      if (mounted) _showSnackbar(context, 'Failed to update order status: $e');
      rethrow;
    } finally {
      _updatingOrders.remove(order.id);
    }
  }

  bool _canUpdateToStatus(Order order, int targetStatus) {
    switch (targetStatus) {
      case 2:
        return order.status < 2;
      case 3:
        return order.status == 2;
      case 4:
        return order.status == 3;
      default:
        return false;
    }
  }

  String _getCannotUpdateMsg(Order order, int targetStatus) {
    if (order.status == 4) return 'Order is already complete.';
    switch (targetStatus) {
      case 2:
        if (order.status >= 2) return 'Order is already preparing or beyond.';
        break;
      case 3:
        if (order.status == 3) return 'Order is already dispatching.';
        if (order.status != 2)
          return 'Order must be in preparing status first.';
        break;
      case 4:
        if (order.status != 3)
          return 'Order must be in dispatching status first.';
        break;
    }
    return 'Cannot update status directly.';
  }

  String generateGoogleMapsUrl(String latitude, String longitude) {
    return 'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude';
  }

  void _showSnackbar(BuildContext context, String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ── BUILD ──────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFF1A2340),
        foregroundColor: Colors.white,
        automaticallyImplyLeading: true,
        title: const Text(
          'Ongoing Orders',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: false,
      ),
      body: FutureBuilder<List<Order>>(
        future: futureOrders,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: _blue));
          } else if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 48, color: Colors.red),
                  const SizedBox(height: 12),
                  Text('${snapshot.error}',
                      style: const TextStyle(color: Colors.red)),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: refreshPage,
                    style: ElevatedButton.styleFrom(backgroundColor: _blue),
                    child: const Text('Retry',
                        style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            );
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return RefreshIndicator(
              color: _blue,
              onRefresh: () async {
                refreshPage();
                await futureOrders;
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 200),
                  Center(
                    child: Text('No orders found',
                        style: TextStyle(color: Colors.grey, fontSize: 15)),
                  ),
                ],
              ),
            );
          } else {
            List<Order> orders = snapshot.data!.reversed.toList();
            return RefreshIndicator(
              color: _blue,
              onRefresh: () async {
                refreshPage();
                await futureOrders;
              },
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                itemCount: orders.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return const Padding(
                      padding: EdgeInsets.only(bottom: 14, top: 4),
                      // child: Row(
                      //   mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      //   children: [
                      //     Text(
                      //       'Ongoing Orders',
                      //       style: TextStyle(
                      //         fontSize: 17,
                      //         fontWeight: FontWeight.w700,
                      //         color: _blue,
                      //       ),
                      //     ),
                      //     // Container(
                      //     //   padding: const EdgeInsets.symmetric(
                      //     //       horizontal: 10, vertical: 4),
                      //     //   decoration: BoxDecoration(
                      //     //     color: Colors.white,
                      //     //     borderRadius: BorderRadius.circular(20),
                      //     //     border: Border.all(color: Colors.grey.shade200),
                      //     //   ),
                      //     //   child: Text(
                      //     //     '${orders.length} active',
                      //     //     style: const TextStyle(
                      //     //         fontSize: 11, color: Colors.grey),
                      //     //   ),
                      //     // ),
                      //   ],
                      // ),
                    );
                  }
                  final order = orders[index - 1];
                  return _buildOrderCard(context, order);
                },
              ),
            );
          }
        },
      ),
    );
  }

  // ── ORDER CARD ─────────────────────────────────────────
  Widget _buildOrderCard(BuildContext context, Order order) {
    if (order.status == 4 || deliveredOrders.contains(order)) {
      return const SizedBox.shrink();
    }

    String deliveredDate = '';
    if (order.assignedAt != null) {
      deliveredDate = DateFormat.yMd().format(order.assignedAt!);
    }

    bool isUpdating = _updatingOrders.contains(order.id);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1A3A5C).withOpacity(0.12),
            blurRadius: 16,
            spreadRadius: 0,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 4,
            spreadRadius: 0,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        children: [
          // ── HEADER ──────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: const BoxDecoration(
              color: _blue,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(14),
                topRight: Radius.circular(14),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Text(
                      'Order #${order.id}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      deliveredDate,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.white.withOpacity(0.55),
                      ),
                    ),
                  ],
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: _getStatusBgColor(order.status),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _getStatusText(order.status),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: _getStatusTextClr(order.status),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── BODY ────────────────────────────────────
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Progress bar
                _buildProgressBar(order),
                const SizedBox(height: 10),

                // Address + Total
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child:
                          _buildChip('ADDRESS', order.address, maxLines: null),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: _buildChip('TOTAL',
                          'Rs. ${order.totalAmount.toStringAsFixed(2)}'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Qty + Bottles
                Row(
                  children: [
                    Expanded(child: _buildChip('QTY', '${order.quantity}')),
                    const SizedBox(width: 8),
                    Expanded(
                        child: _buildChip('EMPTY BOTTLES', '${order.bottles}')),
                  ],
                ),
                const SizedBox(height: 8),

                // Items
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _bgColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ITEMS',
                        style: TextStyle(
                          fontSize: 9,
                          color: Colors.grey,
                          letterSpacing: 0.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      ...order.itemNames.asMap().entries.map((entry) {
                        final itemName = entry.value;
                        final itemPrice = order.unitPrices[entry.key];
                        return Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  itemName,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: _blue,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                'Rs.${itemPrice.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: _blue,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Status buttons
                if (isUpdating)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: CircularProgressIndicator(color: _blue),
                    ),
                  )
                else
                  Row(
                    children: [
                      _buildStatusBtn(context, order, 2, 'Preparing'),
                      const SizedBox(width: 5),
                      _buildStatusBtn(context, order, 3, 'Dispatched'),
                      const SizedBox(width: 5),
                      _buildStatusBtn(context, order, 4, 'Delivered',
                          isDelivered: true),
                    ],
                  ),
                const SizedBox(height: 8),

                // Directions button
                GestureDetector(
                  onTap: () {
                    final url =
                        generateGoogleMapsUrl(order.latitude, order.longitude);
                    launchUrl(Uri.parse(url));
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      border: Border.all(color: _blue),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.location_on_outlined,
                            color: _blue, size: 14),
                        SizedBox(width: 6),
                        Text(
                          'Get Google Directions',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _blue,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── PROGRESS BAR ───────────────────────────────────────
  Widget _buildProgressBar(Order order) {
    final steps = ['Assigned', 'Preparing', 'Dispatch', 'Delivered'];

    return Column(
      children: [
        Row(
          children: List.generate(steps.length * 2 - 1, (i) {
            if (i.isOdd) {
              final passedStep = (i ~/ 2) + 1;
              final filled = order.status >= passedStep;
              return Expanded(
                child: Container(
                  height: 2,
                  color:
                      filled ? const Color(0xFF2E7D32) : Colors.grey.shade200,
                ),
              );
            } else {
              final stepIndex = i ~/ 2;
              final stepVal = stepIndex + 1;
              final isDone = order.status >= stepVal;
              final isActive = order.status + 1 == stepVal;

              return Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDone
                      ? const Color(0xFF2E7D32)
                      : isActive
                          ? Colors.white
                          : Colors.grey.shade200,
                  border: isActive
                      ? Border.all(
                          color: _getStatusTextClr(order.status), width: 2)
                      : null,
                ),
                child: isDone
                    ? const Icon(Icons.check, size: 10, color: Colors.white)
                    : isActive
                        ? Center(
                            child: Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _getStatusTextClr(order.status),
                              ),
                            ),
                          )
                        : null,
              );
            }
          }),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(steps.length, (i) {
            final stepVal = i + 1;
            final isDone = order.status >= stepVal;
            final isActive = order.status + 1 == stepVal;
            return Text(
              steps[i],
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: isDone
                    ? const Color(0xFF2E7D32)
                    : isActive
                        ? _getStatusTextClr(order.status)
                        : Colors.grey.shade400,
              ),
            );
          }),
        ),
      ],
    );
  }

  // ── INFO CHIP ──────────────────────────────────────────
  Widget _buildChip(String label, String value, {int? maxLines = 1}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: _bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 9, color: Colors.grey, letterSpacing: 0.3)),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: _blue,
            ),
            overflow:
                maxLines == null ? TextOverflow.visible : TextOverflow.ellipsis,
            maxLines: maxLines,
            softWrap: true,
          ),
        ],
      ),
    );
  }

  // ── STATUS BUTTON ──────────────────────────────────────
  Widget _buildStatusBtn(
    BuildContext context,
    Order order,
    int targetStatus,
    String buttonText, {
    bool isDelivered = false,
  }) {
    final bool canUpdate = _canUpdateToStatus(order, targetStatus);
    final bool isCurrentStatus = order.status == targetStatus;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (canUpdate) {
            if (isDelivered) {
              _showDeliveredDialog(context, order);
            } else {
              _showConfirmationDialog(context, order, targetStatus, buttonText);
            }
          } else {
            _showSnackbar(context, _getCannotUpdateMsg(order, targetStatus));
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isCurrentStatus
                ? _getStatusButtonBgColor(targetStatus)
                : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isCurrentStatus
                  ? _getStatusTextClr(targetStatus)
                  : Colors.grey.shade200,
            ),
          ),
          child: Text(
            buttonText,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: isCurrentStatus
                  ? _getStatusTextClr(targetStatus)
                  : canUpdate
                      ? Colors.grey.shade600
                      : Colors.grey.shade400,
            ),
          ),
        ),
      ),
    );
  }

  // ── DIALOGS — 100% SAME ────────────────────────────────
  void _showConfirmationDialog(
      BuildContext context, Order order, int status, String statusText) {
    Alert(
      context: context,
      type: AlertType.warning,
      title: "Confirm Status Update",
      desc: "Do you really want to update the status to $statusText?",
      style: AlertStyle(
        animationType: AnimationType.fromTop,
        isOverlayTapDismiss: false,
        alertBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.0),
          side: const BorderSide(color: Colors.grey),
        ),
        titleStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        descStyle: const TextStyle(fontSize: 16),
      ),
      buttons: [
        DialogButton(
          child: const Text("Cancel",
              style: TextStyle(color: Colors.white, fontSize: 18)),
          onPressed: () => Navigator.of(context).pop(),
          color: Colors.grey,
        ),
        DialogButton(
          child: const Text("Yes",
              style: TextStyle(color: Colors.white, fontSize: 18)),
          onPressed: () async {
            Navigator.of(context).pop();
            try {
              await updateOrderStatus(order, status);
              if (status == 3) startLocationUpdateTimer(order, status);
            } catch (e) {
              _showSnackbar(context, 'Failed to update status: $e');
            }
          },
          color: Colors.green,
        ),
      ],
    ).show();
  }

  void _showDeliveredDialog(BuildContext context, Order order) {
    double dialogWidth = MediaQuery.of(context).size.width * 0.8;
    double buttonWidth = dialogWidth * 0.3;

    final bottlesController = TextEditingController();
    final cashReceivedController = TextEditingController();
    final balanceController = TextEditingController();
    final totalBillingController = TextEditingController();
    totalBillingController.text = order.totalAmount.toStringAsFixed(2);

    final formKey = GlobalKey<FormState>();

    Alert(
      context: context,
      title: "Delivered",
      style: AlertStyle(
        animationType: AnimationType.fromTop,
        isOverlayTapDismiss: false,
        alertBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.0),
          side: const BorderSide(color: Colors.blueAccent),
        ),
        titleStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
      ),
      content: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.receipt_long, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Total Billing',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  // ── FIX: Flexible wrap so large amounts don't overflow ──
                  Flexible(
                    child: Text(
                      order.totalAmount.toStringAsFixed(2),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.end,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: bottlesController,
              decoration: const InputDecoration(
                labelText: 'Received Empty Bottles',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.local_drink),
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: cashReceivedController,
              decoration: const InputDecoration(
                labelText: 'Cash Received',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.attach_money),
              ),
              keyboardType: TextInputType.number,
              validator: (value) {
                double totalAmount = order.totalAmount;
                double cashReceived = double.tryParse(value ?? '') ?? 0.0;

                if (cashReceived > totalAmount) {
                  return 'Cash received cannot exceed total amount (${totalAmount.toStringAsFixed(2)})';
                }
                if (cashReceived < 0) {
                  return 'Cash received cannot be negative';
                }
                return null;
              },
              onChanged: (value) {
                double totalAmount = order.totalAmount;
                double cashReceived = double.tryParse(value) ?? 0.0;
                double balance = totalAmount - cashReceived;
                balanceController.text = balance.toStringAsFixed(2);
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: balanceController,
              decoration: const InputDecoration(
                labelText: 'Balance',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.account_balance_wallet),
              ),
              keyboardType: TextInputType.number,
              readOnly: true,
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
      buttons: [
        DialogButton(
          child: const Text("Cancel",
              style: TextStyle(color: Colors.white, fontSize: 18)),
          onPressed: () => Navigator.of(context).pop(),
          color: Colors.grey,
          width: buttonWidth,
        ),
        DialogButton(
          child: const Text("Done",
              style: TextStyle(color: Colors.white, fontSize: 18)),
          onPressed: () async {
            if (!formKey.currentState!.validate()) {
              return; // Block submission if validation fails
            }

            Navigator.of(context).pop();

            try {
              int emptyBottles = int.tryParse(bottlesController.text) ?? 0;
              double cashReceived =
                  double.tryParse(cashReceivedController.text) ?? 0.0;
              double balance = double.tryParse(balanceController.text) ?? 0.0;

              await updateOrderStatus(
                order,
                4,
                emptyBottles: emptyBottles.toString(),
                cashReceived: cashReceived,
                balance: balance,
              );

              stopLocationUpdateTimer();

              if (mounted) {
                setState(() {
                  deliveredOrders.add(order);
                });
              }
            } catch (e) {
              _showSnackbar(context, 'Failed to mark as delivered: $e');
            }
          },
          color: Colors.blueAccent,
          width: buttonWidth,
        ),
      ],
    ).show();
  }
}
