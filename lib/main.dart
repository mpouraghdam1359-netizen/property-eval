import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const PropertyEvalApp());

class PropertyEvalApp extends StatelessWidget {
  const PropertyEvalApp({super.key});

  @override
  Widget build(BuildContext context) {
    const primary = Color(0xFF245B78);
    return MaterialApp(
      title: 'ارزیابی ملک',
      debugShowCheckedModeBanner: false,
      locale: const Locale('fa'),
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: primary),
        scaffoldBackgroundColor: const Color(0xFFF4F6F8),
        appBarTheme: const AppBarTheme(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          centerTitle: true,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFDCE3E8)),
          ),
        ),
      ),
      home: const ActivationGate(),
    );
  }
}

// ---------------------------------------------------------------------------
// بخش قفل آفلاین و اعتبارسنجی با کلیدساز (HMAC-SHA256)
// ---------------------------------------------------------------------------

class ActivationGate extends StatefulWidget {
  const ActivationGate({super.key});

  @override
  State<ActivationGate> createState() => _ActivationGateState();
}

class _ActivationGateState extends State<ActivationGate> {
  bool _isLoading = true;
  bool _isActivated = false;
  String _deviceId = '';
  final TextEditingController _keyController = TextEditingController();
  String? _errorMessage;

  static const String _secretKey = 'SATTCO_PROPERTY_EVAL_SECRET_KEY_2026';

  @override
  void initState() {
    super.initState();
    _checkStatus();
  }

  Future<void> _checkStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final activated = prefs.getBool('app_is_activated') ?? false;
    String? devId = prefs.getString('app_device_id');

    if (devId == null || devId.isEmpty) {
      final rand = Random.secure();
      final bytes = List<int>.generate(8, (_) => rand.nextInt(256));
      devId = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join().toUpperCase();
      await prefs.setString('app_device_id', devId);
    }

    setState(() {
      _isActivated = activated;
      _deviceId = devId!;
      _isLoading = false;
    });
  }

  // محاسبه کلید فعال‌سازی منطبق بر keygen.html
  String _generateExpectedKey(String deviceId) {
    final cleanId = deviceId.trim().toUpperCase();
    final hmacHex = _hmacSha256(utf8.encode(_secretKey), utf8.encode(cleanId));
    final sub = hmacHex.substring(0, 8).toUpperCase();
    return 'ACT-${sub.substring(0, 4)}-${sub.substring(4, 8)}';
  }

  // پیاده‌سازی داخلی و خالص SHA-256 و HMAC بدون نیاز به پکیج جانبی
  String _hmacSha256(List<int> key, List<int> message) {
    List<int> k = List<int>.from(key);
    if (k.length > 64) {
      k = _sha256(k);
    }
    if (k.length < 64) {
      k.addAll(List<int>.filled(64 - k.length, 0));
    }
    final oKeyPad = List<int>.generate(64, (i) => k[i] ^ 0x5c);
    final iKeyPad = List<int>.generate(64, (i) => k[i] ^ 0x36);
    final inner = _sha256([...iKeyPad, ...message]);
    final outer = _sha256([...oKeyPad, ...inner]);
    return outer.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  List<int> _sha256(List<int> data) {
    const k = <int>[
      0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
      0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
      0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
      0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
      0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
      0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
      0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
      0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
    ];

    int rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & 0xFFFFFFFF;

    final bitLen = data.length * 8;
    final padded = List<int>.from(data)..add(0x80);
    while ((padded.length % 64) != 56) {
      padded.add(0);
    }
    for (int i = 7; i >= 0; i--) {
      padded.add((bitLen >> (i * 8)) & 0xFF);
    }

    int h0 = 0x6a09e667, h1 = 0xbb67ae85, h2 = 0x3c6ef372, h3 = 0xa54ff53a;
    int h4 = 0x510e527f, h5 = 0x9b05688c, h6 = 0x1f83d9ab, h7 = 0x5be0cd19;

    for (int i = 0; i < padded.length; i += 64) {
      final w = List<int>.filled(64, 0);
      for (int t = 0; t < 16; t++) {
        w[t] = (padded[i + t * 4] << 24) |
               (padded[i + t * 4 + 1] << 16) |
               (padded[i + t * 4 + 2] << 8) |
               (padded[i + t * 4 + 3]);
      }
      for (int t = 16; t < 64; t++) {
        final s0 = rotr(w[t - 15], 7) ^ rotr(w[t - 15], 18) ^ (w[t - 15] >> 3);
        final s1 = rotr(w[t - 2], 17) ^ rotr(w[t - 2], 19) ^ (w[t - 2] >> 10);
        w[t] = (w[t - 16] + s0 + w[t - 7] + s1) & 0xFFFFFFFF;
      }

      int a = h0, b = h1, c = h2, d = h3, e = h4, f = h5, g = h6, h = h7;

      for (int t = 0; t < 64; t++) {
        final s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
        final ch = (e & f) ^ ((~e) & g);
        final temp1 = (h + s1 + ch + k[t] + w[t]) & 0xFFFFFFFF;
        final s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (s0 + maj) & 0xFFFFFFFF;

        h = g; g = f; f = e; e = (d + temp1) & 0xFFFFFFFF;
        d = c; c = b; b = a; a = (temp1 + temp2) & 0xFFFFFFFF;
      }

      h0 = (h0 + a) & 0xFFFFFFFF;
      h1 = (h1 + b) & 0xFFFFFFFF;
      h2 = (h2 + c) & 0xFFFFFFFF;
      h3 = (h3 + d) & 0xFFFFFFFF;
      h4 = (h4 + e) & 0xFFFFFFFF;
      h5 = (h5 + f) & 0xFFFFFFFF;
      h6 = (h6 + g) & 0xFFFFFFFF;
      h7 = (h7 + h) & 0xFFFFFFFF;
    }

    final out = <int>[];
    for (final val in [h0, h1, h2, h3, h4, h5, h6, h7]) {
      out.addAll([
        (val >> 24) & 0xFF,
        (val >> 16) & 0xFF,
        (val >> 8) & 0xFF,
        val & 0xFF,
      ]);
    }
    return out;
  }

  Future<void> _verifyAndActivate() async {
    final entered = _keyController.text.trim().toUpperCase();
    final expected = _generateExpectedKey(_deviceId);

    if (entered == expected) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('app_is_activated', true);
      setState(() {
        _isActivated = true;
      });
    } else {
      setState(() {
        _errorMessage = 'کد فعال‌سازی نامعتبر است. لطفاً دقت فرمایید.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_isActivated) {
      return const MainScreen();
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Card(
              elevation: 4,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      'assets/images/app_logo.webp',
                      width: 90,
                      height: 90,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.lock_person_rounded,
                        size: 72,
                        color: Color(0xFF245B78),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'فعال‌سازی نرم‌افزار ارزیابی ملک',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'برای استفاده، شناسه دستگاه زیر را برای مدیر ارسال فرمایید و کد فعال‌سازی دریافتی را وارد کنید:',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Colors.black87),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F4F8),
                        borderRadius: BorderRadius.circular(8),
                        // درست:
                        border: Border.all(color: Colors.blueGrey.shade200),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          SelectableText(
                            _deviceId,
                            style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5),
                          ),
                          IconButton(
                            icon: const Icon(Icons.copy, size: 20),
                            tooltip: 'کپی شناسه دستگاه',
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: _deviceId));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('شناسه دستگاه کپی شد')),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _keyController,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: 'کد فعال‌سازی (مثال: ACT-XXXX-XXXX)',
                        errorText: _errorMessage,
                        prefixIcon: const Icon(Icons.key),
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF245B78),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: _verifyAndActivate,
                        icon: const Icon(Icons.check_circle_outline),
                        label: const Text('تأیید و ورود به برنامه', style: TextStyle(fontSize: 15)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// بخش‌های دست‌نخورده برنامه (محاسبات، کسورات و پروفایل)
// ---------------------------------------------------------------------------

class DeductionItem {
  final String id;
  String label;
  double percent;
  bool isActive;

  DeductionItem({
    required this.id,
    required this.label,
    required this.percent,
    this.isActive = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'percent': percent,
        'isActive': isActive,
      };

  factory DeductionItem.fromJson(Map<String, dynamic> json) => DeductionItem(
        id: json['id'] as String,
        label: json['label'] as String,
        percent: (json['percent'] as num).toDouble(),
        isActive: json['isActive'] as bool? ?? true,
      );

  DeductionItem copy() => DeductionItem(
        id: id,
        label: label,
        percent: percent,
        isActive: isActive,
      );
}

class AppProfile {
  String expertName;
  String expertPhone;
  String address;
  String? logoPath;

  AppProfile({
    this.expertName = '',
    this.expertPhone = '',
    this.address = '',
    this.logoPath,
  });

  Map<String, dynamic> toJson() => {
        'expertName': expertName,
        'expertPhone': expertPhone,
        'address': address,
        'logoPath': logoPath,
      };

  factory AppProfile.fromJson(Map<String, dynamic> json) => AppProfile(
        expertName: json['expertName'] as String? ?? '',
        expertPhone: json['expertPhone'] as String? ?? '',
        address: json['address'] as String? ?? '',
        logoPath: json['logoPath'] as String?,
      );
}

class StorageHelper {
  static const _deductionsKey = 'deduction_items_v1';
  static const _profileKey = 'app_profile_v1';

  static List<DeductionItem> defaultDeductions() => [
        DeductionItem(id: 'mosque', label: 'مجاورت مسجد', percent: 10),
        DeductionItem(id: 'school', label: 'مجاورت مدرسه', percent: 10),
        DeductionItem(id: 'no_patio', label: 'عدم داشتن پاسیو یا حیاط خلوت', percent: 5),
        DeductionItem(id: 'dead_end_no_car', label: 'بن بست فاقد ماشین رو', percent: 10),
        DeductionItem(id: 'alley_2m', label: 'کوچه دو متری', percent: 6),
        DeductionItem(id: 'alley_4m', label: 'کوچه چهار متری', percent: 4),
        DeductionItem(id: 'alley_6m', label: 'کوچه شش متری', percent: 2),
        DeductionItem(id: 'custom_1', label: 'مورد سفارشی ۱', percent: 0, isActive: false),
        DeductionItem(id: 'custom_2', label: 'مورد سفارشی ۲', percent: 0, isActive: false),
        DeductionItem(id: 'custom_3', label: 'مورد سفارشی ۳', percent: 0, isActive: false),
        DeductionItem(id: 'custom_4', label: 'مورد سفارشی ۴', percent: 0, isActive: false),
        DeductionItem(id: 'custom_5', label: 'مورد سفارشی ۵', percent: 0, isActive: false),
        DeductionItem(id: 'custom_6', label: 'مورد سفارشی ۶', percent: 0, isActive: false),
      ];

  static Future<List<DeductionItem>> loadDeductions() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_deductionsKey);
    if (raw == null) return defaultDeductions();
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list.map((e) => DeductionItem.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return defaultDeductions();
    }
  }

  static Future<void> saveDeductions(List<DeductionItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_deductionsKey, jsonEncode(items.map((e) => e.toJson()).toList()));
  }

  static Future<AppProfile> loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_profileKey);
    if (raw == null) return AppProfile();
    try {
      return AppProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return AppProfile();
    }
  }

  static Future<void> saveProfile(AppProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_profileKey, jsonEncode(profile.toJson()));
  }
}

String normalizeDigits(String input) {
  const fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
  const ar = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  var res = input;
  for (int i = 0; i < 10; i++) {
    res = res.replaceAll(fa[i], '$i').replaceAll(ar[i], '$i');
  }
  return res.replaceAll(',', '').replaceAll('٬', '').trim();
}

double parseNumber(String input) {
  final clean = normalizeDigits(input);
  return double.tryParse(clean) ?? 0.0;
}

String money(num value) {
  final parts = value.toStringAsFixed(0);
  final reg = RegExp(r'\B(?=(\d{3})+(?!\d))');
  return parts.replaceAll(reg, '٬');
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: IndexedStack(
          index: _tab,
          children: const [
            CalculationScreen(),
            ProfileScreen(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.calculate_outlined), selectedIcon: Icon(Icons.calculate), label: 'محاسبه'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'پروفایل'),
          ],
        ),
      ),
    );
  }
}

class CalculationScreen extends StatefulWidget {
  const CalculationScreen({super.key});

  @override
  State<CalculationScreen> createState() => _CalculationScreenState();
}

class _CalculationScreenState extends State<CalculationScreen> {
  final _basePriceCtrl = TextEditingController();
  final _areaCtrl = TextEditingController();
  final _manualPercentCtrl = TextEditingController();

  List<DeductionItem> _items = [];
  final Set<String> _selectedItemIds = {};
  bool _includeManual = false;

  double _basePrice = 0;
  double _area = 0;
  double _rawTotal = 0;
  double _totalDeductionPercent = 0;
  double _deductionAmount = 0;
  double _finalTotal = 0;
  String _report = '';

  late final Future<AppProfile> _profileFuture;
  AppProfile? _profile;

  @override
  void initState() {
    super.initState();
    _profileFuture = StorageHelper.loadProfile();
    _loadDeductions();
  }

  Future<void> _loadDeductions() async {
    final list = await StorageHelper.loadDeductions();
    if (mounted) setState(() => _items = list);
  }

  void _recalc() {
    _basePrice = parseNumber(_basePriceCtrl.text);
    _area = parseNumber(_areaCtrl.text);
    _rawTotal = _basePrice * _area;

    double pct = 0;
    for (final item in _items) {
      if (item.isActive && _selectedItemIds.contains(item.id)) {
        pct += item.percent;
      }
    }
    if (_includeManual) {
      pct += parseNumber(_manualPercentCtrl.text);
    }
    _totalDeductionPercent = pct;
    _deductionAmount = (_rawTotal * _totalDeductionPercent) / 100.0;
    _finalTotal = _rawTotal - _deductionAmount;

    _generateReport();
    setState(() {});
  }

  void _generateReport() {
    if (_rawTotal <= 0) {
      _report = '';
      return;
    }
    final sb = StringBuffer();
    sb.writeln('گزارش برآورد ارزش کارشناسی ملک');
    sb.writeln('----------------------------------');
    sb.writeln('قیمت پایه هر مترمربع: ${money(_basePrice)} تومان');
    sb.writeln('متراژ: $_area مترمربع');
    sb.writeln('ارزش اولیه (بدون کسورات): ${money(_rawTotal)} تومان');
    sb.writeln('----------------------------------');
    sb.writeln('کسورات اعمال‌شده:');

    bool hadAny = false;
    for (final item in _items) {
      if (item.isActive && _selectedItemIds.contains(item.id)) {
        sb.writeln(' • ${item.label}: ${item.percent}%');
        hadAny = true;
      }
    }
    if (_includeManual && parseNumber(_manualPercentCtrl.text) > 0) {
      sb.writeln(' • کسر دستی: ${parseNumber(_manualPercentCtrl.text)}%');
      hadAny = true;
    }
    if (!hadAny) {
      sb.writeln(' • بدون کسر');
    }

    sb.writeln('مجموع درصد کسورات: $_totalDeductionPercent%');
    sb.writeln('مبلغ کسورات: ${money(_deductionAmount)} تومان');
    sb.writeln('----------------------------------');
    sb.writeln('ارزش نهایی برآوردی: ${money(_finalTotal)} تومان');

    if (_profileName().isNotEmpty) sb.writeln('کارشناس: ${_profileName()}');
    if (_profilePhone().isNotEmpty) sb.writeln('تماس: ${_profilePhone()}');
    if (_profileAddress().isNotEmpty) sb.writeln('آدرس: ${_profileAddress()}');

    _report = sb.toString();
  }

  String _profileName() => _profile?.expertName ?? '';
  String _profilePhone() => _profile?.expertPhone ?? '';
  String _profileAddress() => _profile?.address ?? '';

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppProfile>(
      future: _profileFuture,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          _profile = snapshot.data;
        }
        return Scaffold(
          appBar: AppBar(
            title: const Text('ارزیابی ملک'),
            actions: [
              IconButton(
                icon: const Icon(Icons.settings),
                tooltip: 'مدیریت کسورات',
                onPressed: () async {
                  await showDialog(
                    context: context,
                    builder: (_) => DeductionEditorDialog(
                      items: _items,
                      onSaved: (updated) {
                        setState(() => _items = updated);
                        StorageHelper.saveDeductions(updated);
                        _recalc();
                      },
                    ),
                  );
                },
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextField(
                controller: _basePriceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'قیمت پایه هر مترمربع (تومان)', prefixIcon: Icon(Icons.attach_money)),
                onChanged: (_) => _recalc(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _areaCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'متراژ (مترمربع)', prefixIcon: Icon(Icons.square_foot)),
                onChanged: (_) => _recalc(),
              ),
              const SizedBox(height: 16),
              const Text('کسورات پیش‌فرض:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              ..._items.where((e) => e.isActive).map(
                    (it) => CheckboxListTile(
                      dense: true,
                      title: Text('${it.label} (${it.percent}%)'),
                      value: _selectedItemIds.contains(it.id),
                      onChanged: (val) {
                        setState(() {
                          if (val == true) {
                            _selectedItemIds.add(it.id);
                          } else {
                            _selectedItemIds.remove(it.id);
                          }
                        });
                        _recalc();
                      },
                    ),
                  ),
              CheckboxListTile(
                dense: true,
                title: const Text('کسر دستی درصد دلخواه'),
                value: _includeManual,
                onChanged: (val) {
                  setState(() => _includeManual = val ?? false);
                  _recalc();
                },
              ),
              if (_includeManual)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: TextField(
                    controller: _manualPercentCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'درصد کسر دستی', prefixIcon: Icon(Icons.percent)),
                    onChanged: (_) => _recalc(),
                  ),
                ),
              const SizedBox(height: 16),
              Card(
                color: const Color(0xFFE8F1F5),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text('ارزش نهایی برآوردی:', style: TextStyle(color: Colors.blueGrey.shade800)),
                      const SizedBox(height: 4),
                      Text('${money(_finalTotal)} تومان', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF245B78))),
                      if (_totalDeductionPercent > 0)
                        Text('مجموع کسورات: $_totalDeductionPercent% (${money(_deductionAmount)} تومان)', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                    ],
                  ),
                ),
              ),
              if (_report.isNotEmpty) ...[
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SelectableText(_report, style: const TextStyle(height: 1.6, fontSize: 13)),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.copy),
                              tooltip: 'کپی گزارش',
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: _report));
                                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('گزارش کپی شد')));
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.share),
                              tooltip: 'اشتراک‌گذاری',
                              onPressed: () => Share.share(_report),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  String? _logoPath;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final p = await StorageHelper.loadProfile();
    _nameCtrl.text = p.expertName;
    _phoneCtrl.text = p.expertPhone;
    _addressCtrl.text = p.address;
    setState(() => _logoPath = p.logoPath);
  }

  Future<void> _saveProfile() async {
    final p = AppProfile(
      expertName: _nameCtrl.text.trim(),
      expertPhone: _phoneCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      logoPath: _logoPath,
    );
    await StorageHelper.saveProfile(p);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اطلاعات ذخیره شد')));
    }
  }

  Future<void> _pickLogo() async {
    final picker = ImagePicker();
    final xfile = await picker.pickImage(source: ImageSource.gallery);
    if (xfile == null) return;

    final appDir = await getApplicationDocumentsDirectory();
    final savedPath = '${appDir.path}/expert_logo_${DateTime.now().millisecondsSinceEpoch}.png';
    await File(xfile.path).copy(savedPath);

    setState(() => _logoPath = savedPath);
    await _saveProfile();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('پروفایل کارشناس')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: Stack(
              children: [
                CircleAvatar(
                  radius: 48,
                  backgroundColor: const Color(0xFFDCE3E8),
                  backgroundImage: _logoPath != null ? FileImage(File(_logoPath!)) : null,
                  child: _logoPath == null ? const Icon(Icons.person, size: 48, color: Color(0xFF245B78)) : null,
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: CircleAvatar(
                    radius: 16,
                    backgroundColor: const Color(0xFF245B78),
                    child: IconButton(
                      icon: const Icon(Icons.camera_alt, size: 16, color: Colors.white),
                      onPressed: _pickLogo,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'نام کارشناس / دفتر')),
          const SizedBox(height: 12),
          TextField(controller: _phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'شماره تماس')),
          const SizedBox(height: 12),
          TextField(controller: _addressCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'آدرس دفتر')),
          const SizedBox(height: 20),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF245B78),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _saveProfile,
            child: const Text('ذخیره تغییرات'),
          ),
        ],
      ),
    );
  }
}

class DeductionEditorDialog extends StatefulWidget {
  final List<DeductionItem> items;
  final ValueChanged<List<DeductionItem>> onSaved;

  const DeductionEditorDialog({
    super.key,
    required this.items,
    required this.onSaved,
  });

  @override
  State<DeductionEditorDialog> createState() => _DeductionEditorDialogState();
}

class _DeductionEditorDialogState extends State<DeductionEditorDialog> {
  late List<DeductionItem> _local;

  @override
  void initState() {
    super.initState();
    _local = widget.items.map((e) => e.copy()).toList();
  }

  void _editItem(DeductionItem item) {
    final titleCtrl = TextEditingController(text: item.label);
    final pctCtrl = TextEditingController(text: item.percent.toString());

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('ویرایش کسورات'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'عنوان')),
            const SizedBox(height: 8),
            TextField(controller: pctCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'درصد')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('انصراف')),
          ElevatedButton(
            onPressed: () {
              setState(() {
                item.label = titleCtrl.text.trim();
                item.percent = parseNumber(pctCtrl.text);
              });
              Navigator.pop(context);
            },
            child: const Text('ثبت'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('مدیریت آیتم‌های کسورات'),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: _local.length,
          itemBuilder: (context, idx) {
            final it = _local[idx];
            return CheckboxListTile(
              dense: true,
              value: it.isActive,
              title: Text(it.label),
              subtitle: Text('${it.percent}%'),
              secondary: IconButton(icon: const Icon(Icons.edit, size: 20), onPressed: () => _editItem(it)),
              onChanged: (val) => setState(() => it.isActive = val ?? false),
            );
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('انصراف')),
        ElevatedButton(
          onPressed: () {
            widget.onSaved(_local);
            Navigator.pop(context);
          },
          child: const Text('ذخیره'),
        ),
      ],
    );
  }
}
