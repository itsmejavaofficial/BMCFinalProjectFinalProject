import 'package:flutter/material.dart';
import 'package:ecommerce_app/providers/cart_provider.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:async';

class ProductDetailScreen extends StatefulWidget {
  final Map<String, dynamic> productData;
  final String productId;

  const ProductDetailScreen({
    super.key,
    required this.productData,
    required this.productId,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> with SingleTickerProviderStateMixin {
  int _quantity = 1;
  String _userRole = 'user';
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isAddingToCart = false;
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  int _selectedImageIndex = 0;
  List<String> _productImages = [];
  String? _selectedVariation;

  // Add stream subscription for real-time updates
  StreamSubscription<DocumentSnapshot>? _productSubscription;
  Map<String, dynamic> _currentProductData = {};

  @override
  void initState() {
    super.initState();
    _currentProductData = Map<String, dynamic>.from(widget.productData);
    _fetchUserRole();
    _initializeImages();
    _startProductListener();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _scaleAnimation = Tween<double>(begin: 0.9, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
  }

  void _initializeImages() {
    final mainImage = _currentProductData['imageUrl'] ?? '';

    final additionalImagesDynamic = _currentProductData['additionalImages'] as List<dynamic>? ?? [];
    final additionalImages = additionalImagesDynamic
        .map((item) => item.toString())
        .where((image) => image.isNotEmpty)
        .toList();

    _productImages = [mainImage, ...additionalImages]
        .where((image) => image.isNotEmpty)
        .map((image) => image.toString())
        .toList();
  }

  // Add real-time listener for product updates
  void _startProductListener() {
    _productSubscription = _firestore
        .collection('products')
        .doc(widget.productId)
        .snapshots()
        .listen((DocumentSnapshot snapshot) {
      if (snapshot.exists && mounted) {
        setState(() {
          _currentProductData = snapshot.data() as Map<String, dynamic>;
        });
      }
    });
  }

  Future<void> _fetchUserRole() async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      final doc = await _firestore.collection('users').doc(user.uid).get();
      if (doc.exists && doc.data() != null) {
        setState(() {
          _userRole = doc.data()!['role'] ?? 'user';
        });
      }
    } catch (e) {
      print("Error fetching user role: $e");
    }
  }

  void _incrementQuantity() {
    final int stock = (_currentProductData['stockQuantity'] as num?)?.toInt() ?? 0;
    if (_quantity < stock) {
      setState(() {
        _quantity++;
      });
    }
  }

  void _decrementQuantity() {
    if (_quantity > 1) {
      setState(() {
        _quantity--;
      });
    }
  }

  Future<void> _restockProduct() async {
    final TextEditingController controller = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restock Product'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Add Stock Quantity',
            hintText: 'Enter number of items to add',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final int newStock = int.tryParse(controller.text) ?? 0;
              if (newStock > 0) {
                try {
                  await _firestore.collection('products').doc(widget.productId).update({
                    'stockQuantity': FieldValue.increment(newStock),
                    'lastRestocked': FieldValue.serverTimestamp(),
                  });
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Added $newStock items to stock!'),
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

  Future<void> _addToCartWithStockUpdate() async {
    if (_isAddingToCart) return;

    // Check if user is authenticated
    final user = _auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please login to add items to cart'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isAddingToCart = true;
    });

    _animationController.forward().then((_) {
      _animationController.reverse();
    });

    try {
      final cart = Provider.of<CartProvider>(context, listen: false);
      final String name = _currentProductData['name'];
      final double price = (_currentProductData['price'] as num? ?? 0.0).toDouble();
      final int stockQuantity = (_currentProductData['stockQuantity'] as num?)?.toInt() ?? 0;
      final String imageUrl = _currentProductData['imageUrl'] as String? ?? '';

      if (stockQuantity < _quantity) {
        throw Exception('Insufficient stock. Only $stockQuantity items available.');
      }

      // Update stock in Firestore
      await _firestore.collection('products').doc(widget.productId).update({
        'stockQuantity': FieldValue.increment(-_quantity),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Add to cart
      cart.addItem(widget.productId, name, price, _quantity, imageUrl);


      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Added $_quantity x $name to cart!'),
            duration: const Duration(seconds: 2),
            backgroundColor: const Color(0xFF2E7D32),
          ),
        );

        setState(() {
          _quantity = 1;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error adding to cart: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isAddingToCart = false;
        });
      }
    }
  }

  void _shareProduct() {
    final String name = _currentProductData['name'];
    final String description = _currentProductData['description'];
    final String price = '₱${(_currentProductData['price'] as num? ?? 0.0).toStringAsFixed(2)}';

    Share.share(
      'Check out "$name" - $description\nPrice: $price\n\nDownload our app to see more great products!',
      subject: 'Amazing Product: $name',
    );
  }

  void _showImageGallery() {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBar(
              title: const Text('Product Images'),
              backgroundColor: const Color(0xFF2E7D32),
              foregroundColor: Colors.white,
              actions: [
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            SizedBox(
              height: 400,
              child: PageView.builder(
                itemCount: _productImages.length,
                onPageChanged: (index) {
                  setState(() {
                    _selectedImageIndex = index;
                  });
                },
                itemBuilder: (context, index) {
                  return Image.network(
                    _productImages[index],
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: Colors.grey[200],
                      child: const Icon(Icons.broken_image, size: 100, color: Colors.grey),
                    ),
                  );
                },
              ),
            ),
            if (_productImages.length > 1)
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(
                  '${_selectedImageIndex + 1} / ${_productImages.length}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildVariationSelector() {
    final variationsDynamic = _currentProductData['variations'] as List<dynamic>?;
    final variations = variationsDynamic?.map((item) => item.toString()).toList() ?? ['One Size'];

    if (variations.isEmpty || (variations.length == 1 && variations.first == 'One Size')) {
      return const SizedBox();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Size',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: variations.map((variation) {
            final isSelected = _selectedVariation == variation;
            return ChoiceChip(
              label: Text(variation),
              selected: isSelected,
              onSelected: (selected) {
                setState(() {
                  _selectedVariation = selected ? variation : null;
                });
              },
              selectedColor: const Color(0xFF2E7D32),
              labelStyle: TextStyle(
                color: isSelected ? Colors.white : Colors.black,
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final String name = _currentProductData['name'];
    final String description = _currentProductData['description'];
    final double price = (_currentProductData['price'] as num? ?? 0.0).toDouble();
    final int stockQuantity = (_currentProductData['stockQuantity'] as num?)?.toInt() ?? 0;
    final bool isOutOfStock = stockQuantity <= 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          name,
          style: const TextStyle(
            color: Colors.white,
            fontFamily: 'Roboto',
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
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: _shareProduct,
            tooltip: 'Share Product',
          ),
          if (_userRole == 'admin')
            IconButton(
              icon: const Icon(Icons.inventory_2),
              onPressed: _restockProduct,
              tooltip: 'Restock Product',
            ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image Gallery Section
            Stack(
              children: [
                GestureDetector(
                  onTap: _productImages.length > 1 ? _showImageGallery : null,
                  child: Image.network(
                    _productImages.isNotEmpty ? _productImages[_selectedImageIndex] : '',
                    width: double.infinity,
                    height: 300,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      width: double.infinity,
                      height: 300,
                      color: const Color(0xFFE8F5E8),
                      child: const Icon(Icons.eco, size: 100, color: Color(0xFF2E7D32)),
                    ),
                  ),
                ),
                if (isOutOfStock)
                  Container(
                    width: double.infinity,
                    height: 300,
                    color: Colors.black54,
                    child: const Center(
                      child: Text(
                        'OUT OF STOCK',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),

                if (_productImages.length > 1)
                  Positioned(
                    bottom: 16,
                    left: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        '${_selectedImageIndex + 1}/${_productImages.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Product Name and Price
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Text(
                        '₱${price.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 24,
                          color: Color(0xFF2E7D32),
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Roboto',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Stock Information
                  Row(
                    children: [
                      const Icon(Icons.inventory_2, size: 16, color: Colors.grey),
                      const SizedBox(width: 4),
                      Text(
                        'Stock: $stockQuantity',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Description
                  Text(
                    description,
                    style: const TextStyle(fontSize: 16, height: 1.5),
                  ),
                  const SizedBox(height: 20),

                  // Variation Selector (only shows if product has variations)
                  _buildVariationSelector(),
                  const SizedBox(height: 20),

                  // Quantity Selection
                  if (!isOutOfStock) ...[
                    const Text(
                      'Quantity',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton.filledTonal(
                          icon: const Icon(Icons.remove),
                          onPressed: _decrementQuantity,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            '$_quantity',
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                          ),
                        ),
                        IconButton.filled(
                          icon: const Icon(Icons.add),
                          onPressed: _incrementQuantity,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],

                  // Add to Cart Button with Animation
                  ScaleTransition(
                    scale: _scaleAnimation,
                    child: ElevatedButton.icon(
                      onPressed: isOutOfStock || _isAddingToCart ? null : _addToCartWithStockUpdate,
                      icon: _isAddingToCart
                          ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                          : Icon(isOutOfStock ? Icons.block : Icons.shopping_cart_outlined),
                      label: Text(
                        _isAddingToCart
                            ? 'Adding...'
                            : (isOutOfStock ? 'Out of Stock' : 'Add to Cart'),
                      ),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        textStyle: const TextStyle(fontSize: 18),
                        backgroundColor: isOutOfStock || _isAddingToCart
                            ? Colors.grey
                            : const Color(0xFF2E7D32),
                      ),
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
  void dispose() {
    _productSubscription?.cancel();
    _animationController.dispose();
    super.dispose();
  }
}