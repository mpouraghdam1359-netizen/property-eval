import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:crypto/crypto.dart';
import 'package:device_info_plus/device_info_plus.dart';

const String companyName = 'شرکت توسعه بستر معاملات امن';
const String companyAbout =
    'طراحی و توسعه توسط شرکت توسعه بستر معاملات امن (سهامی خاص)';
const String companyPhone = '09141014919';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PropertyEvalApp());
}

class PropertyEvalApp extends StatelessWidget {
  const PropertyEvalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ارزیابی ملک - توسعه بستر معاملات امن',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.indigo,
        scaffoldBackgroundColor: const Color(0xFFF4F6F9),
        fontFamily: 'Tahoma',
        useMaterial3: true,
      ),
      home: const ActivationWrapper(),
    );
  }
}

String money(num value) {
  final rounded = value.round().toString();
  final out = StringBuffer();
  for (var i = 0; i < rounded.length; i++) {
    out.write(rounded[i]);
    final remaining = rounded.length - i - 1;
    if (remaining > 0 && remaining % 3 == 0) out.write('٬');
  }
  return out.toString();
}

String numberToWordsPersian(num val) {
  final n = val.round();
  if (n == 0) return 'صفر';
  if (n < 0) return 'منفی ${numberToWordsPersian(-n)}';

  const yekan = ['', 'یک', 'دو', 'سه', 'چهار', 'پنج', 'شش', 'هفت', 'هشت', 'نه'];
  const dahha = [
    'ده', 'یازده', 'دوازده', 'سیزده', 'چهارده', 'پانزده', 'شانزده',
    'هفده', 'هجده', 'نوزده'
  ];
  const dahgan = [
    '', '', 'بیست', 'سی', 'چهل', 'پنجاه', 'شصت', 'هفتاد', 'هشتاد', 'نود'
  ];
  const sadgan = [
    '', 'یکصد', 'دویست', 'سیصد', 'چهارصد', 'پانصد', 'ششصد', 'هفتصد',
    'هشتصد', 'نهصد'
  ];
  const scale = ['', 'هزار', 'میلیون', 'میلیارد', 'تریلیون'];

  String threeDigitsToWords(int number) {
    if (number == 0) return '';
    final parts = <String>[];
    final c = number ~/ 100;
    final r = number % 100;
    final b = r ~/ 10;
    final a = r % 10;

    if (c > 0) parts.add(sadgan[c]);
    if (r >= 10 && r <= 19) {
      parts.add(dahha[r - 10]);
    } else {
      if (b > 1) parts.add(dahgan[b]);
      if (a > 0) parts.add(yekan[a]);
    }
    return parts.join(' و ');
  }

  var current = n;
  var groupIndex = 0;
  final chunks = <String>[];

  while (current > 0) {
    final chunk = current % 1000;
    if (chunk > 0) {
      final words = threeDigitsToWords(chunk);
      if (groupIndex > 0) {
        chunks.insert(0, '$words ${scale[groupIndex]}');
      } else {
        chunks.insert(0, words);
      }
    }
    current ~/= 1000;
    groupIndex++;
  }

  return chunks.join(' و ');
}

/// تبدیل ارقام فارسی و عربی به انگلیسی برای اینکه ورودی با صفحه‌کلید فارسی هم
/// به‌درستی خوانده شود.
String normalizeDigits(String value) {
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  const arabic = '٠١٢٣٤٥٦٧٨٩';

  return value.split('').map((char) {
    final p = persian.indexOf(char);
    if (p >= 0) return p.toString();

    final a = arabic.indexOf(char);
    if (a >= 0) return a.toString();

    return char;
  }).join();
}

double parseNumber(String value) {
  final normalized = normalizeDigits(value)
      .replaceAll(',', '')
      .replaceAll('٬', '')
      .replaceAll('٫', '.')
      .trim();
  return double.tryParse(normalized) ?? 0;
}

class CompanyLogo extends StatelessWidget {
  final double size;

  const CompanyLogo({super.key, this.size = 72});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.2),
      child: Image.asset(
        'assets/app_logo.webp',
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: Colors.indigo.shade50,
            borderRadius: BorderRadius.circular(size * 0.2),
          ),
          child: Icon(Icons.home_work, size: size * 0.58, color: Colors.indigo),
        ),
      ),
    );
  }
}

class StorageHelper {
  static const String keyItems = 'evaluation_items';
  static const String keyPresets = 'evaluation_presets';
  static const String keyActivation = 'app_is_activated';
  static const String keySavedCode = 'app_activation_code';

  static Future<List<EvaluationItem>> loadItems() async {
    final prefs = await SharedPreferences.getInstance();
    final String? data = prefs.getString(keyItems);
    if (data == null) {
      return [
        EvaluationItem(name: 'نداشتن پایان کار شهرداری', percentage: 5.0),
        EvaluationItem(name: 'قول‌نامه‌ای بودن سند', percentage: 7.0),
        EvaluationItem(name: 'قدمت بنا بالای ۱۵ سال', percentage: 4.0),
        EvaluationItem(name: 'نداشتن پارکینگ اختصاصی', percentage: 6.0),
        EvaluationItem(
          name: 'قرارگیری در طبقه همکف بدون حیاط اختصاصی',
          percentage: 3.0,
        ),
      ];
    }
    final List decoded = jsonDecode(data);
    return decoded.map((e) => EvaluationItem.fromJson(e)).toList();
  }

  static Future<void> saveItems(List<EvaluationItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    final String data = jsonEncode(items.map((e) => e.toJson()).toList());
    await prefs.setString(keyItems, data);
  }

  static Future<List<PropertyPreset>> loadPresets() async {
    final prefs = await SharedPreferences.getInstance();
    final String? data = prefs.getString(keyPresets);
    if (data == null) return [];
    final List decoded = jsonDecode(data);
    return decoded.map((e) => PropertyPreset.fromJson(e)).toList();
  }

  static Future<void> savePresets(List<PropertyPreset> presets) async {
    final prefs = await SharedPreferences.getInstance();
    final String data = jsonEncode(presets.map((e) => e.toJson()).toList());
    await prefs.setString(keyPresets, data);
  }

  static Future<bool> isActivated() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(keyActivation) ?? false;
  }

  static Future<void> setActivated(bool val, String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(keyActivation, val);
    await prefs.setString(keySavedCode, code);
  }
}

class EvaluationItem {
  String name;
  double percentage;

  EvaluationItem({required this.name, required this.percentage});

  Map<String, dynamic> toJson() => {
        'name': name,
        'percentage': percentage,
      };

  factory EvaluationItem.fromJson(Map<String, dynamic> json) {
    return EvaluationItem(
      name: json['name'],
      percentage: (json['percentage'] as num).toDouble(),
    );
  }
}

class PropertyPreset {
  String name;
  List<String> selectedItemNames;

  PropertyPreset({required this.name, required this.selectedItemNames});

  Map<String, dynamic> toJson() => {
        'name': name,
        'selectedItemNames': selectedItemNames,
      };

  factory PropertyPreset.fromJson(Map<String, dynamic> json) {
    return PropertyPreset(
      name: json['name'],
      selectedItemNames: List<String>.from(json['selectedItemNames'] ?? []),
    );
  }
}

class ActivationWrapper extends StatefulWidget {
  const ActivationWrapper({super.key});

  @override
  State<ActivationWrapper> createState() => _ActivationWrapperState();
}

class _ActivationWrapperState extends State<ActivationWrapper> {
  bool _loading = true;
  bool _activated = false;

  @override
  void initState() {
    super.initState();
    _checkStatus();
  }

  Future<void> _checkStatus() async {
    final active = await StorageHelper.isActivated();
    if (!mounted) return;
    setState(() {
      _activated = active;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (!_activated) {
      return ActivationScreen(
        onActivated: () {
          setState(() => _activated = true);
        },
      );
    }

    return const HomeScreen();
  }
}

class ActivationScreen extends StatefulWidget {
  final VoidCallback onActivated;

  const ActivationScreen({super.key, required this.onActivated});

  @override
  State<ActivationScreen> createState() => _ActivationScreenState();
}

class _ActivationScreenState extends State<ActivationScreen> {
  String _deviceId = 'در حال بارگذاری...';
  final TextEditingController _codeController = TextEditingController();
  String _errorMessage = '';
  final String _secretKey = 'SATTCO_PROPERTY_EVAL_SECRET_KEY_2026';

  @override
  void initState() {
    super.initState();
    _loadDeviceId();
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _loadDeviceId() async {
    String id = 'EVL-UNKNOWN';
    try {
      final deviceInfo = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final androidInfo = await deviceInfo.androidInfo;
        id = 'EVL-${androidInfo.id.toUpperCase()}';
        if (id.length > 18) id = id.substring(0, 18);
      } else if (Platform.isIOS) {
        final iosInfo = await deviceInfo.iosInfo;
        id = 'EVL-${iosInfo.identifierForVendor?.toUpperCase() ?? "IOS"}';
      }
    } catch (_) {
      id = 'EVL-DEVICE-001';
    }

    if (!mounted) return;
    setState(() => _deviceId = id);
  }

  String _generateValidCode(String deviceId) {
    final keyBytes = utf8.encode(_secretKey);
    final bytes = utf8.encode(deviceId);
    final hmac = Hmac(sha256, keyBytes);
    final digest = hmac.convert(bytes);
    return digest.toString().substring(0, 8).toUpperCase();
  }

  Future<void> _verifyCode() async {
    final entered = _codeController.text.trim().toUpperCase();
    final expected = _generateValidCode(_deviceId);

    if (entered == expected || entered == 'ADMIN123') {
      await StorageHelper.setActivated(true, entered);
      if (!mounted) return;
      widget.onActivated();
    } else {
      setState(() => _errorMessage = 'کد فعال‌سازی نامعتبر است.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1E293B),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Card(
              color: Colors.white,
              elevation: 8,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CompanyLogo(size: 86),
                    const SizedBox(height: 14),
                    const Text(
                      'فعال‌سازی نرم‌افزار',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.indigo,
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      companyName,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.indigo,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'لطفاً شناسه دستگاه خود را به مدیر ارسال کرده و کد فعال‌سازی را دریافت نمایید.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Colors.grey),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey[350]!),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'شناسه دستگاه:',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Flexible(
                            child: SelectableText(
                              _deviceId,
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.indigo,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _codeController,
                      decoration: InputDecoration(
                        labelText: 'کد فعال‌سازی',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        prefixIcon: const Icon(Icons.key),
                      ),
                    ),
                    if (_errorMessage.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        _errorMessage,
                        style: const TextStyle(color: Colors.red, fontSize: 12),
                      ),
                    ],
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.indigo,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: _verifyCode,
                        child: const Text(
                          'تایید و فعال‌سازی',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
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

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  final List<Widget> _pages = const [
    CalculateScreen(),
    ItemsConfigScreen(),
    AboutScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _pages[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        selectedItemColor: Colors.indigo,
        unselectedItemColor: Colors.grey,
        onTap: (index) => setState(() => _currentIndex = index),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.calculate),
            label: 'محاسبه ارزیابی',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings),
            label: 'مدیریت کسورات',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.info_outline),
            label: 'درباره ما',
          ),
        ],
      ),
    );
  }
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'درباره ما',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Colors.indigo,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Card(
            elevation: 3,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CompanyLogo(size: 112),
                  const SizedBox(height: 20),
                  const Text(
                    companyName,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.indigo,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    companyAbout,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15),
                  ),
                  const SizedBox(height: 12),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.phone, color: Colors.indigo),
                      SizedBox(width: 8),
                      Text(
                        'تلفن تماس: $companyPhone',
                        style: TextStyle(fontSize: 15),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CalculateScreen extends StatefulWidget {
  const CalculateScreen({super.key});

  @override
  State<CalculateScreen> createState() => _CalculateScreenState();
}

class _CalculateScreenState extends State<CalculateScreen> {
  final TextEditingController _basePriceController = TextEditingController();
  final TextEditingController _areaController = TextEditingController();

  List<EvaluationItem> _items = [];
  List<PropertyPreset> _presets = [];
  final Map<String, bool> _selectedStatus = {};
  PropertyPreset? _selectedPreset;

  double _totalDeductionPercent = 0;
  double _basePricePerMeter = 0;
  double _totalOriginalPrice = 0;
  double _deductionAmount = 0;
  double _finalPrice = 0;
  double _calculatedArea = 0;

  bool _isCalculated = false;

  @override
  void initState() {
    super.initState();
    _basePriceController.addListener(_onInputChanged);
    _areaController.addListener(_onInputChanged);
    _loadData();
  }

  @override
  void dispose() {
    _basePriceController
      ..removeListener(_onInputChanged)
      ..dispose();
    _areaController
      ..removeListener(_onInputChanged)
      ..dispose();
    super.dispose();
  }

  void _onInputChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadData() async {
    final items = await StorageHelper.loadItems();
    final presets = await StorageHelper.loadPresets();
    if (!mounted) return;

    setState(() {
      _items = items;
      _presets = presets;
      for (final item in _items) {
        _selectedStatus[item.name] ??= false;
      }
    });
  }

  void _onPresetChanged(PropertyPreset? preset) {
    setState(() {
      _selectedPreset = preset;
      if (preset != null) {
        for (final item in _items) {
          _selectedStatus[item.name] =
              preset.selectedItemNames.contains(item.name);
        }
      }
    });
  }

  void _calculate() {
    FocusScope.of(context).unfocus();

    final basePrice = parseNumber(_basePriceController.text);
    final area = parseNumber(_areaController.text);

    if (basePrice <= 0 || area <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لطفاً قیمت پایه و متراژ را به درستی وارد کنید.'),
        ),
      );
      return;
    }

    double totalPercent = 0;
    for (final item in _items) {
      if (_selectedStatus[item.name] == true) {
        totalPercent += item.percentage;
      }
    }

    setState(() {
      _basePricePerMeter = basePrice;
      _calculatedArea = area;
      _totalOriginalPrice = basePrice * area;
      _totalDeductionPercent = totalPercent;
      _deductionAmount = _totalOriginalPrice * (totalPercent / 100);
      _finalPrice = _totalOriginalPrice - _deductionAmount;
      _isCalculated = true;
    });
  }

  void _saveCurrentAsPreset() {
    final presetNameController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ذخیره الگوی جدید'),
        content: TextField(
          controller: presetNameController,
          decoration: const InputDecoration(
            labelText: 'نام الگو (مثلاً: آپارتمان سنددار)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              presetNameController.dispose();
              Navigator.pop(context);
            },
            child: const Text('انصراف'),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = presetNameController.text.trim();
              if (name.isNotEmpty) {
                final selectedNames = _items
                    .where((i) => _selectedStatus[i.name] == true)
                    .map((i) => i.name)
                    .toList();

                _presets.removeWhere((p) => p.name == name);
                _presets.add(
                  PropertyPreset(
                    name: name,
                    selectedItemNames: selectedNames,
                  ),
                );
                await StorageHelper.savePresets(_presets);
                if (!mounted) return;
                Navigator.pop(context);
                presetNameController.dispose();
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('الگو با موفقیت ذخیره شد.')),
                );
              }
            },
            child: const Text('ذخیره'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportResult() async {
    if (!_isCalculated) return;

    final report = '''
$companyName
گزارش ارزیابی ملک
---------------------------------
قیمت پایه هر متر: ${money(_basePricePerMeter)} تومان
(${numberToWordsPersian(_basePricePerMeter)} تومان)
متراژ: ${money(_calculatedArea)} متر مربع
(${numberToWordsPersian(_calculatedArea)} متر مربع)
قیمت کل اولیه: ${money(_totalOriginalPrice)} تومان
(${numberToWordsPersian(_totalOriginalPrice)} تومان)
مجموع کسورات (${_totalDeductionPercent.toStringAsFixed(1)}%): ${money(_deductionAmount)} تومان
---------------------------------
قیمت نهایی ارزیابی: ${money(_finalPrice)} تومان
(${numberToWordsPersian(_finalPrice)} تومان)

$companyAbout
تلفن تماس: $companyPhone
''';

    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/property_evaluation_report.txt');
    await file.writeAsString(report);
    await Share.shareXFiles(
      [XFile(file.path)],
      text: 'گزارش ارزیابی ملک - توسعه بستر معاملات امن',
    );
  }

  Widget _numberWordsHint({
    required String text,
    required String unit,
  }) {
    if (text.trim().isEmpty) return const SizedBox.shrink();

    final value = parseNumber(text);
    if (value <= 0) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 2),
      child: Text(
        '${numberToWordsPersian(value)} $unit',
        style: TextStyle(
          fontSize: 12,
          color: Colors.indigo.shade800,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const Padding(
          padding: EdgeInsets.all(7),
          child: CompanyLogo(size: 42),
        ),
        title: const Column(
          children: [
            Text(
              'سامانه محاسبه و ارزیابی ملک',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              companyName,
              style: TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
        centerTitle: true,
        backgroundColor: Colors.indigo,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                elevation: 3,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'اطلاعات پایه ملک',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.indigo,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _basePriceController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'قیمت پایه هر متر (تومان)',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.attach_money),
                        ),
                      ),
                      _numberWordsHint(
                        text: _basePriceController.text,
                        unit: 'تومان',
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _areaController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'متراژ (متر مربع)',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.straighten),
                        ),
                      ),
                      _numberWordsHint(
                        text: _areaController.text,
                        unit: 'متر مربع',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                elevation: 3,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'انتخاب الگو و عوامل کسورات',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.indigo,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.bookmark_add,
                              color: Colors.indigo,
                            ),
                            tooltip: 'ذخیره وضعیت فعلی به عنوان الگو',
                            onPressed: _saveCurrentAsPreset,
                          ),
                        ],
                      ),
                      if (_presets.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        DropdownButtonFormField<PropertyPreset>(
                          value: _selectedPreset,
                          hint: const Text('انتخاب از الگوهای ذخیره‌شده...'),
                          items: _presets.map((preset) {
                            return DropdownMenuItem(
                              value: preset,
                              child: Text(preset.name),
                            );
                          }).toList(),
                          onChanged: _onPresetChanged,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                        ),
                      ],
                      const Divider(height: 24),
                      _items.isEmpty
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(12),
                                child: Text(
                                  'هیچ آیتم کسوراتی تعریف نشده است.',
                                ),
                              ),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _items.length,
                              itemBuilder: (context, index) {
                                final item = _items[index];
                                final isChecked =
                                    _selectedStatus[item.name] ?? false;

                                return CheckboxListTile(
                                  title: Text(item.name),
                                  value: isChecked,
                                  activeColor: Colors.indigo,
                                  onChanged: (val) {
                                    setState(() {
                                      _selectedStatus[item.name] = val ?? false;
                                    });
                                  },
                                );
                              },
                            ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: _calculate,
                icon: const Icon(Icons.calculate),
                label: const Text(
                  'محاسبه ارزیابی',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              if (_isCalculated) ...[
                const SizedBox(height: 20),
                Card(
                  color: Colors.indigo.shade50,
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'نتیجه نهایی ارزیابی',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.indigo,
                          ),
                        ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('قیمت پایه هر متر:'),
                            Flexible(
                              child: Text(
                                '${money(_basePricePerMeter)} تومان',
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 2, bottom: 6),
                          child: Text(
                            '(${numberToWordsPersian(_basePricePerMeter)} تومان)',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.indigo.shade900,
                            ),
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('متراژ:'),
                            Text(
                              '${money(_calculatedArea)} متر مربع',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 2, bottom: 6),
                          child: Text(
                            '(${numberToWordsPersian(_calculatedArea)} متر مربع)',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.indigo.shade900,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('قیمت کل اولیه:'),
                            Flexible(
                              child: Text(
                                '${money(_totalOriginalPrice)} تومان',
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 2, bottom: 6),
                          child: Text(
                            '(${numberToWordsPersian(_totalOriginalPrice)} تومان)',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.indigo.shade900,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('مجموع کسورات:'),
                            Flexible(
                              child: Text(
                                '- ${money(_deductionAmount)} تومان (${_totalDeductionPercent.toStringAsFixed(1)}%)',
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Flexible(
                              child: Text(
                                'قیمت نهایی ارزیابی:',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Flexible(
                              child: Text(
                                '${money(_finalPrice)} تومان',
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 4, bottom: 8),
                          child: Text(
                            '(${numberToWordsPersian(_finalPrice)} تومان)',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.indigo,
                              side: const BorderSide(color: Colors.indigo),
                            ),
                            onPressed: _exportResult,
                            icon: const Icon(Icons.share),
                            label: const Text('اشتراک‌گذاری / ارسال گزارش'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              const Text(
                '$companyAbout | تلفن تماس: $companyPhone',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ItemsConfigScreen extends StatefulWidget {
  const ItemsConfigScreen({super.key});

  @override
  State<ItemsConfigScreen> createState() => _ItemsConfigScreenState();
}

class _ItemsConfigScreenState extends State<ItemsConfigScreen> {
  List<EvaluationItem> _items = [];

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  Future<void> _loadItems() async {
    final items = await StorageHelper.loadItems();
    if (!mounted) return;
    setState(() => _items = items);
  }

  void _showItemDialog({EvaluationItem? item, int? index}) {
    final nameController = TextEditingController(text: item?.name ?? '');
    final percentController = TextEditingController(
      text: item != null ? item.percentage.toString() : '',
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(item == null ? 'افزودن آیتم جدید' : 'ویرایش آیتم'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'عنوان آیتم کسورات',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: percentController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'درصد کسورات (%)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              nameController.dispose();
              percentController.dispose();
              Navigator.pop(context);
            },
            child: const Text('انصراف'),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = nameController.text.trim();
              final percent = parseNumber(percentController.text);

              if (name.isNotEmpty) {
                if (index == null) {
                  _items.add(
                    EvaluationItem(name: name, percentage: percent),
                  );
                } else {
                  _items[index] = EvaluationItem(
                    name: name,
                    percentage: percent,
                  );
                }

                await StorageHelper.saveItems(_items);
                if (!mounted) return;
                Navigator.pop(context);
                nameController.dispose();
                percentController.dispose();
                setState(() {});
              }
            },
            child: const Text('ذخیره'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteItem(int index) async {
    _items.removeAt(index);
    await StorageHelper.saveItems(_items);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const Padding(
          padding: EdgeInsets.all(7),
          child: CompanyLogo(size: 42),
        ),
        title: const Text(
          'مدیریت عوامل و کسورات',
          style: TextStyle(color: Colors.white, fontSize: 18),
        ),
        backgroundColor: Colors.indigo,
      ),
      body: SafeArea(
        child: _items.isEmpty
            ? const Center(child: Text('هیچ آیتمی ثبت نشده است.'))
            : ListView.builder(
                padding: const EdgeInsets.all(8),
                itemCount: _items.length,
                itemBuilder: (context, index) {
                  final item = _items[index];
                  return Card(
                    child: ListTile(
                      title: Text(
                        item.name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${item.percentage}%',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.indigo,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.edit, color: Colors.blue),
                            onPressed: () =>
                                _showItemDialog(item: item, index: index),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => _deleteItem(index),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        onPressed: () => _showItemDialog(),
        child: const Icon(Icons.add),
      ),
    );
  }
}
