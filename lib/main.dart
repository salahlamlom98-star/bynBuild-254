import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BeytakAshalApp());
}

enum PaymentMethod { cod, visa }

extension PaymentMethodX on PaymentMethod {
  String get label => this == PaymentMethod.cod ? 'الدفع عند الاستلام' : 'بطاقة Visa';
  String get code => this == PaymentMethod.cod ? 'cod' : 'visa';

  static PaymentMethod fromCode(String? code) {
    return code == 'visa' ? PaymentMethod.visa : PaymentMethod.cod;
  }
}

class Product {
  final String id;
  final String name;
  final String category;
  final double priceEgp;
  final int stock;
  final IconData icon;

  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.priceEgp,
    required this.stock,
    required this.icon,
  });

  Product copyWith({
    String? id,
    String? name,
    String? category,
    double? priceEgp,
    int? stock,
    IconData? icon,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      priceEgp: priceEgp ?? this.priceEgp,
      stock: stock ?? this.stock,
      icon: icon ?? this.icon,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'priceEgp': priceEgp,
        'stock': stock,
        'iconCode': icon.codePoint,
      };

  factory Product.fromJson(Map<String, dynamic> json) {
    final code = json['iconCode'] as int? ?? Icons.home_repair_service.codePoint;
    return Product(
      id: json['id'] as String,
      name: json['name'] as String,
      category: json['category'] as String,
      priceEgp: (json['priceEgp'] as num).toDouble(),
      stock: (json['stock'] as num).toInt(),
      icon: _iconFromCode(code),
    );
  }

  static IconData _iconFromCode(int code) {
    if (code == Icons.cleaning_services.codePoint) return Icons.cleaning_services;
    if (code == Icons.kitchen.codePoint) return Icons.kitchen;
    if (code == Icons.build.codePoint) return Icons.build;
    if (code == Icons.inventory_2.codePoint) return Icons.inventory_2;
    return Icons.home_repair_service;
  }
}

class CartItem {
  final String productId;
  final int quantity;

  const CartItem({required this.productId, required this.quantity});

  CartItem copyWith({String? productId, int? quantity}) {
    return CartItem(
      productId: productId ?? this.productId,
      quantity: quantity ?? this.quantity,
    );
  }

  Map<String, dynamic> toJson() => {
        'productId': productId,
        'quantity': quantity,
      };

  factory CartItem.fromJson(Map<String, dynamic> json) {
    return CartItem(
      productId: json['productId'] as String,
      quantity: (json['quantity'] as num).toInt(),
    );
  }
}

class OrderRecord {
  final String id;
  final String customerName;
  final String phone;
  final String addressText;
  final double? lat;
  final double? lng;
  final PaymentMethod paymentMethod;
  final double totalEgp;
  final String status;
  final DateTime createdAt;
  final List<String> summaryLines;

  const OrderRecord({
    required this.id,
    required this.customerName,
    required this.phone,
    required this.addressText,
    required this.lat,
    required this.lng,
    required this.paymentMethod,
    required this.totalEgp,
    required this.status,
    required this.createdAt,
    required this.summaryLines,
  });

  OrderRecord copyWith({String? status}) {
    return OrderRecord(
      id: id,
      customerName: customerName,
      phone: phone,
      addressText: addressText,
      lat: lat,
      lng: lng,
      paymentMethod: paymentMethod,
      totalEgp: totalEgp,
      status: status ?? this.status,
      createdAt: createdAt,
      summaryLines: summaryLines,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'customerName': customerName,
        'phone': phone,
        'addressText': addressText,
        'lat': lat,
        'lng': lng,
        'paymentMethod': paymentMethod.code,
        'totalEgp': totalEgp,
        'status': status,
        'createdAt': createdAt.toIso8601String(),
        'summaryLines': summaryLines,
      };

  factory OrderRecord.fromJson(Map<String, dynamic> json) {
    return OrderRecord(
      id: json['id'] as String,
      customerName: json['customerName'] as String,
      phone: json['phone'] as String,
      addressText: json['addressText'] as String,
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      paymentMethod: PaymentMethodX.fromCode(json['paymentMethod'] as String?),
      totalEgp: (json['totalEgp'] as num).toDouble(),
      status: json['status'] as String? ?? 'قيد المراجعة',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      summaryLines: List<String>.from(json['summaryLines'] as List? ?? const []),
    );
  }
}

class StoreController extends ChangeNotifier {
  static const _kProducts = 'ba_products_v1';
  static const _kCart = 'ba_cart_v1';
  static const _kOrders = 'ba_orders_v1';
  static const _kOwnerPin = 'ba_owner_pin_v1';
  static const _kOwnerUnlocked = 'ba_owner_unlocked_v1';

  bool isLoading = true;
  String? errorMessage;

  List<Product> products = [];
  List<CartItem> cart = [];
  List<OrderRecord> orders = [];
  String ownerPin = '2026';
  bool isOwnerUnlocked = false;

  static const List<Product> _initialProducts = [
    Product(
      id: 'p1',
      name: 'طقم مفكات معزولة 12 قطعة',
      category: 'صيانة وأدوات',
      priceEgp: 480,
      stock: 18,
      icon: Icons.build,
    ),
    Product(
      id: 'p2',
      name: 'ممسحة أرضيات دوارة مع دلو',
      category: 'تنظيف المنزل',
      priceEgp: 650,
      stock: 14,
      icon: Icons.cleaning_services,
    ),
    Product(
      id: 'p3',
      name: 'طقم حافظات طعام محكمة 10 قطع',
      category: 'المطبخ',
      priceEgp: 390,
      stock: 25,
      icon: Icons.kitchen,
    ),
    Product(
      id: 'p4',
      name: 'ميزان رقمي للأمتعة والمستلزمات',
      category: 'تنظيم وتخزين',
      priceEgp: 260,
      stock: 12,
      icon: Icons.inventory_2,
    ),
    Product(
      id: 'p5',
      name: 'شريط عزل ومقاومة تسرب المياه',
      category: 'صيانة وأدوات',
      priceEgp: 145,
      stock: 30,
      icon: Icons.home_repair_service,
    ),
  ];

  Future<void> init() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();

      final rawProducts = prefs.getString(_kProducts);
      if (rawProducts != null && rawProducts.isNotEmpty) {
        final list = jsonDecode(rawProducts) as List;
        products = list.map((e) => Product.fromJson(e as Map<String, dynamic>)).toList();
      } else {
        products = List<Product>.from(_initialProducts);
        await _saveProducts(prefs);
      }

      final rawCart = prefs.getString(_kCart);
      if (rawCart != null && rawCart.isNotEmpty) {
        final list = jsonDecode(rawCart) as List;
        cart = list.map((e) => CartItem.fromJson(e as Map<String, dynamic>)).toList();
      }

      final rawOrders = prefs.getString(_kOrders);
      if (rawOrders != null && rawOrders.isNotEmpty) {
        final list = jsonDecode(rawOrders) as List;
        orders = list.map((e) => OrderRecord.fromJson(e as Map<String, dynamic>)).toList();
      }

      ownerPin = prefs.getString(_kOwnerPin) ?? '2026';
      isOwnerUnlocked = prefs.getBool(_kOwnerUnlocked) ?? false;
    } catch (_) {
      errorMessage = 'تعذر تحميل بيانات المتجر المحفوظة على الجهاز.';
      products = List<Product>.from(_initialProducts);
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _saveProducts(SharedPreferences prefs) async {
    await prefs.setString(_kProducts, jsonEncode(products.map((e) => e.toJson()).toList()));
  }

  Future<void> _saveCart(SharedPreferences prefs) async {
    await prefs.setString(_kCart, jsonEncode(cart.map((e) => e.toJson()).toList()));
  }

  Future<void> _saveOrders(SharedPreferences prefs) async {
    await prefs.setString(_kOrders, jsonEncode(orders.map((e) => e.toJson()).toList()));
  }

  Product? productById(String id) {
    for (final p in products) {
      if (p.id == id) return p;
    }
    return null;
  }

  int quantityInCart(String productId) {
    for (final item in cart) {
      if (item.productId == productId) return item.quantity;
    }
    return 0;
  }

  int get totalCartItems => cart.fold(0, (sum, item) => sum + item.quantity);

  double get subtotalEgp {
    double sum = 0;
    for (final item in cart) {
      final p = productById(item.productId);
      if (p != null) {
        sum += p.priceEgp * item.quantity;
      }
    }
    return sum;
  }

  Future<String?> addToCart(String productId) async {
    final product = productById(productId);
    if (product == null) return 'المنتج غير متاح.';
    final currentQty = quantityInCart(productId);
    if (product.stock <= 0 || currentQty + 1 > product.stock) {
      return 'الكمية المطلوبة تتجاوز المخزون المتاح (${product.stock}).';
    }
    final idx = cart.indexWhere((e) => e.productId == productId);
    if (idx >= 0) {
      cart[idx] = cart[idx].copyWith(quantity: cart[idx].quantity + 1);
    } else {
      cart.add(CartItem(productId: productId, quantity: 1));
    }
    final prefs = await SharedPreferences.getInstance();
    await _saveCart(prefs);
    notifyListeners();
    return null;
  }

  Future<String?> setCartQuantity(String productId, int newQty) async {
    if (newQty <= 0) {
      cart.removeWhere((e) => e.productId == productId);
    } else {
      final product = productById(productId);
      if (product == null) return 'المنتج غير متاح.';
      if (newQty > product.stock) {
        return 'الحد الأقصى المتاح هو ${product.stock}.';
      }
      final idx = cart.indexWhere((e) => e.productId == productId);
      if (idx >= 0) {
        cart[idx] = cart[idx].copyWith(quantity: newQty);
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await _saveCart(prefs);
    notifyListeners();
    return null;
  }

  Future<String?> placeOrder({
    required String customerName,
    required String phone,
    required String addressText,
    required double? lat,
    required double? lng,
    required PaymentMethod paymentMethod,
  }) async {
    if (cart.isEmpty) return 'السلة فارغة.';
    if (customerName.trim().isEmpty) return 'يرجى إدخال الاسم.';
    if (phone.trim().length < 8) return 'يرجى إدخال رقم هاتف صحيح.';
    if (addressText.trim().isEmpty && (lat == null || lng == null)) {
      return 'يرجى إدخال العنوان أو تثبيت موقع التوصيل على الخريطة.';
    }

    final lines = <String>[];
    for (final item in cart) {
      final p = productById(item.productId);
      if (p == null || p.stock < item.quantity) {
        return 'نفد مخزون أحد المنتجات في السلة.';
      }
      lines.add('${p.name} × ${item.quantity} (${(p.priceEgp * item.quantity).toStringAsFixed(0)} ج.م)');
    }

    products = products.map((p) {
      final inCart = quantityInCart(p.id);
      return inCart > 0 ? p.copyWith(stock: p.stock - inCart) : p;
    }).toList();

    final order = OrderRecord(
      id: 'ORD-${DateTime.now().millisecondsSinceEpoch.toString().substring(6)}',
      customerName: customerName.trim(),
      phone: phone.trim(),
      addressText: addressText.trim().isEmpty
          ? 'إحداثيات مثبتة: ${lat!.toStringAsFixed(5)}, ${lng!.toStringAsFixed(5)}'
          : addressText.trim(),
      lat: lat,
      lng: lng,
      paymentMethod: paymentMethod,
      totalEgp: subtotalEgp,
      status: 'جديد',
      createdAt: DateTime.now(),
      summaryLines: lines,
    );

    orders = [order, ...orders];
    cart = [];

    final prefs = await SharedPreferences.getInstance();
    await _saveProducts(prefs);
    await _saveCart(prefs);
    await _saveOrders(prefs);
    notifyListeners();
    return null;
  }

  Future<void> unlockOwner(String pin) async {
    if (pin.trim() == ownerPin) {
      isOwnerUnlocked = true;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kOwnerUnlocked, true);
      notifyListeners();
    } else {
      throw Exception('رمز المالك غير صحيح.');
    }
  }

  Future<void> lockOwner() async {
    isOwnerUnlocked = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kOwnerUnlocked, false);
    notifyListeners();
  }

  Future<void> updateOwnerPin(String newPin) async {
    final trimmed = newPin.trim();
    if (trimmed.length < 4) {
      throw Exception('يجب أن يتكون رمز المالك من 4 أرقام على الأقل.');
    }
    ownerPin = trimmed;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kOwnerPin, ownerPin);
    notifyListeners();
  }

  Future<void> addProduct({
    required String name,
    required String category,
    required double priceEgp,
    required int stock,
  }) async {
    if (name.trim().isEmpty || priceEgp <= 0 || stock < 0) {
      throw Exception('أدخل اسمًا صالحًا وسعرًا أكبر من صفر ومخزونًا صحيحًا.');
    }
    final newItem = Product(
      id: 'p_${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      category: category.trim().isEmpty ? 'عام' : category.trim(),
      priceEgp: priceEgp,
      stock: stock,
      icon: Icons.home_repair_service,
    );
    products = [newItem, ...products];
    final prefs = await SharedPreferences.getInstance();
    await _saveProducts(prefs);
    notifyListeners();
  }

  Future<void> updateProduct({
    required String productId,
    required String name,
    required String category,
    required double priceEgp,
    required int stock,
  }) async {
    if (name.trim().isEmpty || priceEgp <= 0 || stock < 0) {
      throw Exception('تحقق من صحة الاسم والسعر والمخزون.');
    }
    products = products.map((p) {
      if (p.id != productId) return p;
      return p.copyWith(
        name: name.trim(),
        category: category.trim().isEmpty ? p.category : category.trim(),
        priceEgp: priceEgp,
        stock: stock,
      );
    }).toList();
    final prefs = await SharedPreferences.getInstance();
    await _saveProducts(prefs);
    notifyListeners();
  }

  Future<void> deleteProduct(String productId) async {
    products = products.where((p) => p.id != productId).toList();
    cart.removeWhere((c) => c.productId == productId);
    final prefs = await SharedPreferences.getInstance();
    await _saveProducts(prefs);
    await _saveCart(prefs);
    notifyListeners();
  }

  Future<void> updateOrderStatus(String orderId, String status) async {
    orders = orders.map((o) => o.id == orderId ? o.copyWith(status: status) : o).toList();
    final prefs = await SharedPreferences.getInstance();
    await _saveOrders(prefs);
    notifyListeners();
  }
}

class BeytakAshalApp extends StatefulWidget {
  const BeytakAshalApp({super.key});

  @override
  State<BeytakAshalApp> createState() => _BeytakAshalAppState();
}

class _BeytakAshalAppState extends State<BeytakAshalApp> {
  final StoreController _controller = StoreController();

  @override
  void initState() {
    super.initState();
    _controller.init();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'بيتك أسهل',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F766E),
          brightness: Brightness.light,
        ),
        fontFamily: 'Roboto',
      ),
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: HomeShell(controller: _controller),
    );
  }
}

class HomeShell extends StatefulWidget {
  final StoreController controller;
  const HomeShell({super.key, required this.controller});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        if (c.isLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final pages = [
          StoreTab(controller: c, onGoCart: () => setState(() => _index = 1)),
          CartCheckoutTab(controller: c, onOrderDone: () => setState(() => _index = 2)),
          OrdersTab(controller: c),
          OwnerDashboardTab(controller: c),
        ];

        return Scaffold(
          appBar: AppBar(
            title: const Text('بيتك أسهل'),
            centerTitle: false,
          ),
          body: Column(
            children: [
              if (c.errorMessage != null)
                MaterialBanner(
                  content: Text(c.errorMessage!),
                  actions: [
                    TextButton(
                      onPressed: c.init,
                      child: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              Expanded(child: pages[_index]),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.storefront_outlined),
                selectedIcon: Icon(Icons.storefront),
                label: 'المتجر',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: c.totalCartItems > 0,
                  label: Text('${c.totalCartItems}'),
                  child: const Icon(Icons.shopping_cart_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: c.totalCartItems > 0,
                  label: Text('${c.totalCartItems}'),
                  child: const Icon(Icons.shopping_cart),
                ),
                label: 'السلة',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: c.orders.isNotEmpty,
                  label: Text('${c.orders.length}'),
                  child: const Icon(Icons.receipt_long_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: c.orders.isNotEmpty,
                  label: Text('${c.orders.length}'),
                  child: const Icon(Icons.receipt_long),
                ),
                label: 'طلباتي',
              ),
              const NavigationDestination(
                icon: Icon(Icons.admin_panel_settings_outlined),
                selectedIcon: Icon(Icons.admin_panel_settings),
                label: 'الإدارة',
              ),
            ],
          ),
        );
      },
    );
  }
}

class StoreTab extends StatefulWidget {
  final StoreController controller;
  final VoidCallback onGoCart;
  const StoreTab({super.key, required this.controller, required this.onGoCart});

  @override
  State<StoreTab> createState() => _StoreTabState();
}

class _StoreTabState extends State<StoreTab> {
  String _selectedCategory = 'الكل';
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final categories = <String>{
      'الكل',
      for (final p in c.products) p.category,
    }.toList();

    final filtered = c.products.where((p) {
      final matchCat = _selectedCategory == 'الكل' || p.category == _selectedCategory;
      final matchQuery = _query.trim().isEmpty ||
          p.name.toLowerCase().contains(_query.trim().toLowerCase()) ||
          p.category.toLowerCase().contains(_query.trim().toLowerCase());
      return matchCat && matchQuery;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'ابحث عن أداة أو مستلزم منزلي...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final cat = categories[i];
              return ChoiceChip(
                label: Text(cat),
                selected: _selectedCategory == cat,
                onSelected: (_) => setState(() => _selectedCategory = cat),
              );
            },
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('لا توجد منتجات مطابقة حاليًا.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: filtered.length,
                  itemBuilder: (context, i) {
                    final p = filtered[i];
                    final qtyInCart = c.quantityInCart(p.id);
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 24,
                              child: Icon(p.icon),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.name,
                                    style: Theme.of(context).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${p.category} • متاح: ${p.stock}',
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${p.priceEgp.toStringAsFixed(0)} ج.م',
                                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                          color: Theme.of(context).colorScheme.primary,
                                          fontWeight: FontWeight.bold,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              children: [
                                FilledButton.tonal(
                                  onPressed: p.stock <= 0
                                      ? null
                                      : () async {
                                          final err = await c.addToCart(p.id);
                                          if (!context.mounted) return;
                                          if (err != null) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text(err)),
                                            );
                                          } else {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text('أُضيف "${p.name}" إلى السلة'),
                                                action: SnackBarAction(
                                                  label: 'السلة',
                                                  onPressed: widget.onGoCart,
                                                ),
                                              ),
                                            );
                                          }
                                        },
                                  child: Text(p.stock <= 0 ? 'نفد' : 'إضافة'),
                                ),
                                if (qtyInCart > 0)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text('في السلة: $qtyInCart'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class CartCheckoutTab extends StatefulWidget {
  final StoreController controller;
  final VoidCallback onOrderDone;
  const CartCheckoutTab({super.key, required this.controller, required this.onOrderDone});

  @override
  State<CartCheckoutTab> createState() => _CartCheckoutTabState();
}

class _CartCheckoutTabState extends State<CartCheckoutTab> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();

  double _pinLat = 30.0444;
  double _pinLng = 31.2357;
  bool _locationPinned = false;
  PaymentMethod _paymentMethod = PaymentMethod.cod;
  bool _submitting = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _openPinPicker() async {
    double tempLat = _pinLat;
    double tempLng = _pinLng;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('تثبيت موقع العنوان على الخريطة', style: Theme.of(ctx).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Container(
                    height: 170,
                    decoration: BoxDecoration(
                      color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Theme.of(ctx).colorScheme.outlineVariant),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.location_pin, size: 42, color: Theme.of(ctx).colorScheme.primary),
                          const SizedBox(height: 4),
                          Text('خط العرض: ${tempLat.toStringAsFixed(4)} | خط الطول: ${tempLng.toStringAsFixed(4)}'),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text('تحريك خط العرض (شمال / جنوب)'),
                  Slider(
                    min: 29.85,
                    max: 30.25,
                    value: tempLat.clamp(29.85, 30.25),
                    onChanged: (v) => setModalState(() => tempLat = v),
                  ),
                  Text('تحريك خط الطول (شرق / غرب)'),
                  Slider(
                    min: 31.05,
                    max: 31.50,
                    value: tempLng.clamp(31.05, 31.50),
                    onChanged: (v) => setModalState(() => tempLng = v),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: () {
                      setState(() {
                        _pinLat = tempLat;
                        _pinLng = tempLng;
                        _locationPinned = true;
                        if (_addressCtrl.text.trim().isEmpty) {
                          _addressCtrl.text =
                              'موقع مثبت (${_pinLat.toStringAsFixed(4)}, ${_pinLng.toStringAsFixed(4)})';
                        }
                      });
                      Navigator.pop(ctx);
                    },
                    icon: const Icon(Icons.push_pin),
                    label: const Text('تثبيت هذا الموقع'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openExternalMap() async {
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$_pinLat,$_pinLng');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر فتح تطبيق الخرائط (تحقق من الاتصال بالإنترنت).')),
      );
    }
  }

  Future<void> _submitOrder() async {
    setState(() => _submitting = true);
    final err = await widget.controller.placeOrder(
      customerName: _nameCtrl.text,
      phone: _phoneCtrl.text,
      addressText: _addressCtrl.text,
      lat: _locationPinned ? _pinLat : null,
      lng: _locationPinned ? _pinLng : null,
      paymentMethod: _paymentMethod,
    );
    if (!mounted) return;
    setState(() => _submitting = false);

    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }

    _nameCtrl.clear();
    _phoneCtrl.clear();
    _addressCtrl.clear();
    setState(() {
      _locationPinned = false;
      _paymentMethod = PaymentMethod.cod;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم تسجيل طلبك بنجاح.')),
    );
    widget.onOrderDone();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;

    if (c.cart.isEmpty) {
      return const Center(child: Text('السلة فارغة حاليًا. أضف منتجات من تبويب المتجر.'));
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        ...c.cart.map((item) {
          final p = c.productById(item.productId);
          if (p == null) return const SizedBox.shrink();
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: Icon(p.icon),
              title: Text(p.name),
              subtitle: Text('${p.priceEgp.toStringAsFixed(0)} ج.م للقطعة'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () async {
                      final err = await c.setCartQuantity(p.id, item.quantity - 1);
                      if (err != null && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                      }
                    },
                  ),
                  Text('${item.quantity}'),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: () async {
                      final err = await c.setCartQuantity(p.id, item.quantity + 1);
                      if (err != null && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                      }
                    },
                  ),
                ],
              ),
            ),
          );
        }),
        const Divider(height: 24),
        Text('بيانات التوصيل', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        TextField(
          controller: _nameCtrl,
          decoration: const InputDecoration(
            labelText: 'الاسم الكامل',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _phoneCtrl,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'رقم الهاتف (مثال: 010xxxxxxxx)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _addressCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'العنوان التفصيلي',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _openPinPicker,
                icon: const Icon(Icons.add_location_alt),
                label: Text(_locationPinned ? 'تعديل الدبوس المثبت' : 'تثبيت موقع على الخريطة'),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              onPressed: _openExternalMap,
              tooltip: 'فتح في خرائط جوجل',
              icon: const Icon(Icons.map),
            ),
          ],
        ),
        if (_locationPinned)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'الموقع المثبت: ${_pinLat.toStringAsFixed(4)}، ${_pinLng.toStringAsFixed(4)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        const SizedBox(height: 16),
        Text('طريقة الدفع', style: Theme.of(context).textTheme.titleMedium),
        RadioListTile<PaymentMethod>(
          value: PaymentMethod.cod,
          groupValue: _paymentMethod,
          title: const Text('الدفع عند الاستلام'),
          onChanged: (v) => setState(() => _paymentMethod = v ?? PaymentMethod.cod),
        ),
        RadioListTile<PaymentMethod>(
          value: PaymentMethod.visa,
          groupValue: _paymentMethod,
          title: const Text('بطاقة Visa'),
          onChanged: (v) => setState(() => _paymentMethod = v ?? PaymentMethod.visa),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('الإجمالي النهائي'),
                Text(
                  '${c.subtotalEgp.toStringAsFixed(0)} ج.م',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _submitting ? null : _submitOrder,
          child: _submitting
              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('تأكيد الطلب'),
        ),
      ],
    );
  }
}

class OrdersTab extends StatelessWidget {
  final StoreController controller;
  const OrdersTab({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final orders = controller.orders;
    if (orders.isEmpty) {
      return const Center(child: Text('لا توجد طلبات مسجلة حتى الآن.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: orders.length,
      itemBuilder: (context, i) {
        final o = orders[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('طلب ${o.id}', style: Theme.of(context).textTheme.titleMedium),
                    Chip(label: Text(o.status)),
                  ],
                ),
                Text('${o.customerName} • ${o.phone}'),
                Text(o.addressText),
                Text('الدفع: ${o.paymentMethod.label} • الإجمالي: ${o.totalEgp.toStringAsFixed(0)} ج.م'),
                const Divider(),
                ...o.summaryLines.map((line) => Text('• $line')),
              ],
            ),
          ),
        );
      },
    );
  }
}

class OwnerDashboardTab extends StatefulWidget {
  final StoreController controller;
  const OwnerDashboardTab({super.key, required this.controller});

  @override
  State<OwnerDashboardTab> createState() => _OwnerDashboardTabState();
}

class _OwnerDashboardTabState extends State<OwnerDashboardTab> {
  final _pinCtrl = TextEditingController();
  final _newPinCtrl = TextEditingController();

  @override
  void dispose() {
    _pinCtrl.dispose();
    _newPinCtrl.dispose();
    super.dispose();
  }

  Future<void> _showProductSheet({Product? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final catCtrl = TextEditingController(text: existing?.category ?? 'صيانة وأدوات');
    final priceCtrl = TextEditingController(text: existing?.priceEgp.toStringAsFixed(0) ?? '');
    final stockCtrl = TextEditingController(text: existing?.stock.toString() ?? '10');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(existing == null ? 'إضافة منتج جديد' : 'تعديل المنتج',
                  style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: 10),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'اسم المنتج', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: catCtrl,
                decoration: const InputDecoration(labelText: 'القسم', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'السعر (ج.م)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: stockCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'الكمية المتاحة', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () async {
                  final price = double.tryParse(priceCtrl.text.trim()) ?? -1;
                  final stock = int.tryParse(stockCtrl.text.trim()) ?? -1;
                  try {
                    if (existing == null) {
                      await widget.controller.addProduct(
                        name: nameCtrl.text,
                        category: catCtrl.text,
                        priceEgp: price,
                        stock: stock,
                      );
                    } else {
                      await widget.controller.updateProduct(
                        productId: existing.id,
                        name: nameCtrl.text,
                        category: catCtrl.text,
                        priceEgp: price,
                        stock: stock,
                      );
                    }
                    if (ctx.mounted) Navigator.pop(ctx);
                  } catch (e) {
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
                      );
                    }
                  }
                },
                child: const Text('حفظ'),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;

    if (!c.isOwnerUnlocked) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.lock, size: 48),
            const SizedBox(height: 12),
            Text(
              'لوحة تحكم المالك — بيتك أسهل',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'أدخل رمز المالك الكامل للوصول إلى إدارة المنتجات والمبيعات والطلبات.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _pinCtrl,
              obscureText: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'رمز المالك',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () async {
                try {
                  await c.unlockOwner(_pinCtrl.text);
                  _pinCtrl.clear();
                } catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
                  );
                }
              },
              child: const Text('دخول المالك'),
            ),
          ],
        ),
      );
    }

    final totalSales = c.orders.fold<double>(0, (sum, o) => sum + o.totalEgp);

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('صلاحيات المالك الكاملة', style: Theme.of(context).textTheme.titleMedium),
            OutlinedButton.icon(
              onPressed: c.lockOwner,
              icon: const Icon(Icons.lock_outline),
              label: const Text('قفل الجلسة'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('إجمالي المبيعات'),
                      const SizedBox(height: 4),
                      Text('${totalSales.toStringAsFixed(0)} ج.م',
                          style: Theme.of(context).textTheme.titleMedium),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('عدد الطلبات'),
                      const SizedBox(height: 4),
                      Text('${c.orders.length}', style: Theme.of(context).textTheme.titleMedium),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => _showProductSheet(),
          icon: const Icon(Icons.add),
          label: const Text('إضافة منتج جديد'),
        ),
        const SizedBox(height: 12),
        Text('إدارة المنتجات والمخزون', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        ...c.products.map((p) {
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text(p.name),
              subtitle: Text('${p.priceEgp.toStringAsFixed(0)} ج.م • المخزون: ${p.stock}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit),
                    onPressed: () => _showProductSheet(existing: p),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => c.deleteProduct(p.id),
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 12),
        Text('إدارة حالة الطلبات', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        ...c.orders.map((o) {
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text('طلب ${o.id} — ${o.totalEgp.toStringAsFixed(0)} ج.م'),
              subtitle: Text('${o.customerName} • ${o.paymentMethod.label}'),
              trailing: DropdownButton<String>(
                value: o.status,
                items: const [
                  DropdownMenuItem(value: 'جديد', child: Text('جديد')),
                  DropdownMenuItem(value: 'قيد التجهيز', child: Text('قيد التجهيز')),
                  DropdownMenuItem(value: 'تم التوصيل', child: Text('تم التوصيل')),
                ],
                onChanged: (val) {
                  if (val != null) c.updateOrderStatus(o.id, val);
                },
              ),
            ),
          );
        }),
        const Divider(height: 24),
        Text('تغيير رمز المالك', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _newPinCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'رمز جديد (4 أرقام فأكثر)',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(
              onPressed: () async {
                try {
                  await c.updateOwnerPin(_newPinCtrl.text);
                  _newPinCtrl.clear();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تم تحديث رمز المالك.')),
                  );
                } catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
                  );
                }
              },
              child: const Text('حفظ الرمز'),
            ),
          ],
        ),
      ],
    );
  }
}
