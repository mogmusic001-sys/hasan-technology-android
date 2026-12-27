import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const supabaseUrl = 'https://krginzqakksvjmgokjep.supabase.co';
const supabaseKey = 'sb_publishable_syRc0xV3FT2zVo5W4nuW9w_lb4-W6ig';
bool appAdminSession = false;
const blue = Color(0xFF1769AA);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseKey);
  appAdminSession = false;
  if (Supabase.instance.client.auth.currentUser != null) {
    try {
      appAdminSession = await Supabase.instance.client.rpc('is_app_admin') == true;
      if (!appAdminSession) await Supabase.instance.client.auth.signOut();
    } catch (_) {
      appAdminSession = false;
      await Supabase.instance.client.auth.signOut();
    }
  }
  runApp(const HasanTechnologyApp());
}
final db = Supabase.instance.client;

class HasanTechnologyApp extends StatelessWidget {
  const HasanTechnologyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Hasan Technology',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: blue), useMaterial3: true, scaffoldBackgroundColor: const Color(0xFFF5F8FC)),
    home: const ShopPage(),
  );
}

class ShopPage extends StatefulWidget {
  const ShopPage({super.key});
  @override State<ShopPage> createState() => _ShopPageState();
}
class _ShopPageState extends State<ShopPage> {
  List<Map<String,dynamic>> products = [];
  List<Map<String,dynamic>> cartItems = [];
  List<Map<String,dynamic>> catalogPreview = [];
  bool loading = true;
  String search = '';
  int _selectedTab = 0;
  late final StreamSubscription<AuthState> _authSubscription;
  @override void initState() {
    super.initState();
    _authSubscription = db.auth.onAuthStateChange.listen((event) {
      if (event.event == AuthChangeEvent.signedOut) {
        appAdminSession = false;
        if (mounted) setState(() {});
      }
    });
    load();
  }
  @override void dispose() { _authSubscription.cancel(); super.dispose(); }
  Future<void> load() async {
    setState(() => loading = true);
    try {
      final rows = await db.from('products').select().eq('is_active', true).order('created_at', ascending: false);
      // Load catalog photos independently of shop products so the phone catalog
      // remains visible even after products have been added to the storefront.
      // Show every catalog image that has already been safely copied into
      // our own Supabase Storage bucket. This keeps unverified external URLs
      // out of the featured image strip and includes all uploaded catalog photos.
      final catalogRows = await db.from('phone_catalog_repair_staging_20261226')
          .select('id,brand,model,image_url,released_date,image_stored_at')
          .not('image_stored_at', 'is', null)
          .not('image_url', 'is', null)
          .neq('image_url', '')
          .order('image_stored_at', ascending: false)
          .limit(30);
      final preview = List<Map<String,dynamic>>.from(catalogRows);
      if (mounted) setState(() {
        products = List<Map<String,dynamic>>.from(rows);
        catalogPreview = preview;
        loading = false;
      });
    } catch (_) { if (mounted) setState(() => loading = false); }
  }
  void msg(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  void addToCart(Map<String, dynamic> product) {
    if ((product['stock_quantity'] as num? ?? 0) < 1) {
      msg('This product is currently out of stock.');
      return;
    }
    final index = cartItems.indexWhere((item) => item['product']['id'] == product['id']);
    setState(() {
      if (index >= 0) {
        final current = (cartItems[index]['quantity'] as num).toInt();
        final stock = (product['stock_quantity'] as num).toInt();
        if (current < stock) cartItems[index]['quantity'] = current + 1;
      } else {
        cartItems.add({'product': Map<String, dynamic>.from(product), 'quantity': 1});
      }
    });
    msg('Added to cart.');
  }
  void updateCartQuantity(String productId, int quantity) {
    setState(() {
      final index = cartItems.indexWhere((item) => item['product']['id'] == productId);
      if (index < 0) return;
      if (quantity <= 0) {
        cartItems.removeAt(index);
      } else {
        final stock = (cartItems[index]['product']['stock_quantity'] as num? ?? 0).toInt();
        cartItems[index]['quantity'] = quantity.clamp(1, stock > 0 ? stock : 1);
      }
    });
  }
  List<Map<String,dynamic>> get filtered => products.where((p) => '${p['brand'] ?? ''} ${p['model'] ?? ''}'.toLowerCase().contains(search.toLowerCase())).toList();
  List<Map<String,dynamic>> get filteredCatalogPreview => catalogPreview.where((p) => '${p['brand'] ?? ''} ${p['model'] ?? ''}'.toLowerCase().contains(search.toLowerCase())).toList();
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: 18,
      title: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('HASAN TECHNOLOGY', style: TextStyle(fontSize: 17, letterSpacing: .5, fontWeight: FontWeight.w900, color: Color(0xFF14243A))),
        Text('SMART LIFE. SMART CHOICE.', style: TextStyle(fontSize: 9, letterSpacing: 1.2, color: Color(0xFF7B8794))),
      ]),
      actions: [
        IconButton(tooltip: 'Full Phone Catalog', icon: const Icon(Icons.phone_android), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CatalogPage()))),
        if (appAdminSession && db.auth.currentUser != null)
          Tooltip(message: 'Admin logout', child: TextButton.icon(icon: const Icon(Icons.logout_rounded), label: const Text('Logout'), onPressed: adminLogout))
        else
          IconButton(tooltip: 'Admin login', icon: const Icon(Icons.admin_panel_settings_outlined), onPressed: adminLogin),
        IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh), onPressed: load),
      ],
    ),
    body: RefreshIndicator(onRefresh: load, child: ListView(padding: const EdgeInsets.only(bottom: 20), children: [
      TextField(onChanged: (v) => setState(() => search = v), decoration: InputDecoration(hintText: 'Search products, brands and models', hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF98A2AE)), prefixIcon: const Icon(Icons.search_rounded), suffixIcon: const Icon(Icons.tune_rounded), filled: true, fillColor: Colors.white, contentPadding: const EdgeInsets.symmetric(vertical: 13), border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide.none))),
      const SizedBox(height: 16),
      Container(height: 164, padding: const EdgeInsets.all(20), decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF10243B), Color(0xFF1B527C)])), child: Stack(children: [
        const Positioned(right: 0, top: 8, child: Icon(Icons.devices_other_rounded, size: 110, color: Color(0x3348B8E8))),
        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          const Text('UPGRADE YOUR TECH', style: TextStyle(color: Color(0xFF8ED8F8), fontSize: 10, letterSpacing: 1.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          const Text('Find your next\nfavourite device.', style: TextStyle(color: Colors.white, fontSize: 23, height: 1.12, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          InkWell(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CatalogPage())), child: Container(padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)), child: const Text('EXPLORE CATALOG  →', style: TextStyle(color: Color(0xFF14243A), fontSize: 10, fontWeight: FontWeight.w900)))),
        ]),
      ])),
      const SizedBox(height: 18),
      const Text('SHOP BY CATEGORY', style: TextStyle(fontSize: 13, letterSpacing: .8, fontWeight: FontWeight.w900, color: Color(0xFF26374A))),
      const SizedBox(height: 10),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: GridView.count(
        crossAxisCount: MediaQuery.of(context).size.width < 390 ? 3 : 4,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 10,
        mainAxisSpacing: 12,
        childAspectRatio: MediaQuery.of(context).size.width < 390 ? 0.95 : 1.05,
        children: [
          _categoryShortcut('Phones', Icons.phone_iphone_rounded),
          _categoryShortcut('Tablets', Icons.tablet_mac_rounded),
          _categoryShortcut('Laptops', Icons.laptop_mac_rounded),
          _categoryShortcut('Audio', Icons.headphones_rounded),
          _categoryShortcut('Wearables', Icons.watch_rounded),
          _categoryShortcut('Accessories', Icons.cable_rounded),
          _categoryShortcut('Appliances', Icons.kitchen_rounded),
        ],
      )),
      const SizedBox(height: 16),
      const SizedBox(height: 16),
      Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: const LinearGradient(colors: [Color(0xFFDDEEFF), Color(0xFFF0F7FF)])), child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Find Your Next Phone', style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold, color: blue)),
        SizedBox(height: 5), Text('Best smartphones at the best prices.'),
      ])),
      const SizedBox(height: 18),
      const Text('FEATURED PRODUCTS', style: TextStyle(fontSize: 13, letterSpacing: .8, fontWeight: FontWeight.w900, color: Color(0xFF26374A))),
      const SizedBox(height: 8),
      if (loading) const Center(child: Padding(padding: EdgeInsets.all(35), child: CircularProgressIndicator())),
      if (!loading && filtered.isEmpty && filteredCatalogPreview.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No mobile phones have been added yet.'))),
      if (!loading && filteredCatalogPreview.isNotEmpty) ...[
        const Padding(padding: EdgeInsets.only(top: 8, bottom: 6), child: Text('PHONE CATALOG • AVAILABLE IMAGES', style: TextStyle(fontWeight: FontWeight.bold))),
        ...filteredCatalogPreview.map((p) => Card(color: Colors.white, child: ListTile(
          leading: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(
            p['image_url'].toString(), width: 104, height: 72, fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const Icon(Icons.phone_android),
          )),
          title: Text('${p['brand'] ?? ''} ${p['model'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text('Released: ${p['released_date'] ?? 'Not available'} • View full specifications'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CatalogPage())),
        ))),
      ],
      ...filtered.map((p) => Card(color: Colors.white, child: ListTile(
        leading: (p['image_urls'] is List && (p['image_urls'] as List).isNotEmpty)
          ? ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network((p['image_urls'] as List).first.toString(), width: 104, height: 72, fit: BoxFit.contain, errorBuilder: (_,__,___) => const Icon(Icons.phone_iphone)))
          : const CircleAvatar(child: Icon(Icons.phone_iphone)),
        title: Text('${p['brand'] ?? ''} ${p['model'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('BDT ${p['price'] ?? 0}  •  Stock: ${p['stock_quantity'] ?? 0}'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => SafeArea(child: Padding(padding: const EdgeInsets.all(22), child: ListView(shrinkWrap: true, children: [
          Text('${p['brand'] ?? ''} ${p['model'] ?? ''}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8), Text('Price: BDT ${p['price'] ?? 0}'),
          Text('Stock: ${p['stock_quantity'] ?? 0}'),
          if ((p['description'] ?? '').toString().isNotEmpty) Text(p['description'].toString()),
          if (p['specifications'] is Map) ...(p['specifications'] as Map).entries.map((e) => Text('${e.key}: ${e.value}')),
          const SizedBox(height: 16),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: (p['stock_quantity'] as num? ?? 0) > 0 ? () {
              addToCart(p);
              Navigator.pop(context);
            } : null,
            icon: const Icon(Icons.add_shopping_cart),
            label: const Text('Add to Cart'),
          )),
        ])))),
      ))),
    ])),
    bottomNavigationBar: NavigationBar(
      backgroundColor: Colors.white,
      elevation: 8,
      height: 66,
      selectedIndex: _selectedTab,
      onDestinationSelected: (index) {
        setState(() => _selectedTab = index);
        if (index == 0) return;
        if (index == 1) {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoryPage()));
        } else if (index == 2) {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoryLandingPage(
            title: 'Appliances', icon: Icons.kitchen_outlined,
            subtitle: 'Home appliances and kitchen devices. Products will appear here when added.')));
        } else if (index == 3) {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const ReferenceSectionPage(
            title: 'Clips', subtitle: 'Product videos and short reviews will appear here.',
            icon: Icons.play_circle_outline,)));
        } else if (index == 4) {
          Navigator.push(context, MaterialPageRoute(builder: (_) => CartPage(
            items: cartItems,
            onQuantityChanged: updateCartQuantity,
          )));
        } else if (index == 5) {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const ReferenceSectionPage(
            title: 'Account', subtitle: 'Sign-in, orders, saved items and support.',
            icon: Icons.person_outline,)));
        }
      },
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
        NavigationDestination(icon: Icon(Icons.category_outlined), selectedIcon: Icon(Icons.category), label: 'Category'),
        NavigationDestination(icon: Icon(Icons.kitchen_outlined), label: 'Home Appliance'),
        NavigationDestination(icon: Icon(Icons.play_circle_outline), label: 'Clips'),
        NavigationDestination(icon: Icon(Icons.shopping_cart_outlined), label: 'Cart'),
        NavigationDestination(icon: Icon(Icons.person_outline), label: 'Account'),
      ],
    ),
  );


  Widget _categoryShortcut(String label, IconData icon) => InkWell(
    onTap: () {
      if (label == 'Phones') {
        Navigator.push(context, MaterialPageRoute(builder: (_) => const CatalogPage()));
      } else {
        Navigator.push(context, MaterialPageRoute(builder: (_) => CategoryLandingPage(
          title: label, icon: icon,
          subtitle: '$label products will be shown here when they are added to the store.')));
      }
    },
    borderRadius: BorderRadius.circular(14),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Container(width: 58, height: 58, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE7EBEF))), child: Icon(icon, color: const Color(0xFF244E70), size: 27)),
      const SizedBox(height: 6),
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF536273))),
    ]),
  );

  Future<void> adminLogout() async {
    try {
      await db.auth.signOut();
      appAdminSession = false;
      if (mounted) {
        setState(() {});
        msg('Admin logged out. Editing is disabled.');
      }
    } catch (_) { if (mounted) msg('Could not log out. Please try again.'); }
  }

  Future<void> adminLogin() async {
    final email = TextEditingController();
    final pass = TextEditingController();
    await showDialog(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Admin Login'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
        TextField(controller: pass, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        FilledButton(onPressed: () async {
          try {
            final loginEmail = email.text.trim().toLowerCase();
            if (loginEmail.isEmpty || pass.text.isEmpty) { msg('Enter your email and password.'); return; }
            await db.auth.signInWithPassword(email: loginEmail, password: pass.text);
            final allowed = await db.rpc('is_app_admin');
            if (allowed != true) { await db.auth.signOut(); appAdminSession = false; msg('This email is not authorized as an administrator.'); return; }
            appAdminSession = true;
            if (!mounted) return;
            setState(() {});
            Navigator.pop(ctx);
            Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminPage()));
          } on AuthException catch (e) { msg(e.message); }
          catch (_) { msg('Login failed. Check your email and password.'); }
        }, child: const Text('Login')),
      ],
    ));
    email.dispose(); pass.dispose();
  }
}

class CartPage extends StatefulWidget {
  final List<Map<String, dynamic>> items;
  final void Function(String productId, int quantity) onQuantityChanged;
  const CartPage({super.key, required this.items, required this.onQuantityChanged});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  late List<Map<String, dynamic>> _items;

  @override
  void initState() {
    super.initState();
    _items = widget.items.map((item) => Map<String, dynamic>.from(item)..['product'] = Map<String, dynamic>.from(item['product'] as Map)).toList();
  }

  void _changeQuantity(String productId, int quantity) {
    widget.onQuantityChanged(productId, quantity);
    setState(() {
      final index = _items.indexWhere((item) => item['product']['id'].toString() == productId);
      if (index < 0) return;
      if (quantity <= 0) {
        _items.removeAt(index);
      } else {
        final stock = (_items[index]['product']['stock_quantity'] as num? ?? 0).toInt();
        _items[index]['quantity'] = quantity.clamp(1, stock > 0 ? stock : 1);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final subtotal = _items.fold<double>(0, (sum, item) {
      final product = item['product'] as Map<String, dynamic>;
      return sum + ((product['price'] as num?)?.toDouble() ?? 0) * (item['quantity'] as num).toInt();
    });
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8FC),
      appBar: AppBar(backgroundColor: Colors.white, title: const Text('Shopping Cart')),
      body: _items.isEmpty
        ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.shopping_cart_outlined, size: 64, color: Color(0xFF9AA8B6)),
            SizedBox(height: 12),
            Text('Your cart is empty', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            SizedBox(height: 5),
            Text('Add products to your cart to see them here.'),
          ]))
        : ListView.separated(
            padding: const EdgeInsets.all(14),
            itemCount: _items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 9),
            itemBuilder: (context, index) {
              final item = _items[index];
              final product = item['product'] as Map<String, dynamic>;
              final quantity = (item['quantity'] as num).toInt();
              final images = product['image_urls'];
              final imageUrl = images is List && images.isNotEmpty ? images.first.toString() : '';
              return Card(
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    imageUrl.isEmpty
                      ? const SizedBox(width: 64, height: 64, child: Icon(Icons.devices_other, size: 34))
                      : Image.network(imageUrl, width: 64, height: 64, fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const SizedBox(width: 64, height: 64, child: Icon(Icons.devices_other))),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${product['brand'] ?? ''} ${product['model'] ?? product['name'] ?? ''}'.trim(),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text('BDT ${product['price'] ?? 0}', style: const TextStyle(color: blue, fontWeight: FontWeight.w700)),
                      Row(children: [
                        IconButton(visualDensity: VisualDensity.compact, onPressed: () => _changeQuantity(product['id'].toString(), quantity - 1), icon: const Icon(Icons.remove_circle_outline)),
                        Text('$quantity'),
                        IconButton(visualDensity: VisualDensity.compact, onPressed: () => _changeQuantity(product['id'].toString(), quantity + 1), icon: const Icon(Icons.add_circle_outline)),
                        const Spacer(),
                        Text('BDT ${(((product['price'] as num?)?.toDouble() ?? 0) * quantity).toStringAsFixed(0)}',
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      ]),
                    ])),
                  ]),
                ),
              );
            },
          ),
      bottomNavigationBar: _items.isEmpty ? null : SafeArea(
        child: Container(
          padding: const EdgeInsets.all(16),
          color: Colors.white,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Subtotal', style: TextStyle(fontWeight: FontWeight.w600)),
              Text('BDT ${subtotal.toStringAsFixed(0)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: blue)),
            ]),
            const SizedBox(height: 10),
            const SizedBox(width: double.infinity, child: FilledButton(
              onPressed: null,
              child: Text('Checkout — coming next'),
            )),
          ]),
        ),
      ),
    );
  }
}

class CategoryLandingPage extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  const CategoryLandingPage({super.key, required this.title, required this.subtitle, required this.icon});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF5F8FC),
    appBar: AppBar(backgroundColor: Colors.white, title: Text(title)),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: db.from('products').select().eq('category', title).eq('is_active', true).order('created_at', ascending: false),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Could not load $title products.'));
        }
        final items = snapshot.data ?? [];
        if (items.isEmpty) {
          return Center(child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 104, height: 104,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: const Color(0xFFE3EAF1))),
                child: Icon(icon, size: 56, color: const Color(0xFF244E70))),
              const SizedBox(height: 20),
              Text(title, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: Color(0xFF14243A))),
              const SizedBox(height: 8),
              Text('No $title products have been added yet.', textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF718092))),
            ]),
          ));
        }
        return ListView.separated(
          padding: const EdgeInsets.all(14),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final p = items[index];
            final urls = p['image_urls'];
            final image = urls is List && urls.isNotEmpty ? urls.first.toString() : '';
            return Card(
              color: Colors.white,
              child: ListTile(
                leading: image.isEmpty ? Icon(icon, size: 38, color: const Color(0xFF244E70))
                  : Image.network(image, width: 58, height: 58, fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Icon(icon, size: 38, color: const Color(0xFF244E70))),
                title: Text('${p['brand'] ?? ''} ${p['model'] ?? p['name'] ?? ''}'.trim(),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('BDT ${p['price'] ?? 0} • Stock: ${p['stock_quantity'] ?? 0}'),
              ),
            );
          },
        );
      },
    ),
  );
}

class CategoryPage extends StatelessWidget {
  const CategoryPage({super.key});
  static const entries = <(String, IconData)>[
    ('Phones', Icons.phone_iphone_rounded),
    ('Tablets', Icons.tablet_mac_rounded),
    ('Laptops', Icons.laptop_mac_rounded),
    ('Audio', Icons.headphones_rounded),
    ('Wearables', Icons.watch_rounded),
    ('Accessories', Icons.cable_rounded),
    ('Appliances', Icons.kitchen_rounded),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF5F8FC),
    appBar: AppBar(backgroundColor: Colors.white, title: const Text('Categories')),
    body: GridView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: entries.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 1.35),
      itemBuilder: (context, index) {
        final entry = entries[index];
        return InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            if (entry.$1 == 'Phones') {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const CatalogPage()));
            } else {
              Navigator.push(context, MaterialPageRoute(builder: (_) => CategoryLandingPage(
                title: entry.$1, icon: entry.$2,
                subtitle: '${entry.$1} products will be shown here when they are added to the store.')));
            }
          },
          child: Container(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE3EAF1))),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(entry.$2, size: 38, color: const Color(0xFF244E70)),
              const SizedBox(height: 10),
              Text(entry.$1, style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF26374A))),
            ]),
          ),
        );
      },
    ),
  );
}

class ReferenceSectionPage extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  const ReferenceSectionPage({super.key, required this.title, required this.subtitle, required this.icon});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: Center(child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 88, height: 88,
          decoration: BoxDecoration(color: blue.withValues(alpha: 0.08), shape: BoxShape.circle),
          child: Icon(icon, size: 42, color: blue)),
        const SizedBox(height: 18),
        Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
      ]),
    )),
  );
}

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});
  @override State<AdminPage> createState() => _AdminPageState();
}
class _AdminPageState extends State<AdminPage> {
  List<Map<String,dynamic>> items = [];
  bool loading = true;
  bool _migratingImages = false;
  @override void initState() { super.initState(); refresh(); }
  void toast(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  Future<void> manageAdminEmails() async {
    final email = TextEditingController();
    List<Map<String,dynamic>> admins = [];
    Future<void> reload(StateSetter setLocal) async {
      final rows = await db.from('admin_users').select('email,is_active,created_at').order('created_at');
      setLocal(() => admins = List<Map<String,dynamic>>.from(rows));
    }
    await showDialog(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setLocal) {
      if (admins.isEmpty) { reload(setLocal); }
      return AlertDialog(
        title: const Text('Manage Admin Emails'),
        content: SizedBox(width: double.maxFinite, child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'New admin email')),
          FilledButton(onPressed: () async {
            final value = email.text.trim().toLowerCase();
            if (!value.contains('@') || !value.contains('.')) { toast('Enter a valid email address.'); return; }
            try {
              await db.from('admin_users').upsert({'email': value, 'is_active': true}, onConflict: 'email');
              email.clear(); await reload(setLocal);
              toast('Email approved. The account must already exist under Authentication > Users.');
            } catch (e) { toast('Could not add: $e'); }
          }, child: const Text('Add Email')),
          const Divider(),
          Flexible(child: ListView(shrinkWrap: true, children: admins.map((a) => ListTile(
            dense: true, title: Text(a['email'].toString()),
            subtitle: Text(a['is_active'] == true ? 'Active' : 'Inactive'),
            trailing: IconButton(icon: Icon(a['is_active'] == true ? Icons.block : Icons.check_circle_outline),
              onPressed: () async {
                try { await db.from('admin_users').update({'is_active': !(a['is_active'] == true)}).eq('email', a['email']); await reload(setLocal); }
                catch (e) { toast('Could not update: $e'); }
              }),
          )).toList())),
        ])),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
      );
    }));
    email.dispose();
  }

  Future<void> migrateCatalogImages() async {
    if (!appAdminSession || db.auth.currentUser == null) {
      toast('Only signed-in administrators can migrate images.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Store verified catalog images?'),
        content: const Text(
          'This will copy only images with verified reuse-rights information into your Supabase product-images bucket. '
          'Images without the required rights details will be skipped. The production catalog will not be changed.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Continue')),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _migratingImages = true);
    var stored = 0, skipped = 0, failed = 0, alreadyStored = 0, scanned = 0;
    try {
      final token = db.auth.currentSession?.accessToken;
      if (token == null || token.isEmpty) throw Exception('Admin session expired. Please sign in again.');
      for (var offset = 0; offset < 500; offset += 25) {
        final response = await db.functions.invoke(
          'migrate-phone-images',
          headers: {'Authorization': 'Bearer $token'},
          body: {'offset': offset, 'limit': 25},
        );
        if (response.status != 200) {
          throw Exception(response.data?.toString() ?? 'Image storage failed');
        }
        final result = Map<String, dynamic>.from(response.data as Map);
        scanned += (result['returned'] as num?)?.toInt() ?? 0;
        stored += (result['stored'] as num?)?.toInt() ?? 0;
        skipped += (result['skipped'] as num?)?.toInt() ?? 0;
        failed += (result['failed'] as num?)?.toInt() ?? 0;
        final details = result['results'];
        if (details is List) {
          alreadyStored += details.where((item) =>
            item is Map && item['status'] == 'already_stored').length;
        }
        if (((result['returned'] as num?)?.toInt() ?? 0) < 25) break;
      }
      if (mounted) {
        toast('Checked: $scanned • Newly stored: $stored • Already stored: $alreadyStored • Skipped: $skipped • Failed: $failed');
      }
    } catch (e) {
      if (mounted) toast('Image migration error: $e');
    } finally {
      if (mounted) setState(() => _migratingImages = false);
    }
  }

  Future<void> refresh() async {
    try {
      final data = await db.from('products').select().order('created_at', ascending: false);
      if (mounted) setState(() { items = List<Map<String,dynamic>>.from(data); loading = false; });
    } catch (_) { if (mounted) setState(() => loading = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF5F6F8),
    appBar: AppBar(
      backgroundColor: Colors.white, elevation: 0, scrolledUnderElevation: 0,
      title: const Text('Admin Dashboard', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF14243A))),
      actions: [
        IconButton(tooltip: 'Manage Admin Emails', onPressed: manageAdminEmails, icon: const Icon(Icons.manage_accounts_outlined)),
        IconButton(tooltip: 'Sign Out', onPressed: () async { appAdminSession = false; await db.auth.signOut(); if (mounted) Navigator.pop(context); }, icon: const Icon(Icons.logout_rounded)),
      ],
    ),
    floatingActionButton: (appAdminSession && db.auth.currentUser != null)
      ? FloatingActionButton.extended(onPressed: addProduct, icon: const Icon(Icons.add), label: const Text('Add Product'))
      : null,
    body: loading ? const Center(child: CircularProgressIndicator()) : RefreshIndicator(
      onRefresh: refresh,
      child: ListView(padding: const EdgeInsets.all(14), children: [
        Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: const LinearGradient(colors: [Color(0xFF10243B), Color(0xFF1B527C)])),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('STORE MANAGEMENT', style: TextStyle(color: Color(0xFF8ED8F8), fontSize: 10, letterSpacing: 1.5, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text('Welcome, Admin', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            Row(children: [
              const Icon(Icons.inventory_2_outlined, color: Colors.white70, size: 20),
              const SizedBox(width: 8),
              Text('${items.length} products in your store', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
            ]),
          ]),
        ),
        const SizedBox(height: 18),
        Card(
          color: Colors.white,
          child: ListTile(
            leading: const Icon(Icons.cloud_upload_outlined, color: blue, size: 30),
            title: const Text('Image Migration', style: TextStyle(fontWeight: FontWeight.w800)),
            subtitle: const Text('Store rights-verified catalog photos in Supabase Storage.'),
            trailing: _migratingImages
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
              : OutlinedButton.icon(
                  onPressed: _migratingImages ? null : migrateCatalogImages,
                  icon: const Icon(Icons.upload_rounded, size: 17),
                  label: const Text('Run'),
                ),
          ),
        ),
        const SizedBox(height: 14),
        const Text('PRODUCT MANAGEMENT', style: TextStyle(fontSize: 12, letterSpacing: .8, fontWeight: FontWeight.w900, color: Color(0xFF26374A))),
        const SizedBox(height: 9),
        if (items.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No products have been added yet.'))),
        ...items.map((p) => Container(
          margin: const EdgeInsets.only(bottom: 9),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13), border: Border.all(color: const Color(0xFFE8ECF0))),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            leading: (p['image_urls'] is List && (p['image_urls'] as List).isNotEmpty)
              ? ClipRRect(borderRadius: BorderRadius.circular(9), child: Image.network((p['image_urls'] as List).first.toString(), width: 62, height: 62, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.phone_android_rounded)))
              : Container(width: 52, height: 58, decoration: BoxDecoration(color: const Color(0xFFF1F4F7), borderRadius: BorderRadius.circular(9)), child: const Icon(Icons.phone_android_rounded, color: Color(0xFF8292A1))),
            title: Text('${p['brand'] ?? ''} ${p['model'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            subtitle: Padding(padding: const EdgeInsets.only(top: 5), child: Text('BDT ${p['price'] ?? 0}  •  Stock ${p['stock_quantity'] ?? 0}', style: const TextStyle(fontSize: 11, color: Color(0xFF718092)))),
            trailing: (appAdminSession && db.auth.currentUser != null)
              ? IconButton(tooltip: 'Delete product', icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent), onPressed: () => remove(p))
              : null,
          ),
        )),
        const SizedBox(height: 70),
      ]),
    ),
  );

  Future<void> addProduct() async {
    if (!appAdminSession || db.auth.currentUser == null) return;
    final brand = TextEditingController(), model = TextEditingController(), price = TextEditingController(), stock = TextEditingController(), desc = TextEditingController(), image = TextEditingController(), category = TextEditingController(text: 'Phones');
    XFile? selectedImage;
    final ok = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: const Text('Add New Product'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            value: category.text,
            decoration: const InputDecoration(labelText: 'Product Category'),
            items: const ['Phones', 'Tablets', 'Laptops', 'Audio', 'Wearables', 'Accessories', 'Appliances']
              .map((value) => DropdownMenuItem<String>(value: value, child: Text(value))).toList(),
            onChanged: (value) { if (value != null) category.text = value; },
          ),
          TextField(controller: brand, decoration: const InputDecoration(labelText: 'Brand')),
          TextField(controller: model, decoration: const InputDecoration(labelText: 'Model')),
          TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price (BDT)')),
          TextField(controller: stock, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Stock')),
          TextField(controller: image, decoration: const InputDecoration(labelText: 'Image URL (optional)')),
          const SizedBox(height: 10),
          if (selectedImage != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.file(File(selectedImage!.path), height: 130, width: double.infinity, fit: BoxFit.contain),
            ),
            TextButton.icon(
              onPressed: () => setLocal(() => selectedImage = null),
              icon: const Icon(Icons.close),
              label: const Text('Remove selected image'),
            ),
          ],
          OutlinedButton.icon(
            onPressed: () async {
              try {
                final picked = await ImagePicker().pickImage(
                  source: ImageSource.gallery,
                  imageQuality: 88,
                  maxWidth: 2000,
                  maxHeight: 2000,
                );
                if (picked != null) setLocal(() => selectedImage = picked);
              } catch (e) {
                toast('Could not open gallery: $e');
              }
            },
            icon: const Icon(Icons.photo_library_outlined),
            label: Text(selectedImage == null ? 'Choose from Gallery' : 'Choose another photo'),
          ),
          const Text('JPG, PNG or WebP • Maximum 5 MB', style: TextStyle(fontSize: 11, color: Colors.blueGrey)),
          TextField(controller: desc, decoration: const InputDecoration(labelText: 'Description')),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    ));
    if (ok == true) {
      String? uploadedPath;
      try {
        if (!appAdminSession || db.auth.currentUser == null) {
          throw Exception('Admin session expired. Please sign in again.');
        }
        final imageUrls = <String>[];
        if (image.text.trim().isNotEmpty) imageUrls.add(image.text.trim());
        if (selectedImage != null) {
          final bytes = await selectedImage!.readAsBytes();
          if (bytes.length > 5 * 1024 * 1024) {
            throw Exception('Image is larger than the 5 MB upload limit.');
          }
          final name = selectedImage!.name.toLowerCase();
          String extension;
          String mime;
          if (name.endsWith('.jpg') || name.endsWith('.jpeg')) {
            extension = 'jpg'; mime = 'image/jpeg';
            if (bytes.length < 3 || bytes[0] != 0xFF || bytes[1] != 0xD8 || bytes[2] != 0xFF) {
              throw Exception('The selected JPG file is not a valid JPEG image.');
            }
          } else if (name.endsWith('.png')) {
            extension = 'png'; mime = 'image/png';
            const signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
            if (bytes.length < signature.length || !List.generate(signature.length, (i) => bytes[i] == signature[i]).every((v) => v)) {
              throw Exception('The selected PNG file is not a valid PNG image.');
            }
          } else if (name.endsWith('.webp')) {
            extension = 'webp'; mime = 'image/webp';
            if (bytes.length < 12 || String.fromCharCodes(bytes.sublist(0, 4)) != 'RIFF' || String.fromCharCodes(bytes.sublist(8, 12)) != 'WEBP') {
              throw Exception('The selected WebP file is not a valid WebP image.');
            }
          } else {
            throw Exception('Choose a JPG, PNG or WebP image.');
          }
          final stamp = DateTime.now().toUtc().microsecondsSinceEpoch;
          uploadedPath = 'products/${stamp}.$extension';
          await db.storage.from('product-images').uploadBinary(
            uploadedPath!,
            bytes,
            fileOptions: FileOptions(contentType: mime, cacheControl: '3600', upsert: false),
          );
          imageUrls.add(db.storage.from('product-images').getPublicUrl(uploadedPath!));
        }
        await db.from('products').insert({
          'name': '${brand.text.trim()} ${model.text.trim()}'.trim(),
          'brand': brand.text.trim(), 'model': model.text.trim(),
          'category': category.text.trim().isEmpty ? 'Phones' : category.text.trim(),
          'price': num.tryParse(price.text) ?? 0,
          'stock_quantity': int.tryParse(stock.text) ?? 0,
          'description': desc.text.trim(),
          'image_urls': imageUrls,
          'specifications': <String,dynamic>{}, 'is_active': true,
        });
        toast('Product added and image saved to Supabase Storage.');
        await refresh();
      } catch (e) {
        if (uploadedPath != null) {
          try { await db.storage.from('product-images').remove([uploadedPath]); } catch (_) {}
        }
        toast('Could not add product: $e');
      }
    }
    brand.dispose(); model.dispose(); price.dispose(); stock.dispose(); desc.dispose(); image.dispose(); category.dispose();
  }

  Future<void> remove(Map<String,dynamic> p) async {
    if (!appAdminSession || db.auth.currentUser == null) return;
    try { await db.from('products').delete().eq('id', p['id']); toast('Product deleted.'); await refresh(); }
    catch (e) { toast('Could not delete: $e'); }
  }
}


class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key});
  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  List<Map<String, dynamic>> phones = [];
  bool loading = true;
  String search = '';
  String? brand;
  String? error;
  bool _migratingImages = false;
  bool _exportingBackup = false;
  bool _isAdmin = false;
  late final StreamSubscription<AuthState> _catalogAuthSubscription;

  @override
  void initState() {
    super.initState();
    _catalogAuthSubscription = db.auth.onAuthStateChange.listen((event) {
      if (event.event == AuthChangeEvent.signedOut) {
        appAdminSession = false;
        if (mounted) setState(() => _isAdmin = false);
      } else if (event.event == AuthChangeEvent.signedIn) {
        _verifyAdminAccess();
      }
    });
    loadPhones();
  }

  @override
  void dispose() {
    _catalogAuthSubscription.cancel();
    super.dispose();
  }

  Future<void> _verifyAdminAccess() async {
    var allowed = false;
    try {
      if (db.auth.currentUser != null) allowed = await db.rpc('is_app_admin') == true;
    } catch (_) { allowed = false; }
    if (!allowed && db.auth.currentUser != null) await db.auth.signOut();
    appAdminSession = allowed;
    if (mounted) setState(() => _isAdmin = allowed);
  }

  Future<void> loadPhones() async {
    setState(() { loading = true; error = null; });
    await _verifyAdminAccess();
    try {
      final rows = await db.from('phone_catalog_repair_staging_20261226')
          .select()
          .gte('released_date', '2024-12-26')
          .lte('released_date', '2026-12-26')
          .order('released_date', ascending: false);
      if (!mounted) return;
      setState(() {
        phones = List<Map<String, dynamic>>.from(rows);
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { loading = false; error = e.toString(); });
    }
  }

  List<String> get brands {
    final values = phones.map((p) => (p['brand'] ?? '').toString())
        .where((s) => s.isNotEmpty).toSet().toList()..sort();
    return values;
  }

  List<Map<String, dynamic>> get filtered => phones.where((p) {
    final name = '${p['brand'] ?? ''} ${p['model'] ?? ''}'.toLowerCase();
    return name.contains(search.toLowerCase()) &&
        (brand == null || p['brand'] == brand);
  }).toList();


  Future<void> _addCatalogPhone() async {
    if (!_isAdmin || db.auth.currentUser == null) return;
    final brand = TextEditingController(), model = TextEditingController();
    final date = TextEditingController(text: DateTime.now().toIso8601String().substring(0,10));
    final chipset = TextEditingController(), display = TextEditingController();
    final memory = TextEditingController(text: '8/128, 8/256');
    final source = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Add Phone to Catalog'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: brand, decoration: const InputDecoration(labelText: 'Brand')),
        TextField(controller: model, decoration: const InputDecoration(labelText: 'Model')),
        TextField(controller: date, decoration: const InputDecoration(labelText: 'Release Date (YYYY-MM-DD)')),
        TextField(controller: chipset, decoration: const InputDecoration(labelText: 'Chipset')),
        TextField(controller: display, decoration: const InputDecoration(labelText: 'Display')),
        TextField(controller: memory, decoration: const InputDecoration(labelText: 'RAM/ROM (e.g. 8/128, 12/256)')),
        TextField(controller: source, decoration: const InputDecoration(labelText: 'Source URL')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
      ],
    ));
    if (ok == true) {
      try {
        final variants = memory.text.split(',').map((entry) {
          final parts = entry.trim().split('/');
          if (parts.length != 2) throw FormatException('RAM/ROM format');
          return {'ram_gb': int.parse(parts[0].trim()), 'storage_gb': int.parse(parts[1].trim())};
        }).toList();
        final d = DateTime.parse(date.text.trim()).toIso8601String().substring(0,10);
        final newPhone = {
          'brand': brand.text.trim(), 'model': model.text.trim(),
          'announced_date': d, 'released_date': d, 'release_status': 'released',
          'chipset': chipset.text.trim().isEmpty ? null : chipset.text.trim(),
          'display': display.text.trim().isEmpty ? null : display.text.trim(),
          'memory_options': variants, 'specifications': <String,dynamic>{},
          'source_name': 'Admin entered',
          'source_url': source.text.trim().isEmpty ? null : source.text.trim(),
          'country_availability': 'Bangladesh',
        };
        // Keep the original catalog untouched until its backup is verified.
        await db.from('phone_catalog_repair_staging_20261226')
            .insert(newPhone);
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Phone added to catalog.')));
        await loadPhones();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not add phone: $e')));
      }
    }
    brand.dispose(); model.dispose(); date.dispose(); chipset.dispose(); display.dispose(); memory.dispose(); source.dispose();
  }


  Future<void> _editCatalogPhone(Map<String, dynamic> phone) async {
    if (!_isAdmin) return;
    final brand = TextEditingController(text: phone['brand']?.toString() ?? '');
    final model = TextEditingController(text: phone['model']?.toString() ?? '');
    final date = TextEditingController(text: phone['released_date']?.toString() ?? '');
    final chipset = TextEditingController(text: phone['chipset']?.toString() ?? '');
    final display = TextEditingController(text: phone['display']?.toString() ?? '');
    final camera = TextEditingController(text: phone['camera']?.toString() ?? '');
    final battery = TextEditingController(text: phone['battery']?.toString() ?? '');
    final imageUrl = TextEditingController(text: phone['image_url']?.toString() ?? '');
    final specs = TextEditingController(
      text: const JsonEncoder.withIndent('  ').convert(
        phone['specifications'] is Map ? phone['specifications'] : <String,dynamic>{}),
    );
    XFile? selectedImage;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: const Text('Edit Phone Details and Image'),
        content: SizedBox(width: 440, child: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: brand, decoration: const InputDecoration(labelText: 'Brand')),
            TextField(controller: model, decoration: const InputDecoration(labelText: 'Model')),
            TextField(controller: date, decoration: const InputDecoration(labelText: 'Release Date (YYYY-MM-DD)')),
            TextField(controller: chipset, decoration: const InputDecoration(labelText: 'Chipset')),
            TextField(controller: display, decoration: const InputDecoration(labelText: 'Display')),
            TextField(controller: camera, decoration: const InputDecoration(labelText: 'Camera')),
            TextField(controller: battery, decoration: const InputDecoration(labelText: 'Battery')),
            TextField(controller: imageUrl, decoration: const InputDecoration(labelText: 'Image URL (optional)')),
            Align(alignment: Alignment.centerLeft, child: TextButton.icon(
              onPressed: () async {
                final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 88, maxWidth: 1800);
                if (picked != null) setDialog(() => selectedImage = picked);
              },
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(selectedImage == null ? 'Choose a New Image from Gallery' : 'New Image Selected'),
            )),
            TextField(controller: specs, minLines: 4, maxLines: 10,
              decoration: const InputDecoration(
                labelText: 'Additional Specifications (JSON)',
                hintText: '{"RAM":"8GB","ROM":"256GB"}',
                border: OutlineInputBorder(),
              )),
            const SizedBox(height: 6),
            const Text('Confirm that you have the rights to use an image before uploading it.',
              style: TextStyle(fontSize: 11, color: Colors.grey)),
          ],
        ))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save Changes')),
        ],
      )),
    );
    if (ok == true) {
      try {
        if (brand.text.trim().isEmpty || model.text.trim().isEmpty) {
          throw Exception('Brand and model are required.');
        }
        final decoded = jsonDecode(specs.text.trim().isEmpty ? '{}' : specs.text.trim());
        if (decoded is! Map) throw const FormatException('Specifications must be a JSON object.');
        String? finalImageUrl = imageUrl.text.trim().isEmpty ? null : imageUrl.text.trim();
        if (selectedImage != null) {
          final bytes = await selectedImage!.readAsBytes();
          final ext = selectedImage!.name.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
          final contentType = ext == 'png' ? 'image/png' : 'image/jpeg';
          final path = 'catalog/${phone['id']}_${DateTime.now().microsecondsSinceEpoch}.$ext';
          await db.storage.from('product-images').uploadBinary(
            path, bytes, fileOptions: FileOptions(contentType: contentType, upsert: false));
          finalImageUrl = db.storage.from('product-images').getPublicUrl(path);
        }
        final releasedDate = date.text.trim().isEmpty
            ? phone['released_date']?.toString()
            : DateTime.parse(date.text.trim()).toIso8601String().substring(0,10);
        if (releasedDate == null || releasedDate.isEmpty) {
          throw Exception('Release date is required.');
        }
        await db.from('phone_catalog_repair_staging_20261226').update({
          'brand': brand.text.trim(),
          'model': model.text.trim(),
          'released_date': releasedDate,
          'chipset': chipset.text.trim().isEmpty ? null : chipset.text.trim(),
          'display': display.text.trim().isEmpty ? null : display.text.trim(),
          'camera': camera.text.trim().isEmpty ? null : camera.text.trim(),
          'battery': battery.text.trim().isEmpty ? null : battery.text.trim(),
          'image_url': finalImageUrl,
          'specifications': Map<String,dynamic>.from(decoded),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        }).eq('id', phone['id']);
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Phone details and image updated.')));
        await loadPhones();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Update failed: $e')));
      }
    }
    for (final c in [brand,model,date,chipset,display,camera,battery,imageUrl,specs]) { c.dispose(); }
  }

  Future<void> _exportCatalogBackup() async {
    if (!_isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Only administrators can create backups.')));
      return;
    }
    setState(() => _exportingBackup = true);
    try {
      final response = await db.functions.invoke('export-phone-catalog-backup', body: {});
      if (response.status != 200) {
        throw Exception(response.data?.toString() ?? 'Backup could not be created');
      }
      final data = Map<String, dynamic>.from(response.data as Map);
      final directory = await getTemporaryDirectory();
      final stamp = DateTime.now().toIso8601String().replaceAll(RegExp(r'[:.]'), '-');
      final originalFile = File('${directory.path}/phone_catalog_backup_$stamp.csv');
      final stagingFile = File('${directory.path}/phone_catalog_staging_backup_$stamp.csv');
      await originalFile.writeAsString(data['phone_catalog_csv'] as String, encoding: utf8, flush: true);
      await stagingFile.writeAsString(data['staging_csv'] as String, encoding: utf8, flush: true);
      await Share.shareXFiles(
        [XFile(originalFile.path), XFile(stagingFile.path)],
        subject: 'Hasan Technology phone catalog backups',
        text: 'Main catalog: ${data['phone_catalog_rows']} rows • Repair catalog: ${data['staging_rows']} rows',
      );
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Two CSV backups were created. Save them to Downloads or Drive from the Share menu.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Backup error: $e')));
    } finally {
      if (mounted) setState(() => _exportingBackup = false);
    }
  }

  Future<void> _migratePhoneImages() async {
    if (!_isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Only administrators can perform this action.')));
      return;
    }
    setState(() => _migratingImages = true);
    var stored = 0, skipped = 0, failed = 0, alreadyStored = 0;
    try {
      final token = db.auth.currentSession?.accessToken;
      if (token == null || token.isEmpty) throw Exception('Admin session expired. Please sign in again.');
      for (var offset = 0; offset < 500; offset += 25) {
        final response = await db.functions.invoke(
          'migrate-phone-images',
          headers: {'Authorization': 'Bearer $token'},
          body: {'offset': offset, 'limit': 25},
        );
        if (response.status != 200) {
          throw Exception(response.data?.toString() ?? 'Image storage failed');
        }
        final result = Map<String, dynamic>.from(response.data as Map);
        stored += (result['stored'] as num?)?.toInt() ?? 0;
        skipped += (result['skipped'] as num?)?.toInt() ?? 0;
        failed += (result['failed'] as num?)?.toInt() ?? 0;
        final details = result['results'];
        if (details is List) {
          alreadyStored += details.where((item) =>
            item is Map && item['status'] == 'already_stored').length;
        }
        if (((result['returned'] as num?)?.toInt() ?? 0) < 25) break;
      }
      await loadPhones();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Newly stored: $stored • Already stored: $alreadyStored • Skipped: $skipped • Failed: $failed')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Image storage error: $e')));
    } finally {
      if (mounted) setState(() => _migratingImages = false);
    }
  }

  Future<void> _showPhoneDetails(Map<String, dynamic> p) async {
    List<Map<String, dynamic>> variants = [];
    try {
      final rows = await db.from('phone_variant_prices').select()
          .eq('phone_id', p['id']).order('ram_gb').order('storage_gb');
      variants = List<Map<String, dynamic>>.from(rows);
    } catch (_) {}
    if (!mounted) return;
    String? selected = variants.isEmpty ? null : variants.first['id'].toString();
    int selectedTab = 0;
    final rawSpecs = p['specifications'] is Map
        ? Map<String, dynamic>.from(p['specifications'] as Map)
        : <String, dynamic>{};
    bool visibleSpec(MapEntry<String, dynamic> e) {
      final k = e.key.toLowerCase();
      return !k.contains('source') && !k.contains('verified') &&
          !k.contains('status') && !k.contains('note') &&
          !k.contains('checked') && !k.endsWith('_url') &&
          e.value != null && e.value.toString().trim().isNotEmpty;
    }
    String labelFor(String key) => key.replaceAll('_', ' ').split(' ')
        .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
    final specGroups = <String, List<MapEntry<String, dynamic>>>{
      'Network & Connectivity': [],
      'Display': [],
      'Performance': [],
      'Camera': [],
      'Battery & Charging': [],
      'Design & Build': [],
      'Other Specifications': [],
    };
    for (final e in rawSpecs.entries.where(visibleSpec)) {
      final k = e.key.toLowerCase();
      final group = k.contains('network') || k.contains('sim') || k.contains('wifi') ||
              k.contains('wi-fi') || k.contains('bluetooth') || k.contains('usb') || k.contains('gps')
          ? 'Network & Connectivity'
          : k.contains('display') || k.contains('screen') || k.contains('resolution') || k.contains('refresh')
          ? 'Display'
          : k.contains('chip') || k.contains('processor') || k.contains('cpu') || k.contains('gpu') ||
              k.contains('ram') || k.contains('storage') || k.contains('os') || k.contains('memory')
          ? 'Performance'
          : k.contains('camera') || k.contains('video') || k.contains('flash')
          ? 'Camera'
          : k.contains('battery') || k.contains('charging') || k.contains('charge')
          ? 'Battery & Charging'
          : k.contains('weight') || k.contains('dimension') || k.contains('build') ||
              k.contains('material') || k.contains('ip rating') || k.contains('model code')
          ? 'Design & Build'
          : 'Other Specifications';
      specGroups[group]!.add(e);
    }
    final summary = [
      if ((p['chipset'] ?? '').toString().trim().isNotEmpty) 'Chipset: ${p['chipset']}',
      if ((p['display'] ?? '').toString().trim().isNotEmpty) 'Display: ${p['display']}',
      if ((p['camera'] ?? '').toString().trim().isNotEmpty) 'Camera: ${p['camera']}',
      if ((p['battery'] ?? '').toString().trim().isNotEmpty) 'Battery: ${p['battery']}',
    ];
    final description = (p['description'] ?? '').toString().trim();
    final warranty = (p['warranty'] ?? p['warranty_info'] ?? '').toString().trim();
    final imageUrls = <String>[];
    if ((p['image_url'] ?? '').toString().trim().isNotEmpty) imageUrls.add(p['image_url'].toString());
    if (p['image_urls'] is List) {
      for (final u in p['image_urls'] as List) {
        if (u != null && u.toString().trim().isNotEmpty && !imageUrls.contains(u.toString())) {
          imageUrls.add(u.toString());
        }
      }
    }
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF7F8FA),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        Map<String, dynamic>? current;
        for (final v in variants) {
          if (v['id'].toString() == selected) { current = v; break; }
        }
        final isAdmin = _isAdmin;
        Widget specSection(String title, List<MapEntry<String, dynamic>> entries) {
          if (entries.isEmpty) return const SizedBox.shrink();
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: const EdgeInsets.fromLTRB(14, 13, 14, 7),
                child: Text(title.toUpperCase(), style: const TextStyle(fontSize: 11,
                  letterSpacing: .7, fontWeight: FontWeight.w900, color: Color(0xFF526477)))),
              ...entries.map((e) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFF0F2F5)))),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 4, child: Text(labelFor(e.key),
                    style: const TextStyle(fontSize: 12, color: Color(0xFF718096), fontWeight: FontWeight.w600))),
                  const SizedBox(width: 10),
                  Expanded(flex: 6, child: Text(e.value.toString(), textAlign: TextAlign.end,
                    style: const TextStyle(fontSize: 12, color: Color(0xFF26374A), fontWeight: FontWeight.w600))),
                ]),
              )),
            ]),
          );
        }
        return SafeArea(child: FractionallySizedBox(
          heightFactor: .96,
          child: Column(children: [
            Container(width: 38, height: 4, margin: const EdgeInsets.only(top: 8, bottom: 5),
              decoration: BoxDecoration(color: const Color(0xFFD2D7DE), borderRadius: BorderRadius.circular(8))),
            Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 20), children: [
              if (imageUrls.isNotEmpty) ...[
                Container(height: 230, padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                  child: PageView.builder(
                    itemCount: imageUrls.length,
                    itemBuilder: (_, i) => Image.network(imageUrls[i], fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Icon(Icons.devices_other, size: 64, color: Colors.grey)),
                  )),
                if (imageUrls.length > 1) Padding(padding: const EdgeInsets.only(top: 8),
                  child: Text('${imageUrls.length} product images', textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11, color: Colors.grey))),
                const SizedBox(height: 14),
              ],
              Text('${p['brand'] ?? ''}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800,
                color: Color(0xFF536273))),
              const SizedBox(height: 3),
              Text('${p['model'] ?? ''}', style: const TextStyle(fontSize: 23, height: 1.15,
                fontWeight: FontWeight.w900, color: Color(0xFF172333))),
              const SizedBox(height: 8),
              if (variants.isNotEmpty) ...[
                Text('BDT ${current?['official_price_bdt'] ?? 'Price unavailable'}',
                  style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: blue)),
                const SizedBox(height: 5),
                DropdownButtonFormField<String>(
                  value: selected,
                  decoration: const InputDecoration(labelText: 'Select RAM / ROM',
                    filled: true, fillColor: Colors.white, border: OutlineInputBorder()),
                  items: variants.map((v) => DropdownMenuItem<String>(
                    value: v['id'].toString(),
                    child: Text('${v['ram_gb']}GB RAM / ${v['storage_gb']}GB ROM'),
                  )).toList(),
                  onChanged: (v) => setSheet(() => selected = v),
                ),
                if (current != null) ...[
                  const SizedBox(height: 8),
                  _priceLine('Official Price', current['official_price_bdt']),
                  _priceLine('Unofficial Price', current['unofficial_price_bdt']),
                ],
              ],
              if (summary.isNotEmpty) Container(
                margin: const EdgeInsets.only(top: 12, bottom: 14),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ...summary.map((line) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(line, style: const TextStyle(fontSize: 14, height: 1.35, color: Color(0xFF26374A))))),
                ]),
              ),
              Row(children: [
                for (var i = 0; i < 3; i++)
                  Expanded(child: Padding(padding: const EdgeInsets.only(right: 6),
                    child: InkWell(onTap: () => setSheet(() => selectedTab = i),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(padding: const EdgeInsets.symmetric(vertical: 11),
                        decoration: BoxDecoration(color: selectedTab == i ? const Color(0xFFEF8A2F) : Colors.white,
                          borderRadius: BorderRadius.circular(8)),
                        child: Text(['Specifications', 'Description', 'Warranty'][i],
                          textAlign: TextAlign.center, style: TextStyle(fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: selectedTab == i ? Colors.white : const Color(0xFF364454))))))),
              ]),
              const SizedBox(height: 12),
              if (selectedTab == 0) ...[
                for (final entry in specGroups.entries) specSection(entry.key, entry.value),
                if (specGroups.values.every((v) => v.isEmpty) && summary.isEmpty)
                  const Padding(padding: EdgeInsets.all(18), child: Text('Specifications will be updated soon.')),
              ] else if (selectedTab == 1) Container(
                width: double.infinity, padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: Text(description.isEmpty ? 'Description will be updated soon.' : description,
                  style: const TextStyle(fontSize: 13, height: 1.55, color: Color(0xFF354456))),
              ) else Container(
                width: double.infinity, padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: Text(warranty.isEmpty ? 'Warranty information will be updated soon.' : warranty,
                  style: const TextStyle(fontSize: 13, height: 1.55, color: Color(0xFF354456))),
              ),
              if (isAdmin) ...[
                const SizedBox(height: 14),
                OutlinedButton.icon(onPressed: () async {
                  await _editVariantPrice(p, null);
                  if (!mounted) return;
                  Navigator.pop(ctx);
                  _showPhoneDetails(p);
                }, icon: const Icon(Icons.add), label: const Text('Add RAM/ROM Variant')),
                OutlinedButton.icon(onPressed: () async {
                  await _editVariantPrice(p, current);
                  if (!mounted) return;
                  Navigator.pop(ctx);
                  _showPhoneDetails(p);
                }, icon: const Icon(Icons.price_change), label: const Text('Edit Selected Variant Price')),
              ],
            ])),
            Container(padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
              decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE8EBEF)))),
              child: Row(children: [
                Expanded(child: FilledButton(onPressed: () => Navigator.pop(ctx),
                  child: const Text('Close'))),
              ])),
          ]),
        ));
      }),
    );
  }

  Widget _priceLine(String label, dynamic value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(children: [
      Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
      Text(value == null ? 'Price unavailable' : 'BDT ${value.toString()}',
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: blue)),
    ]),
  );

  Future<void> _editVariantPrice(Map<String, dynamic> phone, Map<String, dynamic>? old) async {
    final ram = TextEditingController(text: old?['ram_gb']?.toString() ?? '');
    final rom = TextEditingController(text: old?['storage_gb']?.toString() ?? '');
    final official = TextEditingController(text: old?['official_price_bdt']?.toString() ?? '');
    final unofficial = TextEditingController(text: old?['unofficial_price_bdt']?.toString() ?? '');
    final officialUrl = TextEditingController(text: old?['official_source_url']?.toString() ?? '');
    final unofficialUrl = TextEditingController(text: old?['unofficial_source_url']?.toString() ?? '');
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Set Price by RAM/ROM'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: ram, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'RAM (GB)')),
        TextField(controller: rom, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'ROM / Storage (GB)')),
        TextField(controller: official, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Official Price (BDT)')),
        TextField(controller: unofficial, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Unofficial Price (BDT)')),
        TextField(controller: officialUrl, decoration: const InputDecoration(labelText: 'Official Price Source URL')),
        TextField(controller: unofficialUrl, decoration: const InputDecoration(labelText: 'Unofficial Price Source URL')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
      ],
    ));
    if (ok == true) {
      try {
        final r = int.parse(ram.text.trim());
        final s = int.parse(rom.text.trim());
        await db.from('phone_variant_prices').upsert({
          'phone_id': phone['id'], 'ram_gb': r, 'storage_gb': s,
          'official_price_bdt': official.text.trim().isEmpty ? null : num.parse(official.text.trim()),
          'unofficial_price_bdt': unofficial.text.trim().isEmpty ? null : num.parse(unofficial.text.trim()),
          'official_source_url': officialUrl.text.trim().isEmpty ? null : officialUrl.text.trim(),
          'unofficial_source_url': unofficialUrl.text.trim().isEmpty ? null : unofficialUrl.text.trim(),
          'official_checked_at': official.text.trim().isEmpty ? null : DateTime.now().toUtc().toIso8601String(),
          'unofficial_checked_at': unofficial.text.trim().isEmpty ? null : DateTime.now().toUtc().toIso8601String(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        }, onConflict: 'phone_id,ram_gb,storage_gb');
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Variant price saved.')));
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save price: $e')));
      }
    }
    ram.dispose(); rom.dispose(); official.dispose(); unofficial.dispose();
    officialUrl.dispose(); unofficialUrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final columns = width >= 900 ? 4 : width >= 600 ? 3 : 2;
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6F8),
      floatingActionButton: _isAdmin
        ? FloatingActionButton.extended(onPressed: _addCatalogPhone, icon: const Icon(Icons.add), label: const Text('Add New Phone'))
        : null,
      appBar: AppBar(
        backgroundColor: Colors.white, elevation: 0, scrolledUnderElevation: 0,
        title: const Text('Smartphone Catalog', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF14243A))),
        actions: [
          if (_isAdmin) ...[
            IconButton(tooltip: 'Backup Catalogs', onPressed: _exportingBackup ? null : _exportCatalogBackup,
              icon: _exportingBackup ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.backup_outlined)),
            IconButton(tooltip: 'Store Rights-Verified Images', onPressed: _migratingImages ? null : _migratePhoneImages,
              icon: _migratingImages ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.cloud_upload_outlined)),
            IconButton(tooltip: 'Admin logout', onPressed: () async {
              await db.auth.signOut();
              appAdminSession = false;
              if (mounted) setState(() => _isAdmin = false);
            }, icon: const Icon(Icons.logout_rounded)),
          ],
          IconButton(onPressed: loadPhones, icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: RefreshIndicator(onRefresh: loadPhones, child: CustomScrollView(slivers: [
        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                begin: Alignment.topLeft, end: Alignment.bottomRight,
                colors: [Color(0xFF173B72), Color(0xFF287FC2), Color(0xFF35B7C8)],
              ),
              boxShadow: [BoxShadow(color: Color(0x33277FB8), blurRadius: 16, offset: Offset(0, 7))],
            ),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('EXPLORE THE LATEST TECH', style: TextStyle(color: Color(0xFFBCEBFF), fontSize: 10, letterSpacing: 1.2, fontWeight: FontWeight.w900)),
                const SizedBox(height: 7),
                const Text('Find your\nperfect smartphone', style: TextStyle(color: Colors.white, fontSize: 21, height: 1.12, fontWeight: FontWeight.w900)),
                const SizedBox(height: 7),
                Text('Compare models and discover details', style: TextStyle(color: Colors.white.withValues(alpha: .86), fontSize: 11)),
              ])),
              const Icon(Icons.phone_iphone_rounded, size: 76, color: Color(0x66FFFFFF)),
            ]),
          ),
        )),
        SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(onChanged: (v) => setState(() => search = v),
            decoration: InputDecoration(hintText: 'Search by brand or model', prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF287FC2)),
              filled: true, fillColor: Colors.white, contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none))),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: brand,
            decoration: InputDecoration(labelText: 'Filter by Brand', labelStyle: const TextStyle(color: Color(0xFF287FC2), fontWeight: FontWeight.w700), filled: true, fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
            items: [const DropdownMenuItem<String>(value: null, child: Text('All Brands')),
              ...brands.map((b) => DropdownMenuItem<String>(value: b, child: Text(b)))],
            onChanged: (v) => setState(() => brand = v),
          ),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('ALL SMARTPHONES', style: TextStyle(fontSize: 12, letterSpacing: .8, fontWeight: FontWeight.w900, color: Color(0xFF26374A))),
            Text('${filtered.length} models', style: const TextStyle(fontSize: 11, color: Color(0xFF7B8794))),
          ]),
          const SizedBox(height: 4),
          Text('Release period: Dec 2024 – Dec 2026', style: TextStyle(fontSize: 11, color: Colors.blueGrey.shade400)),
        ]))),
        if (loading) const SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator())),
        if (!loading && error != null) SliverFillRemaining(hasScrollBody: false, child: Center(child: Padding(padding: const EdgeInsets.all(18), child: Text('Catalog failed to load: $error')))),
        if (!loading && error == null && filtered.isEmpty) const SliverFillRemaining(hasScrollBody: false, child: Center(child: Text('No matching phones found.'))),
        if (!loading && error == null && filtered.isNotEmpty)
          SliverPadding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 24), sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: columns, crossAxisSpacing: 9, mainAxisSpacing: 9, mainAxisExtent: 228),
            delegate: SliverChildBuilderDelegate((context, index) {
              final p = filtered[index];
              final image = p['image_url']?.toString() ?? '';
              return InkWell(
                onTap: () => _showPhoneDetails(p),
                borderRadius: BorderRadius.circular(13),
                child: Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17), border: Border.all(color: const Color(0xFFDDEAF5)), boxShadow: const [BoxShadow(color: Color(0x0D173B72), blurRadius: 10, offset: Offset(0, 3))]),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: Stack(children: [
                      Positioned.fill(child: Padding(padding: const EdgeInsets.all(12), child: image.isEmpty
                        ? const Center(child: Icon(Icons.phone_android_rounded, size: 54, color: Color(0xFFB5C0CA)))
                        : Image.network(image, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.phone_android_rounded, size: 54, color: Color(0xFFB5C0CA)))))),
                      if (_isAdmin) Positioned(right: 5, top: 5, child: IconButton(
                        tooltip: 'Edit phone', visualDensity: VisualDensity.compact, icon: const Icon(Icons.edit_outlined, size: 18, color: Color(0xFF1769AA)),
                        onPressed: () => _editCatalogPhone(p))),
                    ])),
                    Padding(padding: const EdgeInsets.fromLTRB(10, 2, 10, 10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${p['brand'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9, color: Color(0xFF8995A1), fontWeight: FontWeight.w700)),
                      const SizedBox(height: 3),
                      Text('${p['model'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, height: 1.2, fontWeight: FontWeight.w800, color: Color(0xFF243447))),
                      const SizedBox(height: 5),
                      Text('Released: ${p['released_date'] ?? 'N/A'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9, color: Color(0xFF8995A1))),
                    ])),
                  ]),
                ),
              );
            }, childCount: filtered.length),
          )),
      ])),
    );
  }

}
