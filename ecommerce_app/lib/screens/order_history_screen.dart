import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:ecommerce_app/widgets/order_card.dart';
import 'package:intl/intl.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  final User? _user = FirebaseAuth.instance.currentUser;
  String _userRole = 'user';
  bool _isLoadingRole = true;
  String _selectedStatus = 'all';

  final List<String> _statusTabs = [
    'all',
    'pending',
    'processing',
    'shipped',
    'delivered',
    'cancelled'
  ];

  final Map<String, String> _statusLabels = {
    'all': 'All Orders',
    'pending': 'Pending',
    'processing': 'Processing',
    'shipped': 'Shipped',
    'delivered': 'Delivered',
    'cancelled': 'Cancelled',
  };

  final Map<String, Color> _statusColors = {
    'all': Color(0xFF2E7D32),
    'pending': Colors.orange,
    'processing': Colors.blue,
    'shipped': Colors.purple,
    'delivered': Colors.green,
    'cancelled': Colors.red,
  };

  @override
  void initState() {
    super.initState();
    _fetchUserRole();
  }

  Future<void> _fetchUserRole() async {
    if (_user == null) {
      setState(() => _isLoadingRole = false);
      return;
    }

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(_user!.uid)
          .get();

      if (doc.exists && doc.data() != null) {
        setState(() {
          _userRole = doc.data()!['role'] ?? 'user';
          _isLoadingRole = false;
        });
      } else {
        setState(() {
          _userRole = 'user';
          _isLoadingRole = false;
        });
      }
    } catch (e) {
      print("Error fetching user role: $e");
      setState(() => _isLoadingRole = false);
    }
  }

  Widget _buildStatusFilterChips() {
    return Container(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: _statusTabs.map((status) {
            final isSelected = _selectedStatus == status;
            return FilterChip(
              label: Text(
                _statusLabels[status]!,
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.black87,
                  fontWeight: FontWeight.w500,
                  fontSize: 12,
                  fontFamily: 'Roboto',
                ),
              ),
              selected: isSelected,
              onSelected: (selected) {
                setState(() {
                  _selectedStatus = status;
                });
              },
              backgroundColor: Colors.grey[100],
              selectedColor: _statusColors[status],
              checkmarkColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildEmptyState(String status) {
    final emptyMessages = {
      'all': 'No orders found',
      'pending': 'No pending orders',
      'processing': 'No orders in processing',
      'shipped': 'No shipped orders',
      'delivered': 'No delivered orders',
      'cancelled': 'No cancelled orders',
    };

    final emptyIcons = {
      'all': Icons.shopping_bag_outlined,
      'pending': Icons.pending_actions_outlined,
      'processing': Icons.build_circle_outlined,
      'shipped': Icons.local_shipping_outlined,
      'delivered': Icons.assignment_turned_in_outlined,
      'cancelled': Icons.cancel_outlined,
    };

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            emptyIcons[status],
            size: 80,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            emptyMessages[status]!,
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
              fontFamily: 'Roboto',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            status == 'all'
                ? _userRole == 'admin'
                ? 'When customers place orders, they will appear here.'
                : 'Your orders will appear here once you make a purchase.'
                : 'Orders with "$_selectedStatus" status will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.grey[500],
              fontFamily: 'Roboto',
            ),
          ),
        ],
      ),
    );
  }

  Stream<QuerySnapshot> _getOrdersStream() {
    if (_userRole == 'admin') {
      return FirebaseFirestore.instance
          .collection('orders')
          .orderBy('createdAt', descending: true)
          .snapshots();
    } else {
      return FirebaseFirestore.instance
          .collection('orders')
          .where('userId', isEqualTo: _user!.uid)
          .orderBy('createdAt', descending: true)
          .snapshots();
    }
  }

  String _getProductNames(List<dynamic> items) {
    if (items.isEmpty) return 'No items';

    final productNames = <String>[];

    for (var item in items) {
      if (item is Map<String, dynamic>) {
        final productName = item['name']?.toString() ?? item['productName']?.toString() ?? 'Unknown Product';
        final quantity = item['quantity']?.toString() ?? '1';
        productNames.add('$productName (x$quantity)');
      }
    }

    if (productNames.length > 3) {
      return '${productNames.take(3).join(', ')} +${productNames.length - 3} more';
    } else {
      return productNames.join(', ');
    }
  }

  String? _getFirstProductImage(List<dynamic> items) {
    if (items.isEmpty) return null;

    for (var item in items) {
      if (item is Map<String, dynamic>) {
        final imageUrl = item['imageUrl']?.toString() ?? item['productImage']?.toString();
        if (imageUrl != null && imageUrl.isNotEmpty) {
          return imageUrl;
        }
      }
    }

    return null;
  }

  Color _getStatusColor(String status) {
    final normalizedStatus = status.toLowerCase();
    return _statusColors[normalizedStatus] ?? Colors.grey;
  }

  Widget _buildProductList(List<dynamic> items) {
    if (items.isEmpty) {
      return Text(
        'No items in this order',
        style: TextStyle(
          fontSize: 14,
          color: Colors.grey[600],
          fontFamily: 'Roboto',
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < items.length; i++)
          if (i < 3)
            _buildProductItem(items[i]),
        if (items.length > 3)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '+ ${items.length - 3} more items',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[500],
                fontStyle: FontStyle.italic,
                fontFamily: 'Roboto',
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildProductItem(dynamic itemData) {
    if (itemData is! Map<String, dynamic>) {
      return SizedBox();
    }

    final productName = itemData['name']?.toString() ?? 'Unknown Product';
    final quantity = itemData['quantity']?.toString() ?? '1';
    final price = (itemData['price'] as num?)?.toDouble() ?? 0.0;
    final totalPrice = price * int.parse(quantity);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  productName,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    fontFamily: 'Roboto',
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Quantity: $quantity',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                        fontFamily: 'Roboto',
                      ),
                    ),
                    Text(
                      '₱${totalPrice.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                        fontWeight: FontWeight.w500,
                        fontFamily: 'Roboto',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _userRole == 'admin' ? 'Order Management' : 'My Orders',
          style: const TextStyle(
            fontFamily: 'Roboto',
            color: Colors.white, // Ensure title is visible
          ),
        ),
        backgroundColor: const Color(0xFF2E7D32),
        foregroundColor: Colors.white, // This makes the back button white
        elevation: 0,
        // Explicitly set the back button color and ensure it's visible
        iconTheme: const IconThemeData(
          color: Colors.white, // White back button
          size: 24, // Appropriate size
        ),
        // Ensure the back button appears
        automaticallyImplyLeading: true,
      ),
      body: _user == null
          ? const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.person_off, size: 80, color: Colors.grey),
            SizedBox(height: 16),
            Text(
              'Please log in to view orders',
              style: TextStyle(fontSize: 18, color: Colors.grey, fontFamily: 'Roboto'),
            ),
          ],
        ),
      )
          : _isLoadingRole
          ? const Center(child: CircularProgressIndicator())
          : Column(
        children: [
          _buildStatusFilterChips(),
          const SizedBox(height: 8),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _getOrdersStream(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error_outline, size: 64, color: Colors.red),
                        const SizedBox(height: 16),
                        Text(
                          'Error loading orders\n${snapshot.error}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.red, fontFamily: 'Roboto'),
                        ),
                      ],
                    ),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return _buildEmptyState(_selectedStatus);
                }

                final orderDocs = snapshot.data!.docs;

                final filteredOrders = orderDocs.where((doc) {
                  final orderData = doc.data() as Map<String, dynamic>;
                  final status = orderData['status']?.toString().toLowerCase() ?? 'pending';

                  if (_selectedStatus == 'all') {
                    return true;
                  } else {
                    return status == _selectedStatus;
                  }
                }).toList();

                if (filteredOrders.isEmpty) {
                  return _buildEmptyState(_selectedStatus);
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: filteredOrders.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final orderDoc = filteredOrders[index];
                    final orderData = orderDoc.data() as Map<String, dynamic>;

                    final items = orderData['items'] as List<dynamic>? ?? [];
                    final totalAmount = orderData['totalPriceWithVat'] ?? orderData['totalAmount'] ?? 0.0;
                    final itemCount = orderData['itemCount'] ?? items.length;
                    final orderDate = orderData['createdAt'] != null
                        ? (orderData['createdAt'] as Timestamp).toDate()
                        : DateTime.now();
                    final orderStatus = orderData['status']?.toString() ?? 'pending';

                    final formattedDate = DateFormat('MMM dd, yyyy').format(orderDate);
                    final formattedTime = DateFormat('hh:mm a').format(orderDate);

                    return Card(
                      elevation: 2,
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Order Header with Order ID and Status
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Order #${orderDoc.id.substring(0, 8).toUpperCase()}',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          fontFamily: 'Roboto',
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$formattedDate at $formattedTime',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                          fontFamily: 'Roboto',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: _getStatusColor(orderStatus),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    orderStatus.toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Roboto',
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 12),

                            // Item Count Summary
                            Row(
                              children: [
                                Icon(Icons.shopping_bag_outlined, size: 16, color: Colors.grey[600]),
                                const SizedBox(width: 4),
                                Text(
                                  '$itemCount item${itemCount > 1 ? 's' : ''}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey[600],
                                    fontWeight: FontWeight.w500,
                                    fontFamily: 'Roboto',
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 12),

                            // Product List
                            _buildProductList(items),

                            const SizedBox(height: 12),

                            // Order Footer with Total Amount
                            Container(
                              padding: const EdgeInsets.only(top: 12),
                              decoration: BoxDecoration(
                                border: Border(
                                  top: BorderSide(color: Colors.grey[300]!),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Total Amount:',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.grey[700],
                                      fontFamily: 'Roboto',
                                    ),
                                  ),
                                  Text(
                                    '₱${(totalAmount is num ? totalAmount.toDouble() : 0.0).toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF2E7D32),
                                      fontFamily: 'Roboto',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}