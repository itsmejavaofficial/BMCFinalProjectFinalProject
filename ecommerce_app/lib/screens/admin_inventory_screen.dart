import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ecommerce_app/widgets/product_card.dart';

class AdminInventoryScreen extends StatefulWidget {
  const AdminInventoryScreen({super.key});

  @override
  State<AdminInventoryScreen> createState() => _AdminInventoryScreenState();
}

class _AdminInventoryScreenState extends State<AdminInventoryScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> _restockProduct(String productId, String productName) async {
    final TextEditingController controller = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restock Product'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Product: $productName'),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Quantity to Add',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final int quantity = int.tryParse(controller.text) ?? 0;
              if (quantity > 0) {
                try {
                  await _firestore.collection('products').doc(productId).update({
                    'stockQuantity': FieldValue.increment(quantity),
                    'lastRestocked': FieldValue.serverTimestamp(),
                  });
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Added $quantity items to $productName'),
                        backgroundColor: const Color(0xFF2E7D32),
                      ),
                    );
                    Navigator.of(context).pop();
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Error restocking: $e'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2E7D32),
            ),
            child: const Text('Add Stock', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Inventory'),
        backgroundColor: const Color(0xFF2E7D32),
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _firestore
            .collection('products')
            .orderBy('stockQuantity')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No products found.'));
          }

          final products = snapshot.data!.docs;

          return ListView.builder(
            padding: const EdgeInsets.all(16.0),
            itemCount: products.length,
            itemBuilder: (context, index) {
              final productDoc = products[index];
              final productData = productDoc.data() as Map<String, dynamic>;
              final stockQuantity = (productData['stockQuantity'] as num?)?.toInt() ?? 0;
              final isLowStock = stockQuantity <= 10;
              final isOutOfStock = stockQuantity <= 0;

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                color: isOutOfStock ? Colors.red[50] : (isLowStock ? Colors.orange[50] : Colors.white),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFE8F5E8),
                    child: Text(
                      stockQuantity.toString(),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isOutOfStock ? Colors.red : const Color(0xFF2E7D32),
                      ),
                    ),
                  ),
                  title: Text(productData['name'] ?? 'No Name'),
                  subtitle: Text(
                    isOutOfStock
                        ? 'Out of Stock'
                        : isLowStock
                        ? 'Low Stock - $stockQuantity left'
                        : '$stockQuantity in stock',
                    style: TextStyle(
                      color: isOutOfStock ? Colors.red : (isLowStock ? Colors.orange : Colors.green),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.add_circle, color: Color(0xFF2E7D32)),
                    onPressed: () => _restockProduct(productDoc.id, productData['name'] ?? 'Product'),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}