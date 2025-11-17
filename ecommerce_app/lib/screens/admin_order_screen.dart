import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class AdminOrderScreen extends StatefulWidget {
  const AdminOrderScreen({super.key});

  @override
  State<AdminOrderScreen> createState() => _AdminOrderScreenState();
}

class _AdminOrderScreenState extends State<AdminOrderScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  String _selectedStatus = 'all'; // Default to show all orders

  // Define status tabs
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
    'all': Colors.grey,
    'pending': Colors.orange,
    'processing': Colors.blue,
    'shipped': Colors.deepPurple,
    'delivered': Colors.green,
    'cancelled': Colors.red,
  };

  Future<void> _updateOrderStatus(String orderId, String newStatus, String userId) async {
    try {
      await _firestore.collection('orders').doc(orderId).update({
        'status': newStatus,
      });

      await _firestore.collection('notifications').add({
        'userId': userId,
        'title': 'Order Status Updated',
        'body': 'Your order ($orderId) has been updated to "$newStatus".',
        'orderId': orderId,
        'createdAt': FieldValue.serverTimestamp(),
        'isRead': false,
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Order status updated!')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update status: $e')),
      );
    }
  }

  void _showStatusDialog(String orderId, String currentStatus, String userId) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        const statuses = ['Pending', 'Processing', 'Shipped', 'Delivered', 'Cancelled'];

        return AlertDialog(
          title: const Text('Update Order Status'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: statuses.map((status) {
              return ListTile(
                title: Text(status),
                trailing: currentStatus == status ? const Icon(Icons.check) : null,
                onTap: () {
                  _updateOrderStatus(orderId, status, userId);
                  Navigator.of(dialogContext).pop();
                },
              );
            }).toList(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            )
          ],
        );
      },
    );
  }

  // Function to get product names from order items
  String _getProductNames(List<dynamic> items) {
    if (items.isEmpty) return 'No items';

    final productNames = <String>[];

    for (var item in items) {
      if (item is Map<String, dynamic>) {
        final productName = item['name']?.toString() ?? 'Unknown Product';
        final quantity = item['quantity']?.toString() ?? '1';
        productNames.add('$productName (x$quantity)');
      }
    }

    // Limit to first 3 products to avoid overflow
    if (productNames.length > 3) {
      return '${productNames.take(3).join(', ')} +${productNames.length - 3} more';
    } else {
      return productNames.join(', ');
    }
  }

  // Build status filter chips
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

  // Build empty state for each status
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
        title: const Text('Manage Orders'),
      ),
      body: Column(
        children: [
          // Status Filter Tabs
          _buildStatusFilterChips(),
          const SizedBox(height: 8),

          // Orders List
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _firestore
                  .collection('orders')
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return _buildEmptyState(_selectedStatus);
                }

                final orders = snapshot.data!.docs;

                // Filter orders by selected status
                final filteredOrders = orders.where((order) {
                  final orderData = order.data() as Map<String, dynamic>;
                  final status = orderData['status']?.toString().toLowerCase() ?? 'pending';

                  if (_selectedStatus == 'all') {
                    return true; // Show all orders
                  } else {
                    return status == _selectedStatus; // Show only orders with matching status
                  }
                }).toList();

                if (filteredOrders.isEmpty) {
                  return _buildEmptyState(_selectedStatus);
                }

                return ListView.builder(
                  itemCount: filteredOrders.length,
                  itemBuilder: (context, index) {
                    final order = filteredOrders[index];
                    final orderData = order.data() as Map<String, dynamic>;

                    final Timestamp? timestamp = orderData['createdAt'];
                    final String formattedDate = timestamp != null
                        ? DateFormat('MM/dd/yyyy hh:mm a').format(timestamp.toDate())
                        : 'No date';

                    final String status = orderData['status'] ?? 'Unknown';
                    final double totalPrice = (orderData['totalPriceWithVat'] as num? ?? 0.0).toDouble();
                    final String formattedTotal = '₱${totalPrice.toStringAsFixed(2)}';
                    final String userId = orderData['userId'] ?? 'Unknown User';

                    // Get items and product names
                    final List<dynamic> items = orderData['items'] as List<dynamic>? ?? [];
                    final String productNames = _getProductNames(items);
                    final int itemCount = orderData['itemCount'] ?? items.length;

                    return Card(
                      margin: const EdgeInsets.all(8.0),
                      child: ListTile(
                        title: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Order ID: ${order.id.substring(0, 8).toUpperCase()}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                            const SizedBox(height: 4),
                            // Display product names with "Product Name:" prefix
                            Text(
                              'Product Name: $productNames',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.black54,
                                fontWeight: FontWeight.bold
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'User: $userId',
                              style: const TextStyle(fontSize: 12,
                                color: Colors.black54,
                                  fontWeight: FontWeight.bold)
                            ),
                            Text(
                              '$itemCount item${itemCount > 1 ? 's' : ''} | Total: $formattedTotal',
                              style: const TextStyle(fontSize: 12, fontFamily: 'Roboto',
                                  color: Colors.black54,
                                  fontWeight: FontWeight.bold),
                            ),
                            Text(
                              'Date: $formattedDate',
                              style: const TextStyle(fontSize: 12,
                                  color: Colors.black54,
                                  fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        isThreeLine: true,
                        trailing: Chip(
                          label: Text(
                            status,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold
                            ),
                          ),
                          backgroundColor: _statusColors[status.toLowerCase()] ?? Colors.grey,
                        ),
                        onTap: () {
                          _showStatusDialog(order.id, status, userId);
                        },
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