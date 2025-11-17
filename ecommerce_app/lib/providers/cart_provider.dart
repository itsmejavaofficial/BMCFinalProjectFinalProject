import 'package:flutter/foundation.dart';
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class CartItem {
  final String id;
  final String name;
  final double price;
  int quantity;
  bool isSelected;
  final String? imageUrl;
  int stockQuantity;

  CartItem({
    required this.id,
    required this.name,
    required this.price,
    required this.quantity,
    required this.isSelected,
    required this.stockQuantity,
    this.imageUrl,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'price': price,
      'quantity': quantity,
      'isSelected': isSelected,
      'stockQuantity': stockQuantity,
      if (imageUrl != null) 'imageUrl': imageUrl,
    };
  }

  factory CartItem.fromJson(Map<String, dynamic> json) {
    // Safe parsing with comprehensive null checks
    return CartItem(
      id: _parseString(json['id'], ''),
      name: _parseString(json['name'], 'Unknown Product'),
      price: _parseDouble(json['price'], 0.0),
      quantity: _parseInt(json['quantity'], 1),
      isSelected: _parseBool(json['isSelected'], false),
      stockQuantity: _parseInt(json['stockQuantity'], 0), // Critical: ensure non-null
      imageUrl: json['imageUrl']?.toString(),
    );
  }

  static String _parseString(dynamic value, String defaultValue) {
    if (value == null) return defaultValue;
    return value.toString();
  }

  static double _parseDouble(dynamic value, double defaultValue) {
    if (value == null) return defaultValue;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) {
      final parsed = double.tryParse(value);
      return parsed ?? defaultValue;
    }
    return defaultValue;
  }

  static int _parseInt(dynamic value, int defaultValue) {
    if (value == null) return defaultValue;
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) {
      final parsed = int.tryParse(value);
      return parsed ?? defaultValue;
    }
    return defaultValue;
  }

  static bool _parseBool(dynamic value, bool defaultValue) {
    if (value == null) return defaultValue;
    if (value is bool) return value;
    if (value is String) return value.toLowerCase() == 'true';
    if (value is int) return value != 0;
    return defaultValue;
  }
}

class CartProvider extends ChangeNotifier {
  List<CartItem> _items = [];
  String? _userId;
  StreamSubscription? _authSubscription;

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  List<CartItem> get items => _items;

  int get itemCount {
    return _items.fold(0, (total, item) => total + item.quantity);
  }

  bool get isAllSelected => _items.isNotEmpty && _items.every((item) => item.isSelected);

  double get selectedSubtotal {
    double total = 0.0;
    for (var item in _items.where((item) => item.isSelected)) {
      total += (item.price * item.quantity);
    }
    return total;
  }

  double get selectedVat {
    return selectedSubtotal * 0.12;
  }

  double get selectedTotalPriceWithVat {
    return selectedSubtotal + selectedVat;
  }

  double get subtotal {
    double total = 0.0;
    for (var item in _items) {
      total += (item.price * item.quantity);
    }
    return total;
  }

  double get vat {
    return subtotal * 0.12;
  }

  double get totalPriceWithVat {
    return subtotal + vat;
  }

  void toggleItemSelection(String productId) {
    try {
      final item = _items.firstWhere((item) => item.id == productId);
      item.isSelected = !item.isSelected;
      _saveCart();
      notifyListeners();
    } catch (e) {
      if (kDebugMode) {
        print('Error toggling selection: Item ID $productId not found.');
      }
    }
  }

  void toggleAll(bool select) {
    for (var item in _items) {
      item.isSelected = select;
    }
    _saveCart();
    notifyListeners();
  }

  Future<void> increaseQuantity(String productId) async {
    try {
      final itemIndex = _items.indexWhere((item) => item.id == productId);
      if (itemIndex == -1) {
        if (kDebugMode) {
          print('Item not found in cart: $productId');
        }
        return;
      }

      final item = _items[itemIndex];

      // Check current stock from Firestore
      final productDoc = await _firestore.collection('products').doc(productId).get();
      if (productDoc.exists && productDoc.data() != null) {
        final data = productDoc.data()!;
        final int currentStock = CartItem._parseInt(data['stockQuantity'], 0);

        // Update the item's stock quantity
        item.stockQuantity = currentStock;

        // Only increase if we haven't reached the stock limit
        if (item.quantity < currentStock) {
          item.quantity++;
          await _saveCart();
          notifyListeners();
        } else {
          if (kDebugMode) {
            print('Cannot increase quantity: Maximum stock reached ($currentStock)');
          }
        }
      } else {
        if (kDebugMode) {
          print('Product not found in database: $productId');
        }
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error increasing quantity: $e');
      }
    }
  }

  void decreaseQuantity(String productId) {
    final itemIndex = _items.indexWhere((item) => item.id == productId);

    if (itemIndex != -1) {
      if (_items[itemIndex].quantity > 1) {
        _items[itemIndex].quantity--;
        _saveCart();
        notifyListeners();
      } else {
        _items.removeAt(itemIndex);
        _saveCart();
        notifyListeners();
      }
    }
  }

  CartProvider() {
    print('CartProvider initialized');
    initializeAuthListener();
  }

  void initializeAuthListener() {
    print('CartProvider auth listener initialized');
    _authSubscription = _auth.authStateChanges().listen((User? user) {
      if (user == null) {
        print('User logged out, clearing cart.');
        _userId = null;
        _items = [];
        notifyListeners();
      } else {
        print('User logged in: ${user.uid}. Fetching cart...');
        _userId = user.uid;
        _fetchCart();
      }
    });
  }

  Future<void> _fetchCart() async {
    if (_userId == null) return;

    try {
      final doc = await _firestore.collection('userCarts').doc(_userId).get();

      if (doc.exists && doc.data() != null && doc.data()!['cartItems'] != null) {
        final List<dynamic> cartData = doc.data()!['cartItems'];

        // Parse cart items with enhanced safety and migration
        _items = [];
        for (var itemData in cartData) {
          try {
            final itemMap = Map<String, dynamic>.from(itemData);
            final cartItem = CartItem.fromJson(itemMap);

            // Additional safety: ensure stockQuantity is never null
            if (cartItem.stockQuantity == null) {
              cartItem.stockQuantity = 0;
            }

            _items.add(cartItem);
          } catch (e) {
            print('Error parsing cart item: $e, data: $itemData');
            // Skip invalid items
          }
        }

        print('Cart fetched successfully: ${_items.length} items');

        // Update stock quantities for all items from current product data
        await _updateStockQuantities();
      } else {
        _items = [];
      }
      notifyListeners();
    } catch (e) {
      print('Error fetching cart: $e');
      _items = [];
      notifyListeners();
    }
  }

  Future<void> _updateStockQuantities() async {
    bool needsSave = false;

    for (var item in _items) {
      try {
        final productDoc = await _firestore.collection('products').doc(item.id).get();
        if (productDoc.exists && productDoc.data() != null) {
          final data = productDoc.data()!;
          final int currentStock = CartItem._parseInt(data['stockQuantity'], 0);

          // Force update stock quantity
          item.stockQuantity = currentStock;

          // If current quantity exceeds stock, adjust it
          if (item.quantity > currentStock) {
            item.quantity = currentStock;
            needsSave = true;
          }
        } else {
          // If product doesn't exist, set stock to 0 and remove item
          item.stockQuantity = 0;
          if (item.quantity > 0) {
            item.quantity = 0;
            needsSave = true;
          }
        }
      } catch (e) {
        print('Error updating stock for ${item.name}: $e');
        item.stockQuantity = 0;
      }
    }

    // Remove items with zero quantity
    final initialCount = _items.length;
    _items.removeWhere((item) => item.quantity <= 0);
    if (_items.length != initialCount) {
      needsSave = true;
    }

    // Save the cart if any changes were made
    if (needsSave) {
      await _saveCart();
    }
  }

  Future<void> _saveCart() async {
    if (_userId == null) return;

    try {
      final List<Map<String, dynamic>> cartData =
      _items.map((item) => item.toJson()).toList();

      await _firestore.collection('userCarts').doc(_userId).set({
        'cartItems': cartData,
      }, SetOptions(merge: true));
      print('Cart saved to Firestore');
    } catch (e) {
      print('Error saving cart: $e');
    }
  }

  Future<void> addItem(String id, String name, double price, int quantity, [String? imageUrl]) async {
    try {
      var index = _items.indexWhere((item) => item.id == id);

      // Get current stock from Firestore
      final productDoc = await _firestore.collection('products').doc(id).get();
      if (!productDoc.exists || productDoc.data() == null) {
        if (kDebugMode) {
          print('Product not found: $id');
        }
        return;
      }

      final data = productDoc.data()!;
      final int currentStock = CartItem._parseInt(data['stockQuantity'], 0);

      if (currentStock <= 0) {
        if (kDebugMode) {
          print('Product out of stock: $name');
        }
        return;
      }

      if (index != -1) {
        // Item already in cart - update quantity
        final currentQuantity = _items[index].quantity;
        final newQuantity = currentQuantity + quantity;

        if (newQuantity <= currentStock) {
          _items[index].quantity = newQuantity;
        } else {
          // Cap at available stock
          _items[index].quantity = currentStock;
        }
        _items[index].stockQuantity = currentStock;
      } else {
        // New item - add to cart
        final quantityToAdd = quantity <= currentStock ? quantity : currentStock;

        _items.add(CartItem(
          id: id,
          name: name,
          price: price,
          quantity: quantityToAdd,
          isSelected: false,
          stockQuantity: currentStock,
          imageUrl: imageUrl,
        ));
      }

      await _saveCart();
      notifyListeners();
    } catch (e) {
      print('Error adding item to cart: $e');
    }
  }

  void removeItem(String id) {
    _items.removeWhere((item) => item.id == id);
    _saveCart();
    notifyListeners();
  }

  Future<void> placeOrder() async {
    final List<CartItem> selectedItems = _items.where((item) => item.isSelected).toList();

    if (_userId == null || selectedItems.isEmpty) {
      throw Exception('No items selected for checkout.');
    }

    try {
      // First, verify stock availability for all selected items
      for (var item in selectedItems) {
        final productDoc = await _firestore.collection('products').doc(item.id).get();
        if (productDoc.exists && productDoc.data() != null) {
          final data = productDoc.data()!;
          final int currentStock = CartItem._parseInt(data['stockQuantity'], 0);
          if (item.quantity > currentStock) {
            throw Exception('Insufficient stock for ${item.name}. Available: $currentStock, Requested: ${item.quantity}');
          }
        } else {
          throw Exception('Product ${item.name} no longer available');
        }
      }

      double sub = selectedItems.fold(0.0, (total, item) => total + (item.price * item.quantity));
      double v = sub * 0.12;
      double total = sub + v;
      int count = selectedItems.fold(0, (total, item) => total + item.quantity);

      final List<Map<String, dynamic>> orderItemsData =
      selectedItems.map((item) => item.toJson()).toList();

      await _firestore.collection('orders').add({
        'userId': _userId,
        'items': orderItemsData,
        'subtotal': sub,
        'vat': v,
        'totalPriceWithVat': total,
        'itemCount': count,
        'status': 'Pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

    } catch (e) {
      print('Error placing order: $e');
      rethrow;
    }
  }

  Future<void> removeSelectedItems() async {
    if (_userId == null) return;

    _items.removeWhere((item) => item.isSelected);

    try {
      await _saveCart();
      print('Selected items removed, unselected items retained in Firestore.');
    } catch (e) {
      print('Error while removing selected items: $e');
    }

    notifyListeners();
  }

  // Quick fix: Clear the corrupted cart data
  Future<void> clearCorruptedCart() async {
    _items = [];
    if (_userId != null) {
      try {
        await _firestore.collection('userCarts').doc(_userId).delete();
        print('Corrupted cart cleared from Firestore.');
      } catch (e) {
        print('Error clearing corrupted cart: $e');
      }
    }
    notifyListeners();
  }

  Future<void> unsafeClearAllCart() async {
    _items = [];
    if (_userId != null) {
      try {
        await _firestore.collection('userCarts').doc(_userId).set({
          'cartItems': [],
        });
        print('Firestore: UNSAFELY cleared all cart data.');
      } catch (e) {
        print('Error clearing Firestore cart: $e');
      }
    }
    notifyListeners();
  }

  Future<void> clearCart() => unsafeClearAllCart();

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}