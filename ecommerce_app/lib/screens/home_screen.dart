import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:ecommerce_app/screens/admin_panel_screen.dart';
import 'package:ecommerce_app/screens/product_detail_screen.dart';
import '../widgets/product_card.dart';
import 'package:ecommerce_app/screens/order_history_screen.dart';
import 'package:ecommerce_app/providers/cart_provider.dart';
import 'package:ecommerce_app/screens/cart_screen.dart';
import 'package:provider/provider.dart';
import 'package:ecommerce_app/screens/profile_screen.dart';
import 'package:ecommerce_app/widgets/notification_icon.dart';
import 'package:ecommerce_app/screens/chat_screen.dart';
import 'package:ecommerce_app/screens/notifications_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  String _userRole = 'user';
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isLoadingRole = true;
  String _filterType = 'all';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  int _currentIndex = 0;

  User? _currentUser;

  @override
  void initState() {
    super.initState();
    _currentUser = _auth.currentUser;
    _fetchUserRole();
  }

  Future<void> _fetchUserRole() async {
    final user = _auth.currentUser;
    if (user == null) {
      setState(() => _isLoadingRole = false);
      return;
    }

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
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

  // Function to restock products (Admin only)
  Future<void> _restockProduct(String productId, String productName) async {
    final TextEditingController quantityController = TextEditingController();

    return showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Restock Product'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Restock: $productName'),
              const SizedBox(height: 16),
              TextField(
                controller: quantityController,
                decoration: const InputDecoration(
                  labelText: 'Quantity to Add',
                  border: OutlineInputBorder(),
                  hintText: 'Enter quantity',
                ),
                keyboardType: TextInputType.number,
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
                final quantity = int.tryParse(quantityController.text);
                if (quantity == null || quantity <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Please enter a valid quantity'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }

                try {
                  // Get current stock
                  final productDoc = await _firestore.collection('products').doc(productId).get();
                  final currentStock = (productDoc.data()?['stockQuantity'] as num?)?.toInt() ?? 0;

                  // Update stock
                  await _firestore.collection('products').doc(productId).update({
                    'stockQuantity': currentStock + quantity,
                    'updatedAt': FieldValue.serverTimestamp(),
                  });

                  // Show success message
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Successfully added $quantity items to $productName'),
                      backgroundColor: const Color(0xFF2E7D32),
                    ),
                  );

                  Navigator.of(context).pop();
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error restocking: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2E7D32),
              ),
              child: const Text(
                'Restock',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _decreaseStockQuantity(String productId, int quantity) async {
    try {
      final productDoc = await _firestore.collection('products').doc(productId).get();
      if (!productDoc.exists) {
        throw Exception('Product not found');
      }

      final currentStock = (productDoc.data()?['stockQuantity'] as num?)?.toInt() ?? 0;

      if (currentStock < quantity) {
        throw Exception('Insufficient stock. Only $currentStock items available.');
      }

      // Update stock in Firestore
      await _firestore.collection('products').doc(productId).update({
        'stockQuantity': currentStock - quantity,
        'updatedAt': FieldValue.serverTimestamp(),
      });

    } catch (e) {
      print("Error decreasing stock: $e");
      rethrow; // Re-throw to handle in the calling function
    }
  }

  // Function to quick restock (Add 10 items)
  Future<void> _quickRestock(String productId, String productName) async {
    try {
      // Get current stock
      final productDoc = await _firestore.collection('products').doc(productId).get();
      final currentStock = (productDoc.data()?['stockQuantity'] as num?)?.toInt() ?? 0;

      // Update stock
      await _firestore.collection('products').doc(productId).update({
        'stockQuantity': currentStock + 10,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Quick restock: Added 10 items to $productName'),
          backgroundColor: const Color(0xFF2E7D32),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error restocking: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _buildSearchBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: 'Search products...',
          prefixIcon: const Icon(Icons.search, color: Color(0xFF2E7D32)),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
            icon: const Icon(Icons.clear, color: Color(0xFF2E7D32)),
            onPressed: () {
              _searchController.clear();
              setState(() {
                _searchQuery = '';
              });
            },
          )
              : null,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(25),
            borderSide: const BorderSide(color: Color(0xFF2E7D32)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(25),
            borderSide: const BorderSide(color: Color(0xFF2E7D32), width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          filled: true,
          fillColor: Colors.white,
        ),
        onChanged: (value) {
          setState(() {
            _searchQuery = value.toLowerCase();
          });
        },
      ),
    );
  }

  Widget _buildFilterChips() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Wrap(
        spacing: 8,
        children: [
          FilterChip(
            label: const Text('All Products'),
            selected: _filterType == 'all',
            onSelected: (selected) {
              setState(() {
                _filterType = selected ? 'all' : _filterType;
              });
            },
            backgroundColor: const Color(0xFFE8F5E8),
            selectedColor: const Color(0xFF2E7D32),
            labelStyle: TextStyle(
              color: _filterType == 'all' ? Colors.white : Colors.black,
            ),
            checkmarkColor: Colors.white,
          ),
          FilterChip(
            label: const Text('In Stock'),
            selected: _filterType == 'inStock',
            onSelected: (selected) {
              setState(() {
                _filterType = selected ? 'inStock' : _filterType;
              });
            },
            backgroundColor: const Color(0xFFE8F5E8),
            selectedColor: const Color(0xFF2E7D32),
            labelStyle: TextStyle(
              color: _filterType == 'inStock' ? Colors.white : Colors.black,
            ),
            checkmarkColor: Colors.white,
          ),
          FilterChip(
            label: const Text('Out of Stock'),
            selected: _filterType == 'outOfStock',
            onSelected: (selected) {
              setState(() {
                _filterType = selected ? 'outOfStock' : _filterType;
              });
            },
            backgroundColor: const Color(0xFFE8F5E8),
            selectedColor: Colors.red,
            labelStyle: TextStyle(
              color: _filterType == 'outOfStock' ? Colors.white : Colors.black,
            ),
            checkmarkColor: Colors.white,
          ),
        ],
      ),
    );
  }

  // Bottom Navigation Bar with Notification Badge
  Widget _buildBottomNavBar() {
    // If user is admin, show different bottom nav without chat
    if (_userRole == 'admin') {
      return BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });

          // Handle navigation based on index for admin
          switch (index) {
            case 0: // Home - already there
              break;
            case 1: // Notifications - Navigate to NotificationsScreen
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const NotificationsScreen(),
                ),
              );
              break;
            case 2: // Profile
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const ProfileScreen(),
                ),
              );
              break;
          }
        },
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF2E7D32),
        unselectedItemColor: Colors.grey,
        items: [
          const BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('notifications')
                  .where('userId', isEqualTo: _currentUser?.uid)
                  .where('isRead', isEqualTo: false)
                  .snapshots(),
              builder: (context, snapshot) {
                int unreadCount = 0;
                if (snapshot.hasData) {
                  unreadCount = snapshot.data!.docs.length;
                }
                return Badge(
                  label: Text(unreadCount > 9 ? '9+' : '$unreadCount'),
                  isLabelVisible: unreadCount > 0,
                  backgroundColor: Colors.red,
                  child: const Icon(Icons.notifications),
                );
              },
            ),
            label: 'Notifications',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      );
    }

    // For regular users, show the full bottom nav with chat
    return BottomNavigationBar(
      currentIndex: _currentIndex,
      onTap: (index) {
        setState(() {
          _currentIndex = index;
        });

        // Handle navigation based on index for regular users
        switch (index) {
          case 0: // Home - already there
            break;
          case 1: // Notifications - Navigate to NotificationsScreen
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => const NotificationsScreen(),
              ),
            );
            break;
          case 2: // Chat/Contact Admin
            if (_currentUser != null) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => ChatScreen(
                    chatRoomId: _currentUser!.uid,
                  ),
                ),
              );
            }
            break;
          case 3: // Profile
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => const ProfileScreen(),
              ),
            );
            break;
        }
      },
      type: BottomNavigationBarType.fixed,
      selectedItemColor: const Color(0xFF2E7D32),
      unselectedItemColor: Colors.grey,
      items: [
        const BottomNavigationBarItem(
          icon: Icon(Icons.home),
          label: 'Home',
        ),
        BottomNavigationBarItem(
          icon: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('notifications')
                .where('userId', isEqualTo: _currentUser?.uid)
                .where('isRead', isEqualTo: false)
                .snapshots(),
            builder: (context, snapshot) {
              int unreadCount = 0;
              if (snapshot.hasData) {
                unreadCount = snapshot.data!.docs.length;
              }
              return Badge(
                label: Text(unreadCount > 9 ? '9+' : '$unreadCount'),
                isLabelVisible: unreadCount > 0,
                backgroundColor: Colors.red,
                child: const Icon(Icons.notifications),
              );
            },
          ),
          label: 'Notifications',
        ),
        BottomNavigationBarItem(
          icon: StreamBuilder<DocumentSnapshot>(
            stream: _firestore.collection('chats').doc(_currentUser?.uid).snapshots(),
            builder: (context, snapshot) {
              int unreadCount = 0;
              if (snapshot.hasData && snapshot.data!.exists) {
                final data = snapshot.data!.data();
                if (data != null) {
                  unreadCount = (data as Map<String, dynamic>)['unreadByUserCount'] ?? 0;
                }
              }
              return Badge(
                label: Text('$unreadCount'),
                isLabelVisible: unreadCount > 0,
                backgroundColor: Colors.red,
                child: const Icon(Icons.chat),
              );
            },
          ),
          label: 'Chat',
        ),
        const BottomNavigationBarItem(
          icon: Icon(Icons.person),
          label: 'Profile',
        ),
      ],
    );
  }

  // Simple product card widget without stock quantity
  Widget _buildProductCard(Map<String, dynamic> productData, String productId) {
    final stockQuantity = (productData['stockQuantity'] as num?)?.toInt() ?? 0;
    final isOutOfStock = stockQuantity <= 0;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: isOutOfStock ? Colors.grey[300] : Colors.white, // Grayish for out of stock
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => ProductDetailScreen(
                productData: productData,
                productId: productId,
              ),
            ),
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Product Image with gray overlay for out of stock
            Expanded(
              flex: 3,
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(12),
                    topRight: Radius.circular(12),
                  ),
                  image: (productData['imageUrl'] ?? '').isNotEmpty
                      ? DecorationImage(
                    image: NetworkImage(productData['imageUrl'] ?? ''),
                    fit: BoxFit.cover,
                    colorFilter: isOutOfStock
                        ? ColorFilter.mode(
                      Colors.grey.withOpacity(0.6),
                      BlendMode.saturation,
                    )
                        : null,
                  )
                      : null,
                  color: Colors.grey[200],
                ),
                child: (productData['imageUrl'] ?? '').isEmpty
                    ? Center(
                  child: Icon(
                    Icons.photo,
                    size: 50,
                    color: isOutOfStock ? Colors.grey[400] : Colors.grey,
                  ),
                )
                    : isOutOfStock
                    ? const Center(
                  child: Text(
                    'OUT OF STOCK',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      backgroundColor: Colors.black54,
                    ),
                  ),
                )
                    : null,
              ),
            ),

            // Product Info - Fixed layout
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Product Name
                  Text(
                    productData['name'] ?? 'No Name',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      height: 1.2,
                      color: isOutOfStock ? Colors.grey[600] : Colors.black,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),

                  const SizedBox(height: 8),

                  // Price
                  Text(
                    'P${((productData['price'] ?? 0).toDouble()).toStringAsFixed(2)}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: isOutOfStock ? Colors.grey[600] : const Color(0xFF2E7D32),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        centerTitle: false,
        title: Row(
          children: [
            Image.asset(
              'assets/images/app_logo.png',
              height: 40,
            ),
            const SizedBox(width: 8),
          ],
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          // Cart icon
          Consumer<CartProvider>(
            builder: (context, cart, child) {
              return Badge(
                label: Text(cart.items.length.toString()),
                isLabelVisible: cart.items.isNotEmpty,
                backgroundColor: Colors.red,
                child: IconButton(
                  icon: const Icon(Icons.shopping_cart, color: Color(0xFF2E7D32)),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (context) => const CartScreen()),
                    );
                  },
                ),
              );
            },
          ),

          // My Orders icon
          IconButton(
            icon: const Icon(Icons.receipt_long, color: Color(0xFF2E7D32)),
            tooltip: 'My Orders',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const OrderHistoryScreen(),
                ),
              );
            },
          ),

          // Admin button (only visible for admins)
          if (_userRole == 'admin')
            IconButton(
              icon: const Icon(Icons.admin_panel_settings, color: Color(0xFF2E7D32)),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const AdminPanelScreen()),
                );
              },
            ),
        ],
      ),

      body: CustomScrollView(
        slivers: [
          // Search Bar
          SliverToBoxAdapter(
            child: _buildSearchBar(),
          ),

          // Filter Chips
          SliverToBoxAdapter(
            child: _buildFilterChips(),
          ),

          // Products Grid Header
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              child: Text(
                'All Products',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[800],
                ),
              ),
            ),
          ),

          // Products Grid
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('products')
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SliverToBoxAdapter(
                  child: Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF2E7D32)),
                    ),
                  ),
                );
              }

              if (snapshot.hasError) {
                return SliverToBoxAdapter(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error_outline, size: 64, color: Colors.red),
                        const SizedBox(height: 16),
                        Text(
                          'Error loading products\n${snapshot.error}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ],
                    ),
                  ),
                );
              }

              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return const SliverToBoxAdapter(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.eco, size: 64, color: Color(0xFF2E7D32)),
                        SizedBox(height: 16),
                        Text(
                          'No products found.\nAdd some in the Admin Panel!',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 16),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final products = snapshot.data!.docs;

              // Apply all filters on client side
              final filteredProducts = products.where((doc) {
                final productData = doc.data() as Map<String, dynamic>;

                // Check if product is active (default to true if field doesn't exist)
                final isActive = productData['isActive'] ?? true;
                if (!isActive) return false;

                final stockQuantity = (productData['stockQuantity'] as num?)?.toInt() ?? 0;
                final isOutOfStock = stockQuantity <= 0;
                final productName = (productData['name'] ?? '').toLowerCase();

                // Apply stock filter
                bool stockFilterPass = true;
                switch (_filterType) {
                  case 'inStock':
                    stockFilterPass = !isOutOfStock;
                    break;
                  case 'outOfStock':
                    stockFilterPass = isOutOfStock;
                    break;
                  default:
                    stockFilterPass = true;
                }

                // Apply search filter
                bool searchFilterPass = _searchQuery.isEmpty ||
                    productName.contains(_searchQuery);

                return stockFilterPass && searchFilterPass;
              }).toList();

              // Sort products: in-stock first (by date newest first), then out-of-stock (by date newest first)
              filteredProducts.sort((a, b) {
                final aData = a.data() as Map<String, dynamic>;
                final bData = b.data() as Map<String, dynamic>;

                final aStockQuantity = (aData['stockQuantity'] as num?)?.toInt() ?? 0;
                final bStockQuantity = (bData['stockQuantity'] as num?)?.toInt() ?? 0;

                final aIsOutOfStock = aStockQuantity <= 0;
                final bIsOutOfStock = bStockQuantity <= 0;

                // If both are in stock or both are out of stock, sort by date (newest first)
                if (aIsOutOfStock == bIsOutOfStock) {
                  final aTimestamp = aData['createdAt'];
                  final bTimestamp = bData['createdAt'];

                  // Handle null timestamps by putting them at the end
                  if (aTimestamp == null && bTimestamp == null) return 0;
                  if (aTimestamp == null) return 1;
                  if (bTimestamp == null) return -1;

                  // Convert to DateTime and compare (newest first)
                  final aDate = (aTimestamp as Timestamp).toDate();
                  final bDate = (bTimestamp as Timestamp).toDate();

                  return bDate.compareTo(aDate);
                }
                // If one is in stock and the other is out of stock, put in-stock first
                else {
                  return aIsOutOfStock ? 1 : -1;
                }
              });

              if (filteredProducts.isEmpty) {
                return SliverToBoxAdapter(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _filterType == 'outOfStock' ? Icons.inventory_2 : Icons.search_off,
                          size: 64,
                          color: const Color(0xFF2E7D32),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _filterType == 'outOfStock'
                              ? 'No out-of-stock products'
                              : _searchQuery.isNotEmpty
                              ? 'No products found for "$_searchQuery"'
                              : 'No active products found',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 16),
                        ),
                        if (_searchQuery.isNotEmpty || _filterType != 'all')
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _searchQuery = '';
                                _filterType = 'all';
                                _searchController.clear();
                              });
                            },
                            child: const Text(
                              'Clear filters',
                              style: TextStyle(color: Color(0xFF2E7D32)),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              }

              return SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 3 / 4,
                ),
                delegate: SliverChildBuilderDelegate(
                      (context, index) {
                    final productDoc = filteredProducts[index];
                    final productData = productDoc.data() as Map<String, dynamic>;
                    final stockQuantity = (productData['stockQuantity'] as num?)?.toInt() ?? 0;
                    final isOutOfStock = stockQuantity <= 0;

                    return Stack(
                      children: [
                        _buildProductCard(productData, productDoc.id),
                        // Admin restock buttons (only show for out of stock products and admin users)
                        if (_userRole == 'admin' && isOutOfStock)
                          Positioned(
                            top: 8,
                            right: 8,
                            child: Row(
                              children: [
                                // Quick Restock Button
                                CircleAvatar(
                                  radius: 16,
                                  backgroundColor: const Color(0xFF2E7D32),
                                  child: IconButton(
                                    padding: EdgeInsets.zero,
                                    icon: const Icon(Icons.add, size: 16, color: Colors.white),
                                    onPressed: () => _quickRestock(
                                      productDoc.id,
                                      productData['name'] ?? 'Product',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                // Manual Restock Button
                                CircleAvatar(
                                  radius: 16,
                                  backgroundColor: Colors.blue,
                                  child: IconButton(
                                    padding: EdgeInsets.zero,
                                    icon: const Icon(Icons.inventory_2, size: 16, color: Colors.white),
                                    onPressed: () => _restockProduct(
                                      productDoc.id,
                                      productData['name'] ?? 'Product',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                  childCount: filteredProducts.length,
                ),
              );
            },
          ),
        ],
      ),

      // Bottom Navigation Bar
      bottomNavigationBar: _buildBottomNavBar(),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}