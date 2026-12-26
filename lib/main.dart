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
  List<Map<String,dynamic>> catalogPreview = [];
  bool loading = true;
  String search = '';
  @override void initState() { super.initState(); load(); }
  Future<void> load() async {
    setState(() => loading = true);
    try {
      final rows = await db.from('products').select().eq('is_active', true).order('created_at', ascending: false);
      var preview = <Map<String,dynamic>>[];
      if (rows.isEmpty) {
        final catalogRows = await db.from('phone_catalog_repair_staging_20261226')
            .select('brand,model,image_url,released_date')
            .not('image_url', 'is', null)
            .neq('image_url', '')
            .order('released_date', ascending: false)
            .limit(12);
        preview = List<Map<String,dynamic>>.from(catalogRows);
      }
      if (mounted) setState(() {
        products = List<Map<String,dynamic>>.from(rows);
        catalogPreview = preview;
        loading = false;
      });
    } catch (_) { if (mounted) setState(() => loading = false); }
  }
  void msg(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  List<Map<String,dynamic>> get filtered => products.where((p) => '${p['brand'] ?? ''} ${p['model'] ?? ''}'.toLowerCase().contains(search.toLowerCase())).toList();
  List<Map<String,dynamic>> get filteredCatalogPreview => catalogPreview.where((p) => '${p['brand'] ?? ''} ${p['model'] ?? ''}'.toLowerCase().contains(search.toLowerCase())).toList();
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      backgroundColor: Colors.white,
      title: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('HASAN TECHNOLOGY', style: TextStyle(fontWeight: FontWeight.w900, color: blue)),
        Text('আপনার বিশ্বস্ত মোবাইল শপ', style: TextStyle(fontSize: 11)),
      ]),
      actions: [
        IconButton(tooltip: 'সব ফোনের ক্যাটালগ', icon: const Icon(Icons.phone_android), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CatalogPage()))),
        IconButton(tooltip: 'Admin login', icon: const Icon(Icons.admin_panel_settings_outlined), onPressed: adminLogin),
        IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh), onPressed: load),
      ],
    ),
    body: RefreshIndicator(onRefresh: load, child: ListView(padding: const EdgeInsets.all(16), children: [
      TextField(onChanged: (v) => setState(() => search = v), decoration: InputDecoration(hintText: 'মোবাইলের নাম লিখে খুঁজুন', prefixIcon: const Icon(Icons.search), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none))),
      const SizedBox(height: 16),
      Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: const LinearGradient(colors: [Color(0xFFDDEEFF), Color(0xFFF0F7FF)])), child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Find Your Next Phone', style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold, color: blue)),
        SizedBox(height: 5), Text('সেরা স্মার্টফোন, সেরা দামে।'),
      ])),
      const SizedBox(height: 18),
      const Text('মোবাইল ক্যাটালগ', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      if (loading) const Center(child: Padding(padding: EdgeInsets.all(35), child: CircularProgressIndicator())),
      if (!loading && filtered.isEmpty && filteredCatalogPreview.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('এখনো কোনো মোবাইল যোগ করা হয়নি।'))),
      if (!loading && filtered.isEmpty && filteredCatalogPreview.isNotEmpty) ...[
        const Padding(padding: EdgeInsets.only(top: 8, bottom: 6), child: Text('ছবিসহ সাম্প্রতিক ফোন', style: TextStyle(fontWeight: FontWeight.bold))),
        ...filteredCatalogPreview.map((p) => Card(color: Colors.white, child: ListTile(
          leading: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(
            p['image_url'].toString(), width: 54, height: 58, fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const Icon(Icons.phone_android),
          )),
          title: Text('${p['brand'] ?? ''} ${p['model'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text('মুক্তি: ${p['released_date'] ?? 'তথ্য নেই'} • পূর্ণ স্পেসিফিকেশন দেখুন'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CatalogPage())),
        ))),
      ],
      ...filtered.map((p) => Card(color: Colors.white, child: ListTile(
        leading: (p['image_urls'] is List && (p['image_urls'] as List).isNotEmpty)
          ? ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network((p['image_urls'] as List).first.toString(), width: 52, height: 52, fit: BoxFit.cover, errorBuilder: (_,__,___) => const Icon(Icons.phone_iphone)))
          : const CircleAvatar(child: Icon(Icons.phone_iphone)),
        title: Text('${p['brand'] ?? ''} ${p['model'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('৳ ${p['price'] ?? 0}  •  স্টক: ${p['stock_quantity'] ?? 0}'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => SafeArea(child: Padding(padding: const EdgeInsets.all(22), child: ListView(shrinkWrap: true, children: [
          Text('${p['brand'] ?? ''} ${p['model'] ?? ''}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8), Text('দাম: ৳ ${p['price'] ?? 0}'),
          Text('স্টক: ${p['stock_quantity'] ?? 0}'),
          if ((p['description'] ?? '').toString().isNotEmpty) Text(p['description'].toString()),
          if (p['specifications'] is Map) ...(p['specifications'] as Map).entries.map((e) => Text('${e.key}: ${e.value}')),
          const SizedBox(height: 12),
          const Text('অর্ডার ও পেমেন্ট সুবিধা পরবর্তী সংস্করণে যুক্ত হবে।'),
        ])))),
      ))),
    ])),
  );

  Future<void> adminLogin() async {
    final email = TextEditingController();
    final pass = TextEditingController();
    await showDialog(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Admin Login'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'ইমেইল')),
        TextField(controller: pass, obscureText: true, decoration: const InputDecoration(labelText: 'পাসওয়ার্ড')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বন্ধ')),
        FilledButton(onPressed: () async {
          try {
            final loginEmail = email.text.trim().toLowerCase();
            if (loginEmail.isEmpty || pass.text.isEmpty) { msg('ইমেইল ও পাসওয়ার্ড লিখুন।'); return; }
            await db.auth.signInWithPassword(email: loginEmail, password: pass.text);
            final allowed = await db.rpc('is_app_admin');
            if (allowed != true) { await db.auth.signOut(); appAdminSession = false; msg('এই ইমেইল অ্যাডমিন হিসেবে অনুমোদিত নয়।'); return; }
            appAdminSession = true;
            if (!mounted) return;
            Navigator.pop(ctx);
            Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminPage()));
          } on AuthException catch (e) { msg(e.message); }
          catch (_) { msg('লগইন করা যায়নি। ইমেইল ও পাসওয়ার্ড পরীক্ষা করুন।'); }
        }, child: const Text('লগইন')),
      ],
    ));
    email.dispose(); pass.dispose();
  }
}

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});
  @override State<AdminPage> createState() => _AdminPageState();
}
class _AdminPageState extends State<AdminPage> {
  List<Map<String,dynamic>> items = [];
  bool loading = true;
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
        title: const Text('অ্যাডমিন Gmail পরিচালনা'),
        content: SizedBox(width: double.maxFinite, child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'নতুন Gmail')),
          FilledButton(onPressed: () async {
            final value = email.text.trim().toLowerCase();
            if (!value.contains('@') || !value.contains('.')) { toast('সঠিক ইমেইল লিখুন।'); return; }
            try {
              await db.from('admin_users').upsert({'email': value, 'is_active': true}, onConflict: 'email');
              email.clear(); await reload(setLocal);
              toast('ইমেইল অনুমোদিত হয়েছে। আগে Authentication > Users-এ এই Gmail-এর অ্যাকাউন্ট তৈরি থাকতে হবে।');
            } catch (e) { toast('যোগ করা যায়নি: $e'); }
          }, child: const Text('ইমেইল যোগ করুন')),
          const Divider(),
          Flexible(child: ListView(shrinkWrap: true, children: admins.map((a) => ListTile(
            dense: true, title: Text(a['email'].toString()),
            subtitle: Text(a['is_active'] == true ? 'সক্রিয়' : 'নিষ্ক্রিয়'),
            trailing: IconButton(icon: Icon(a['is_active'] == true ? Icons.block : Icons.check_circle_outline),
              onPressed: () async {
                try { await db.from('admin_users').update({'is_active': !(a['is_active'] == true)}).eq('email', a['email']); await reload(setLocal); }
                catch (e) { toast('পরিবর্তন করা যায়নি: $e'); }
              }),
          )).toList())),
        ])),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বন্ধ'))],
      );
    }));
    email.dispose();
  }

  Future<void> refresh() async {
    try {
      final data = await db.from('products').select().order('created_at', ascending: false);
      if (mounted) setState(() { items = List<Map<String,dynamic>>.from(data); loading = false; });
    } catch (_) { if (mounted) setState(() => loading = false); }
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Admin Dashboard'), actions: [
      IconButton(tooltip: 'অ্যাডমিন Gmail পরিচালনা', onPressed: manageAdminEmails, icon: const Icon(Icons.manage_accounts)),
      IconButton(onPressed: () async { appAdminSession = false; await db.auth.signOut(); if (mounted) Navigator.pop(context); }, icon: const Icon(Icons.logout))
    ]),
    floatingActionButton: FloatingActionButton.extended(onPressed: addProduct, icon: const Icon(Icons.add), label: const Text('মোবাইল যোগ করুন')),
    body: loading ? const Center(child: CircularProgressIndicator()) : RefreshIndicator(onRefresh: refresh, child: ListView(padding: const EdgeInsets.all(14), children: [
      Text('মোট পণ্য: ${items.length}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      ...items.map((p) => Card(child: ListTile(
        title: Text('${p['brand'] ?? ''} ${p['model'] ?? ''}'),
        subtitle: Text('৳ ${p['price'] ?? 0} • স্টক ${p['stock_quantity'] ?? 0}'),
        trailing: IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: () => remove(p)),
      ))),
    ])),
  );
  Future<void> addProduct() async {
    final brand = TextEditingController(), model = TextEditingController(), price = TextEditingController(), stock = TextEditingController(), desc = TextEditingController(), image = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('নতুন মোবাইল যোগ করুন'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: brand, decoration: const InputDecoration(labelText: 'ব্র্যান্ড')),
        TextField(controller: model, decoration: const InputDecoration(labelText: 'মডেল')),
        TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'দাম (৳)')),
        TextField(controller: stock, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'স্টক')),
        TextField(controller: image, decoration: const InputDecoration(labelText: 'ছবির URL (ঐচ্ছিক)')),
        TextField(controller: desc, decoration: const InputDecoration(labelText: 'বিবরণ')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('বাতিল')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('সংরক্ষণ'))],
    ));
    if (ok == true) {
      try {
        await db.from('products').insert({
          'name': '${brand.text.trim()} ${model.text.trim()}'.trim(),
          'brand': brand.text.trim(), 'model': model.text.trim(),
          'price': num.tryParse(price.text) ?? 0,
          'stock_quantity': int.tryParse(stock.text) ?? 0,
          'description': desc.text.trim(),
          'image_urls': image.text.trim().isEmpty ? [] : [image.text.trim()],
          'specifications': <String,dynamic>{}, 'is_active': true,
        });
        toast('পণ্য যোগ হয়েছে।'); await refresh();
      } catch (e) { toast('পণ্য যোগ করা যায়নি: $e'); }
    }
    brand.dispose(); model.dispose(); price.dispose(); stock.dispose(); desc.dispose(); image.dispose();
  }
  Future<void> remove(Map<String,dynamic> p) async {
    try { await db.from('products').delete().eq('id', p['id']); toast('পণ্য মুছে ফেলা হয়েছে।'); await refresh(); }
    catch (e) { toast('মুছতে সমস্যা হয়েছে: $e'); }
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

  @override
  void initState() {
    super.initState();
    loadPhones();
  }

  Future<void> loadPhones() async {
    setState(() { loading = true; error = null; });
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
    final brand = TextEditingController(), model = TextEditingController();
    final date = TextEditingController(text: DateTime.now().toIso8601String().substring(0,10));
    final chipset = TextEditingController(), display = TextEditingController();
    final memory = TextEditingController(text: '8/128, 8/256');
    final source = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('ক্যাটালগে নতুন ফোন যোগ করুন'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: brand, decoration: const InputDecoration(labelText: 'ব্র্যান্ড')),
        TextField(controller: model, decoration: const InputDecoration(labelText: 'মডেল')),
        TextField(controller: date, decoration: const InputDecoration(labelText: 'মুক্তির তারিখ (YYYY-MM-DD)')),
        TextField(controller: chipset, decoration: const InputDecoration(labelText: 'চিপসেট')),
        TextField(controller: display, decoration: const InputDecoration(labelText: 'ডিসপ্লে')),
        TextField(controller: memory, decoration: const InputDecoration(labelText: 'RAM/ROM (যেমন 8/128,12/256)')),
        TextField(controller: source, decoration: const InputDecoration(labelText: 'তথ্যসূত্র URL')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('বাতিল')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('সংরক্ষণ')),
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
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ফোন ক্যাটালগে যোগ হয়েছে।')));
        await loadPhones();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ফোন যোগ করা যায়নি: $e')));
      }
    }
    brand.dispose(); model.dispose(); date.dispose(); chipset.dispose(); display.dispose(); memory.dispose(); source.dispose();
  }


  Future<void> _editCatalogPhone(Map<String, dynamic> phone) async {
    if (!appAdminSession) return;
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
        title: const Text('ফোনের তথ্য ও ছবি সম্পাদনা'),
        content: SizedBox(width: 440, child: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: brand, decoration: const InputDecoration(labelText: 'ব্র্যান্ড')),
            TextField(controller: model, decoration: const InputDecoration(labelText: 'মডেল')),
            TextField(controller: date, decoration: const InputDecoration(labelText: 'মুক্তির তারিখ (YYYY-MM-DD)')),
            TextField(controller: chipset, decoration: const InputDecoration(labelText: 'চিপসেট')),
            TextField(controller: display, decoration: const InputDecoration(labelText: 'ডিসপ্লে')),
            TextField(controller: camera, decoration: const InputDecoration(labelText: 'ক্যামেরা')),
            TextField(controller: battery, decoration: const InputDecoration(labelText: 'ব্যাটারি')),
            TextField(controller: imageUrl, decoration: const InputDecoration(labelText: 'ছবির URL (ঐচ্ছিক)')),
            Align(alignment: Alignment.centerLeft, child: TextButton.icon(
              onPressed: () async {
                final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 88, maxWidth: 1800);
                if (picked != null) setDialog(() => selectedImage = picked);
              },
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(selectedImage == null ? 'গ্যালারি থেকে নতুন ছবি বাছুন' : 'নতুন ছবি বাছাই হয়েছে'),
            )),
            TextField(controller: specs, minLines: 4, maxLines: 10,
              decoration: const InputDecoration(
                labelText: 'অতিরিক্ত স্পেসিফিকেশন (JSON)',
                hintText: '{"RAM":"8GB","ROM":"256GB"}',
                border: OutlineInputBorder(),
              )),
            const SizedBox(height: 6),
            const Text('ছবি আপলোডের আগে সেটি ব্যবহারের অধিকার আপনার আছে নিশ্চিত করুন।',
              style: TextStyle(fontSize: 11, color: Colors.grey)),
          ],
        ))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('বাতিল')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('পরিবর্তন সংরক্ষণ')),
        ],
      )),
    );
    if (ok == true) {
      try {
        if (brand.text.trim().isEmpty || model.text.trim().isEmpty) {
          throw Exception('ব্র্যান্ড ও মডেল খালি রাখা যাবে না।');
        }
        final decoded = jsonDecode(specs.text.trim().isEmpty ? '{}' : specs.text.trim());
        if (decoded is! Map) throw const FormatException('স্পেসিফিকেশন JSON অবজেক্ট হতে হবে');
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
          throw Exception('মুক্তির তারিখ দিতে হবে।');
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
          const SnackBar(content: Text('ফোনের তথ্য ও ছবি আপডেট হয়েছে।')));
        await loadPhones();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('আপডেট করা যায়নি: $e')));
      }
    }
    for (final c in [brand,model,date,chipset,display,camera,battery,imageUrl,specs]) { c.dispose(); }
  }

  Future<void> _exportCatalogBackup() async {
    if (!appAdminSession) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('শুধু অ্যাডমিন ব্যাকআপ নিতে পারবেন।')));
      return;
    }
    setState(() => _exportingBackup = true);
    try {
      final response = await db.functions.invoke('export-phone-catalog-backup', body: {});
      if (response.status != 200) {
        throw Exception(response.data?.toString() ?? 'ব্যাকআপ তৈরি হয়নি');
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
        text: 'মূল ক্যাটালগ: ${data['phone_catalog_rows']}টি • মেরামতের ক্যাটালগ: ${data['staging_rows']}টি',
      );
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('দুটি CSV ব্যাকআপ তৈরি হয়েছে। Share মেনু থেকে Downloads/Drive-এ সেভ করুন।')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ব্যাকআপ তৈরি করতে সমস্যা: $e')));
    } finally {
      if (mounted) setState(() => _exportingBackup = false);
    }
  }

  Future<void> _migratePhoneImages() async {
    if (!appAdminSession) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('শুধু অ্যাডমিন এই কাজটি করতে পারবেন।')));
      return;
    }
    setState(() => _migratingImages = true);
    var stored = 0, skipped = 0, failed = 0;
    try {
      for (var offset = 0; offset < 500; offset += 25) {
        final response = await db.functions.invoke(
          'migrate-phone-images',
          body: {'offset': offset, 'limit': 25},
        );
        if (response.status != 200) {
          throw Exception(response.data?.toString() ?? 'ছবি সংরক্ষণ ব্যর্থ');
        }
        final result = Map<String, dynamic>.from(response.data as Map);
        stored += (result['stored'] as num?)?.toInt() ?? 0;
        skipped += (result['skipped'] as num?)?.toInt() ?? 0;
        failed += (result['failed'] as num?)?.toInt() ?? 0;
        if (((result['returned'] as num?)?.toInt() ?? 0) < 25) break;
      }
      await loadPhones();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Supabase-এ সংরক্ষিত: $stored টি • অনুমোদিত নয়/বাদ: $skipped টি • ব্যর্থ: $failed টি')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ছবি সংরক্ষণে সমস্যা: $e')));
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
    await showModalBottomSheet(
      context: context, isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        Map<String, dynamic>? current;
        for (final v in variants) { if (v['id'].toString() == selected) { current = v; break; } }
        final isAdmin = appAdminSession;
        return SafeArea(child: Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: ListView(shrinkWrap: true, children: [
            if (p['image_url'] != null && p['image_url'].toString().trim().isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network(
                  p['image_url'].toString(),
                  width: double.infinity,
                  height: 220,
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, progress) => progress == null
                    ? child
                    : const SizedBox(height: 220, child: Center(child: CircularProgressIndicator())),
                  errorBuilder: (_, __, ___) => Container(
                    height: 120,
                    alignment: Alignment.center,
                    color: const Color(0xFFF1F4F8),
                    child: const Icon(Icons.phone_android, size: 54, color: Colors.grey),
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
            Text('${p['brand'] ?? ''} ${p['model'] ?? ''}',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (p['chipset'] != null) Text('চিপসেট: ${p['chipset']}'),
            if (p['display'] != null) Text('ডিসপ্লে: ${p['display']}'),
            if (p['camera'] != null) Text('ক্যামেরা: ${p['camera']}'),
            if (p['battery'] != null) Text('ব্যাটারি: ${p['battery']}'),
            const Divider(height: 24),
            const Text('RAM ও ROM ভ্যারিয়েন্ট অনুযায়ী বাংলাদেশি দাম',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            if (variants.isEmpty)
              const Padding(padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('এই মডেলের RAM/ROM অনুযায়ী দাম এখনো যোগ করা হয়নি।')),
            if (variants.isNotEmpty) ...[
              DropdownButtonFormField<String>(
                value: selected,
                decoration: const InputDecoration(labelText: 'RAM / ROM ভ্যারিয়েন্ট'),
                items: variants.map((v) => DropdownMenuItem<String>(
                  value: v['id'].toString(),
                  child: Text('${v['ram_gb']}GB RAM / ${v['storage_gb']}GB ROM'),
                )).toList(),
                onChanged: (v) => setSheet(() => selected = v),
              ),
              const SizedBox(height: 12),
              if (current != null) ...[
                _priceLine('অফিসিয়াল দাম', current['official_price_bdt']),
                _priceLine('আনঅফিসিয়াল দাম', current['unofficial_price_bdt']),
                if (current['official_checked_at'] != null)
                  Text('অফিসিয়াল দাম যাচাই: ${current['official_checked_at']}',
                    style: const TextStyle(fontSize: 11, color: Colors.grey)),
                if (current['unofficial_checked_at'] != null)
                  Text('আনঅফিসিয়াল দাম যাচাই: ${current['unofficial_checked_at']}',
                    style: const TextStyle(fontSize: 11, color: Colors.grey)),
                if ((current['official_source_url'] ?? '').toString().isNotEmpty)
                  SelectableText('অফিসিয়াল সূত্র: ${current['official_source_url']}'),
                if ((current['unofficial_source_url'] ?? '').toString().isNotEmpty)
                  SelectableText('আনঅফিসিয়াল সূত্র: ${current['unofficial_source_url']}'),
              ],
            ],
            if (isAdmin) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  await _editVariantPrice(p, null);
                  if (!mounted) return;
                  Navigator.pop(ctx);
                  _showPhoneDetails(p);
                },
                icon: const Icon(Icons.add),
                label: const Text('নতুন RAM/ROM ভ্যারিয়েন্ট যোগ করুন'),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () async {
                  await _editVariantPrice(p, current);
                  if (!mounted) return;
                  Navigator.pop(ctx);
                  _showPhoneDetails(p);
                },
                icon: const Icon(Icons.price_change),
                label: const Text('এই ভ্যারিয়েন্টের দাম যোগ / পরিবর্তন'),
              ),
            ],
            if (p['source_url'] != null) SelectableText('স্পেসিফিকেশনের সূত্র: ${p['source_url']}'),
            const SizedBox(height: 8),
            const Text('দাম দোকান ও স্টকভেদে বদলাতে পারে। কেনার আগে বিক্রেতার কাছে নিশ্চিত করুন।',
              style: TextStyle(fontSize: 12, color: Colors.grey)),
          ]),
        ));
      }),
    );
  }

  Widget _priceLine(String label, dynamic value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(children: [
      Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
      Text(value == null ? 'দাম পাওয়া যায়নি' : '৳ ${value.toString()}',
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
      title: const Text('RAM/ROM অনুযায়ী দাম সেট করুন'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: ram, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'RAM (GB)')),
        TextField(controller: rom, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'ROM / Storage (GB)')),
        TextField(controller: official, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'অফিসিয়াল দাম (৳)')),
        TextField(controller: unofficial, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'আনঅফিসিয়াল দাম (৳)')),
        TextField(controller: officialUrl, decoration: const InputDecoration(labelText: 'অফিসিয়াল দামের সূত্র URL')),
        TextField(controller: unofficialUrl, decoration: const InputDecoration(labelText: 'আনঅফিসিয়াল দামের সূত্র URL')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('বাতিল')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('সংরক্ষণ')),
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
          const SnackBar(content: Text('ভ্যারিয়েন্টের দাম সংরক্ষণ হয়েছে।')));
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('দাম সংরক্ষণ হয়নি: $e')));
      }
    }
    ram.dispose(); rom.dispose(); official.dispose(); unofficial.dispose();
    officialUrl.dispose(); unofficialUrl.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    floatingActionButton: appAdminSession
      ? FloatingActionButton.extended(onPressed: _addCatalogPhone, icon: const Icon(Icons.add), label: const Text('নতুন ফোন যোগ করুন'))
      : null,
    appBar: AppBar(
      title: const Text('বিশ্বের সব ব্র্যান্ডের ফোন'),
      actions: [
      if (appAdminSession) ...[
        IconButton(
          tooltip: 'মূল ও মেরামতের ক্যাটালগ CSV ব্যাকআপ',
          onPressed: _exportingBackup ? null : _exportCatalogBackup,
          icon: _exportingBackup
            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.backup_outlined),
        ),
        IconButton(
          tooltip: 'ব্যবহারের অনুমতি যাচাই করা ছবিগুলো Supabase-এ সংরক্ষণ',
          onPressed: _migratingImages ? null : _migratePhoneImages,
          icon: _migratingImages
            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.cloud_upload_outlined),
        ),
      ],
      IconButton(onPressed: loadPhones, icon: const Icon(Icons.refresh)),
    ],
    ),
    body: RefreshIndicator(
      onRefresh: loadPhones,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          TextField(
            onChanged: (v) => setState(() => search = v),
            decoration: const InputDecoration(
              hintText: 'ব্র্যান্ড বা মডেল খুঁজুন',
              prefixIcon: Icon(Icons.search),
              filled: true,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: brand,
            decoration: const InputDecoration(labelText: 'ব্র্যান্ড বাছাই', border: OutlineInputBorder()),
            items: [
              const DropdownMenuItem<String>(value: null, child: Text('সব ব্র্যান্ড')),
              ...brands.map((b) => DropdownMenuItem<String>(value: b, child: Text(b))),
            ],
            onChanged: (v) => setState(() => brand = v),
          ),
          const SizedBox(height: 12),
          Text('২৬ ডিসেম্বর ২০২৪ – ২৬ ডিসেম্বর ২০২৬ • মোট ${filtered.length}টি ফোন',
            style: const TextStyle(fontWeight: FontWeight.w600)),
          if (loading) const Padding(
            padding: EdgeInsets.all(30),
            child: Center(child: CircularProgressIndicator()),
          ),
          if (!loading && error != null)
            Padding(padding: const EdgeInsets.all(16), child: Text('ক্যাটালগ লোড হয়নি: $error')),
          if (!loading && error == null && filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('এই সময়ের ফোনের ডেটা এখনো যোগ করা হয়নি। ডেটা যোগ হলে এখানে সব ব্র্যান্ডের ফোন দেখা যাবে।')),
            ),
          ...filtered.map((p) => Card(
            color: Colors.white,
            child: ListTile(
              leading: p['image_url'] != null && p['image_url'].toString().isNotEmpty
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      p['image_url'].toString(),
                      width: 52, height: 58, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Icon(Icons.phone_android),
                    ),
                  )
                : const CircleAvatar(child: Icon(Icons.phone_android)),
              title: Text('${p['brand'] ?? ''} ${p['model'] ?? ''}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('মুক্তির তারিখ: ${p['released_date'] ?? 'তথ্য নেই'}'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (appAdminSession)
                  IconButton(
                    tooltip: 'ফোনের তথ্য/ছবি সম্পাদনা',
                    icon: const Icon(Icons.edit_outlined, color: blue),
                    onPressed: () => _editCatalogPhone(p),
                  ),
                const Icon(Icons.chevron_right),
              ]),
              onTap: () => _showPhoneDetails(p),
            ),
          )),
        ],
      ),
    ),
  );
}
