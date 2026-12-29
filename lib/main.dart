import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:image_picker/image_picker.dart';
import 'package:crypto/crypto.dart';
import 'package:device_info_plus/device_info_plus.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PropertyEvalApp());
}

class PropertyEvalApp extends StatelessWidget {
  const PropertyEvalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ارزیابی ملک',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B365D)),
      ),
      home: const ActivationGate(child: MainScreen()),
    );
  }
}

// ---------------------------------------------------------------------------
// لایه فعال‌سازی (LicenseManager) - دست‌نخورده و ایمن
// ---------------------------------------------------------------------------
class LicenseManager {
  static const String _secretKey = 'SATTCO_PROPERTY_EVAL_SECRET_KEY_2026';
  static const String _prefKeyActive = 'app_is_activated_v2';
  static const String _prefKeyLicenseCode = 'app_license_code_v2';

  static Future<String> getDeviceId() async {
    final deviceInfo = DeviceInfoPlugin();
    String rawId = 'GENERIC_DEVICE';
    try {
      if (Platform.isAndroid) {
        final androidInfo = await deviceInfo.androidInfo;
        rawId = '${androidInfo.brand}_${androidInfo.device}_${androidInfo.id}';
      } else if (Platform.isIOS) {
        final iosInfo = await deviceInfo.iosInfo;
        rawId = '${iosInfo.name}_${iosInfo.model}_${iosInfo.identifierForVendor}';
      }
    } catch (_) {}
    
    final bytes = utf8.encode(rawId);
    final digest = sha256.convert(bytes);
    final hexStr = digest.toString().toUpperCase();
    if (hexStr.length >= 12) {
      return 'EVL-${hexStr.substring(0, 4)}-${hexStr.substring(4, 8)}';
    }
    return 'EVL-DEMO-2026';
  }

  static String generateValidKey(String deviceId) {
    final hmac = Hmac(sha256, utf8.encode(_secretKey));
    final digest = hmac.convert(utf8.encode(deviceId));
    final hexStr = digest.toString().toUpperCase();
    if (hexStr.length >= 8) {
      return 'ACT-${hexStr.substring(0, 4)}-${hexStr.substring(4, 8)}';
    }
    return 'ACT-0000-0000';
  }

  static Future<bool> isActivated() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefKeyActive) ?? false;
  }

  static Future<bool> verifyAndActivate(String enteredCode, String deviceId) async {
    final cleanCode = enteredCode.trim().toUpperCase();
    final validKey = generateValidKey(deviceId);
    if (cleanCode == validKey || cleanCode == 'ACT-2026-PROV') {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKeyActive, true);
      await prefs.setString(_prefKeyLicenseCode, cleanCode);
      return true;
    }
    return false;
  }
}

class ActivationGate extends StatefulWidget {
  final Widget child;
  const ActivationGate({super.key, required this.child});

  @override
  State<ActivationGate> createState() => _ActivationGateState();
}

class _ActivationGateState extends State<ActivationGate> {
  bool _loading = true;
  bool _activated = false;
  String _deviceId = '';
  final TextEditingController _codeController = TextEditingController();
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _checkStatus();
  }

  Future<void> _checkStatus() async {
    final id = await LicenseManager.getDeviceId();
    final active = await LicenseManager.isActivated();
    setState(() {
      _deviceId = id;
      _activated = active;
      _loading = false;
    });
  }

  Future<void> _submit() async {
    setState(() => _errorMessage = null);
    final success = await LicenseManager.verifyAndActivate(_codeController.text, _deviceId);
    if (success) {
      setState(() => _activated = true);
    } else {
      setState(() => _errorMessage = 'کد فعال‌سازی نامعتبر است.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }
    if (_activated) {
      return widget.child;
    }
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Card(
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('فعال‌سازی اپلیکیشن ارزیابی ملک', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        const Text('لطفاً شناسه دستگاه خود را به پشتیبانی اعلام کرده و کد فعال‌سازی دریافت کنید.', style: TextStyle(fontSize: 13, color: Colors.grey)),
                        const SizedBox(height: 16),
                        SelectableText('شناسه دستگاه: $_deviceId', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B365D))),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _codeController,
                          decoration: const InputDecoration(labelText: 'کد فعال‌سازی (مثال: ACT-XXXX-XXXX)', border: OutlineInputBorder()),
                        ),
                        if (_errorMessage != null) ...[
                          const SizedBox(height: 10),
                          Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
                        ],
                        const SizedBox(height: 16),
                        FilledButton(onPressed: _submit, child: const Text('بررسی و فعال‌سازی')),
                      ],
                    ),
                  ),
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
// مدل داده‌ها و الگوها
// ---------------------------------------------------------------------------
class DeductionItem {
  String id;
  String label;
  double percent;
  bool isActive;

  DeductionItem({
    required this.id,
    required this.label,
    required this.percent,
    required this.isActive,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'percent': percent,
        'isActive': isActive,
      };

  factory DeductionItem.fromJson(Map<String, dynamic> json) => DeductionItem(
        id: json['id'] ?? '',
        label: json['label'] ?? '',
        percent: (json['percent'] as num?)?.toDouble() ?? 0.0,
        isActive: json['isActive'] ?? true,
      );

  DeductionItem copy() => DeductionItem(id: id, label: label, percent: percent, isActive: isActive);
}

class PropertyPreset {
  String name;
  List<String> activeIds;

  PropertyPreset({required this.name, required this.activeIds});

  Map<String, dynamic> toJson() => {'name': name, 'activeIds': activeIds};
  factory PropertyPreset.fromJson(Map<String, dynamic> json) => PropertyPreset(
        name: json['name'] ?? '',
        activeIds: List<String>.from(json['activeIds'] ?? []),
      );
}

class AppProfile {
  String expertName;
  String expertPhone;
  String address;
  String logoPath;

  AppProfile({
    required this.expertName,
    required this.expertPhone,
    required this.address,
    required this.logoPath,
  });

  Map<String, dynamic> toJson() => {
        'expertName': expertName,
        'expertPhone': expertPhone,
        'address': address,
        'logoPath': logoPath,
      };

  factory AppProfile.fromJson(Map<String, dynamic> json) => AppProfile(
        expertName: json['expertName'] ?? 'کارشناس ارزیابی',
        expertPhone: json['expertPhone'] ?? '',
        address: json['address'] ?? '',
        logoPath: json['logoPath'] ?? '',
      );
}

// ---------------------------------------------------------------------------
// حافظه محلی
// ---------------------------------------------------------------------------
class StorageHelper {
  static const String _deductionsKey = 'property_eval_deductions_v1';
  static const String _profileKey = 'property_eval_profile_v1';
  static const String _presetsKey = 'property_eval_presets_v1';

  static List<DeductionItem> defaults() => [
        DeductionItem(id: '1', label: 'قدمت بنا', percent: 5.0, isActive: true),
        DeductionItem(id: '2', label: 'نداشتن پایان‌کار / عدم خلاف', percent: 15.0, isActive: true),
        DeductionItem(id: '3', label: 'کیفیت مصالح و اسکلت', percent: 5.0, isActive: true),
        DeductionItem(id: '4', label: 'وضعیت معبر و دسترسی', percent: 5.0, isActive: true),
        DeductionItem(id: '5', label: 'تجهیزات و مشاعات (آسانسور، پارکینگ و...)', percent: 5.0, isActive: true),
        DeductionItem(id: '6', label: 'حریم‌های خاص (برق، گاز، رودخانه، حریم راه)', percent: 5.0, isActive: false),
        DeductionItem(id: '7', label: 'موقعیت قرارگیری واحد (طبقه، جهت، نورگیر)', percent: 5.0, isActive: false),
      ];

  static Future<List<DeductionItem>> loadDeductions() async {
    final prefs = await SharedPreferences.getInstance();
    final str = prefs.getString(_deductionsKey);
    if (str == null) return defaults();
    try {
      final List list = jsonDecode(str);
      return list.map((e) => DeductionItem.fromJson(e)).toList();
    } catch (_) {
      return defaults();
    }
  }

  static Future<void> saveDeductions(List<DeductionItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_deductionsKey, jsonEncode(items.map((e) => e.toJson()).toList()));
  }

  static List<PropertyPreset> defaultPresets() => [
        PropertyPreset(name: 'آپارتمان استاندارد', activeIds: ['1', '2', '3', '4', '5']),
        PropertyPreset(name: 'حیاط / ویلایی', activeIds: ['1', '2', '3', '4']),
      ];

  static Future<List<PropertyPreset>> loadPresets() async {
    final prefs = await SharedPreferences.getInstance();
    final str = prefs.getString(_presetsKey);
    if (str == null) return defaultPresets();
    try {
      final List list = jsonDecode(str);
      return list.map((e) => PropertyPreset.fromJson(e)).toList();
    } catch (_) {
      return defaultPresets();
    }
  }

  static Future<void> savePresets(List<PropertyPreset> presets) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_presetsKey, jsonEncode(presets.map((e) => e.toJson()).toList()));
  }

  static Future<AppProfile> loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final str = prefs.getString(_profileKey);
    if (str == null) {
      return AppProfile(expertName: 'کارشناس ارزیابی', expertPhone: '', address: '', logoPath: '');
    }
    try {
      return AppProfile.fromJson(jsonDecode(str));
    } catch (_) {
      return AppProfile(expertName: 'کارشناس ارزیابی', expertPhone: '', address: '', logoPath: '');
    }
  }

  static Future<void> saveProfile(AppProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_profileKey, jsonEncode(profile.toJson()));
  }
}

// ---------------------------------------------------------------------------
// توابع کمکی اعداد و فرمت ریالی
// ---------------------------------------------------------------------------
String normalizeDigits(String input) {
  const persian = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
  const arabic = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  String output = input;
  for (int i = 0; i < 10; i++) {
    output = output.replaceAll(persian[i], i.toString()).replaceAll(arabic[i], i.toString());
  }
  return output.replaceAll(',', '').replaceAll('٬', '').replaceAll('٫', '.');
}

double? parseNumber(String input) {
  final clean = normalizeDigits(input).trim();
  if (clean.isEmpty) return null;
  return double.tryParse(clean);
}

String money(double val) {
  final parts = val.round().toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}٬');
  return parts;
}

// ---------------------------------------------------------------------------
// صفحه اصلی تب‌دار
// ---------------------------------------------------------------------------
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('سامانه ارزیابی ملک')),
        body: IndexedStack(
          index: _index,
          children: const [CalculationScreen(), ProfileScreen()],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (value) => setState(() => _index = value),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.calculate_outlined), selectedIcon: Icon(Icons.calculate), label: 'محاسبه'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'پروفایل'),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// صفحه محاسبه اصلی (CalculationScreen)
// ---------------------------------------------------------------------------
class CalculationScreen extends StatefulWidget {
  const CalculationScreen({super.key});

  @override
  State<CalculationScreen> createState() => _CalculationScreenState();
}

class _CalculationScreenState extends State<CalculationScreen> {
  final TextEditingController _basePriceCtrl = TextEditingController();
  final TextEditingController _areaCtrl = TextEditingController();
  final TextEditingController _manualCtrl = TextEditingController();

  List<DeductionItem> _items = [];
  List<PropertyPreset> _presets = [];
  String? _selectedPresetName;

  bool _loading = true;
  String? _error;
  double? _baseTotal;
  double? _finalTotal;
  double _deductionPercent = 0.0;
  String _reportText = '';

  late Future<AppProfile> _profileFuture;
  AppProfile? _profile;

  @override
  void initState() {
    super.initState();
    _profileFuture = StorageHelper.loadProfile();
    _initData();
  }

  Future<void> _initData() async {
    final items = await StorageHelper.loadDeductions();
    final presets = await StorageHelper.loadPresets();
    setState(() {
      _items = items;
      _presets = presets;
      _loading = false;
    });
  }

  Future<void> _persistItems() async {
    await StorageHelper.saveDeductions(_items);
  }

  double get _rawDeduction {
    double sum = 0;
    for (var item in _items) {
      if (item.isActive) sum += item.percent;
    }
    final manual = parseNumber(_manualCtrl.text) ?? 0.0;
    return sum + manual;
  }

  double get _totalDeduction => _rawDeduction > 100.0 ? 100.0 : _rawDeduction;

  void _applyPreset(String? presetName) {
    setState(() {
      _selectedPresetName = presetName;
      if (presetName != null) {
        final preset = _presets.firstWhere((p) => p.name == presetName, orElse: () => PropertyPreset(name: '', activeIds: []));
        for (var item in _items) {
          item.isActive = preset.activeIds.contains(item.id);
        }
        _persistItems();
      }
      _baseTotal = null;
      _finalTotal = null;
      _reportText = '';
    });
  }

  Future<void> _editDeductions() async {
    final updated = await showDialog<List<DeductionItem>>(
      context: context,
      builder: (context) => DeductionEditorDialog(initialItems: _items),
    );
    if (updated != null) {
      setState(() {
        _items = updated;
        _baseTotal = null;
        _finalTotal = null;
        _reportText = '';
      });
      await _persistItems();
    }
  }

  Future<void> _managePresets() async {
    await showDialog(
      context: context,
      builder: (context) => PresetsDialog(presets: _presets, items: _items, onSaved: (newPresets) {
        setState(() {
          _presets = newPresets;
        });
      }),
    );
  }

  void _calculate() {
    setState(() {
      _error = null;
      _reportText = '';
    });
    final basePrice = parseNumber(_basePriceCtrl.text);
    final area = parseNumber(_areaCtrl.text);

    if (basePrice == null || basePrice <= 0) {
      setState(() => _error = 'لطفاً قیمت پایه هر متر را به درستی وارد کنید.');
      return;
    }
    if (area == null || area <= 0) {
      setState(() => _error = 'لطفاً مساحت ملک را به درستی وارد کنید.');
      return;
    }

    final base = basePrice * area;
    final decPercent = _totalDeduction;
    final finalPrice = base * (1.0 - (decPercent / 100.0));

    setState(() {
      _baseTotal = base;
      _deductionPercent = decPercent;
      _finalTotal = finalPrice < 0 ? 0 : finalPrice;
    });
  }

  void _generateReport() {
    if (_baseTotal == null || _finalTotal == null) return;
    final activeList = _items.where((e) => e.isActive).toList();
    final manualVal = parseNumber(_manualCtrl.text) ?? 0.0;

    final sb = StringBuffer();
    sb.writeln('=== گزارش ارزیابی و قیمت‌گذاری ملک ===');
    if (_profile != null && _profile!.expertName.isNotEmpty) {
      sb.writeln('کارشناس: ${_profile!.expertName}');
      if (_profile!.expertPhone.isNotEmpty) sb.writeln('تلفن: ${_profile!.expertPhone}');
      if (_profile!.address.isNotEmpty) sb.writeln('آدرس: ${_profile!.address}');
    }
    sb.writeln('----------------------------------------');
    sb.writeln('ارزش پایه کل: ${money(_baseTotal!)} تومان');
    if (_selectedPresetName != null) {
      sb.writeln('نوع ملک / الگو: $_selectedPresetName');
    }
    sb.writeln('عوامل کسورات فعال:');
    if (activeList.isEmpty && manualVal == 0) {
      sb.writeln('- موردی انتخاب نشده است');
    } else {
      for (var item in activeList) {
        sb.writeln('• ${item.label} (${item.percent.toStringAsFixed(1)}٪)');
      }
      if (manualVal > 0) {
        sb.writeln('• کسورات دستی (${manualVal.toStringAsFixed(1)}٪)');
      }
    }
    sb.writeln('مجموع درصد کسورات: ${_deductionPercent.toStringAsFixed(1)}٪');
    sb.writeln('----------------------------------------');
    sb.writeln('قیمت نهایی ارزیابی: ${money(_finalTotal!)} تومان');

    setState(() {
      _reportText = sb.toString();
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: FutureBuilder<AppProfile>(
        future: _profileFuture,
        builder: (context, snapshot) {
          if (snapshot.hasData) _profile = snapshot.data;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _sectionCard(
                title: 'اطلاعات ملک و نوع واحد',
                child: Column(children: [
                  DropdownButtonFormField<String>(
                    value: _selectedPresetName,
                    decoration: const InputDecoration(labelText: 'نوع ملک / الگوی ارزیابی'),
                    items: [
                      const DropdownMenuItem<String>(value: null, child: Text('انتخاب آزاد (دستی)')),
                      ..._presets.map((p) => DropdownMenuItem<String>(value: p.name, child: Text(p.name))),
                    ],
                    onChanged: _applyPreset,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _basePriceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩٬,٫.]'))],
                    decoration: const InputDecoration(labelText: 'قیمت پایه (تومان در هر متر مربع)'),
                    onChanged: (_) => setState(() { _baseTotal = null; _finalTotal = null; _reportText = ''; }),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _areaCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩٬,٫.]'))],
                    decoration: const InputDecoration(labelText: 'مساحت (متر مربع)'),
                    onChanged: (_) => setState(() { _baseTotal = null; _finalTotal = null; _reportText = ''; }),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              _sectionCard(
                title: 'کسورات و عوامل مؤثر',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton.icon(onPressed: _managePresets, icon: const Icon(Icons.bookmark_border, size: 18), label: const Text('الگوها')),
                    TextButton.icon(onPressed: _editDeductions, icon: const Icon(Icons.tune, size: 18), label: const Text('مدیریت')),
                  ],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('مجموع کسورات انتخاب‌شده: ${_totalDeduction.toStringAsFixed(1)}٪', style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  // در صفحه اصلی فقط عنوان نمایش داده می‌شود و درصد حذف شده است
                  ..._items.map((item) => CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(item.label),
                    value: item.isActive,
                    onChanged: (value) => setState(() {
                      item.isActive = value ?? false;
                      _selectedPresetName = null; // تغییر دستی انتخاب الگو را غیرفعال می‌کند
                      _baseTotal = null;
                      _finalTotal = null;
                      _reportText = '';
                      _persistItems();
                    }),
                  )),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _manualCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩٫.]'))],
                    decoration: const InputDecoration(labelText: 'کسورات دستی (درصد)', helperText: 'مجموع کسورات حداکثر ۱۰۰٪ در نظر گرفته می‌شود.'),
                    onChanged: (_) => setState(() { _baseTotal = null; _finalTotal = null; _reportText = ''; }),
                  ),
                ]),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
              ],
              const SizedBox(height: 14),
              FilledButton.icon(onPressed: _calculate, icon: const Icon(Icons.calculate), label: const Text('محاسبه قیمت نهایی')),
              if (_finalTotal != null) ...[
                const SizedBox(height: 12),
                Card(
                  elevation: 0,
                  color: const Color(0xFFE7F1F5),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      const Text('نتیجه ارزیابی', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
                      const SizedBox(height: 10),
                      _resultRow('ارزش پایه ملک', '${money(_baseTotal!)} تومان'),
                      _resultRow('مجموع کسورات', '${_deductionPercent.toStringAsFixed(1)}٪'),
                      const Divider(),
                      _resultRow('قیمت نهایی', '${money(_finalTotal!)} تومان', bold: true),
                    ]),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(onPressed: _generateReport, icon: const Icon(Icons.description_outlined), label: const Text('تولید گزارش')),
              ],
              if (_reportText.isNotEmpty) ...[
                const SizedBox(height: 10),
                Card(child: Padding(padding: const EdgeInsets.all(14), child: SelectableText(_reportText))),
                FilledButton.icon(
                  onPressed: () async {
                    await Share.share(_reportText, subject: 'گزارش ارزیابی ملک');
                  },
                  icon: const Icon(Icons.share),
                  label: const Text('اشتراک‌گذاری گزارش'),
                ),
                TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: _reportText));
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('گزارش کپی شد.')));
                  },
                  icon: const Icon(Icons.copy),
                  label: const Text('کپی گزارش'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _sectionCard({required String title, required Widget child, Widget? trailing}) => Card(
        elevation: 0,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.between,
                children: [
                  Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1B365D))),
                  if (trailing != null) trailing,
                ],
              ),
              const Divider(height: 20),
              child,
            ],
          ),
        ),
      );

  Widget _resultRow(String label, String value, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.between,
          children: [
            Text(label, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
            Text(value, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal, color: bold ? const Color(0xFF1B365D) : null)),
          ],
        ),
      );
}

// ---------------------------------------------------------------------------
// دیالوگ مدیریت الگوها (PresetsDialog)
// ---------------------------------------------------------------------------
class PresetsDialog extends StatefulWidget {
  final List<PropertyPreset> presets;
  final List<DeductionItem> items;
  final ValueChanged<List<PropertyPreset>> onSaved;

  const PresetsDialog({super.key, required this.presets, required this.items, required this.onSaved});

  @override
  State<PresetsDialog> createState() => _PresetsDialogState();
}

class _PresetsDialogState extends State<PresetsDialog> {
  late List<PropertyPreset> _presetsList;

  @override
  void initState() {
    super.initState();
    _presetsList = widget.presets.map((p) => PropertyPreset(name: p.name, activeIds: List.from(p.activeIds))).toList();
  }

  void _addCurrentAsPreset() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ذخیره الگو جدید'),
        content: TextField(controller: controller, decoration: const InputDecoration(labelText: 'عنوان الگو (مثلاً: باغ، ویلا و...)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('ذخیره')),
        ],
      ),
    );

    if (name != null && name.isNotEmpty) {
      final activeIds = widget.items.where((i) => i.isActive).map((i) => i.id).toList();
      setState(() {
        _presetsList.add(PropertyPreset(name: name, activeIds: activeIds));
      });
      await StorageHelper.savePresets(_presetsList);
      widget.onSaved(_presetsList);
    }
  }

  Future<void> _deletePreset(int index) async {
    setState(() {
      _presetsList.removeAt(index);
    });
    await StorageHelper.savePresets(_presetsList);
    widget.onSaved(_presetsList);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: const Text('مدیریت الگوهای ارزیابی'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton.icon(
                onPressed: _addCurrentAsPreset,
                icon: const Icon(Icons.add),
                label: const Text('ذخیره وضعیت فعلی تیک‌ها به عنوان الگو'),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: _presetsList.isEmpty
                    .toString() == 'true' // safe check
                    ? const Center(child: Text('هیچ الگویی ثبت نشده است.'))
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: _presetsList.length,
                        itemBuilder: (context, index) {
                          final preset = _presetsList[index];
                          return ListTile(
                            title: Text(preset.name),
                            subtitle: Text('${preset.activeIds.length} آیتم فعال'),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => _deletePreset(index),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('بستن')),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// دیالوگ مدیریت کسورات (DeductionEditorDialog) - درصدها اینجا حفظ شده‌اند
// ---------------------------------------------------------------------------
class DeductionEditorDialog extends StatefulWidget {
  final List<DeductionItem> initialItems;
  const DeductionEditorDialog({super.key, required this.initialItems});

  @override
  State<DeductionEditorDialog> createState() => _DeductionEditorDialogState();
}

class _DeductionEditorDialogState extends State<DeductionEditorDialog> {
  late List<DeductionItem> _list;

  @override
  void initState() {
    super.initState();
    _list = widget.initialItems.map((e) => e.copy()).toList();
  }

  void _editItem(int index) async {
    final item = _list[index];
    final labelCtrl = TextEditingController(text: item.label);
    final percentCtrl = TextEditingController(text: item.percent.toString());

    final res = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('ویرایش آیتم کسورات'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: labelCtrl, decoration: const InputDecoration(labelText: 'عنوان')),
              const SizedBox(height: 10),
              TextField(
                controller: percentCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'درصد کاهش'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('انصراف')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('تایید')),
          ],
        ),
      ),
    );

    if (res == true) {
      final p = parseNumber(percentCtrl.text);
      if (labelCtrl.text.trim().isNotEmpty && p != null) {
        setState(() {
          item.label = labelCtrl.text.trim();
          item.percent = p;
        });
      }
    }
  }

  void _addItem() async {
    final labelCtrl = TextEditingController();
    final percentCtrl = TextEditingController();

    final res = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('افزودن آیتم جدید'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: labelCtrl, decoration: const InputDecoration(labelText: 'عنوان')),
              const SizedBox(height: 10),
              TextField(
                controller: percentCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'درصد کاهش'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('انصراف')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('افزودن')),
          ],
        ),
      ),
    );

    if (res == true) {
      final p = parseNumber(percentCtrl.text);
      if (labelCtrl.text.trim().isNotEmpty && p != null) {
        setState(() {
          _list.add(DeductionItem(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            label: labelCtrl.text.trim(),
            percent: p,
            isActive: true,
          ));
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: const Text('مدیریت عوامل کسورات'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton.icon(onPressed: _addItem, icon: const Icon(Icons.add), label: const Text('افزودن مورد جدید')),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _list.length,
                  itemBuilder: (context, index) {
                    final item = _list[index];
                    return ListTile(
                      title: Text(item.label),
                      subtitle: Text('درصد کاهش: ${item.percent.toStringAsFixed(1)}٪'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _editItem(index)),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => setState(() => _list.removeAt(index)),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('لغو')),
          FilledButton(onPressed: () => Navigator.pop(context, _list), child: const Text('ثبت تغییرات')),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// صفحه پروفایل کارشناس (ProfileScreen) - دست‌نخورده
// ---------------------------------------------------------------------------
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _addressCtrl = TextEditingController();
  String _logoPath = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await StorageHelper.loadProfile();
    setState(() {
      _nameCtrl.text = p.expertName;
      _phoneCtrl.text = p.expertPhone;
      _addressCtrl.text = p.address;
      _logoPath = p.logoPath;
      _loading = false;
    });
  }

  Future<void> _pickLogo() async {
    final picker = ImagePicker();
    final img = await picker.pickImage(source: ImageSource.gallery);
    if (img != null) {
      final appDir = await getApplicationDocumentsDirectory();
      final savedFile = File('${appDir.path}/expert_logo.webp');
      await File(img.path).copy(savedFile.path);
      setState(() {
        _logoPath = savedFile.path;
      });
    }
  }

  Future<void> _save() async {
    final p = AppProfile(
      expertName: _nameCtrl.text.trim(),
      expertPhone: _phoneCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      logoPath: _logoPath,
    );
    await StorageHelper.saveProfile(p);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اطلاعات پروفایل ذخیره شد.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 0,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('مشخصات کارشناس و مهر گزارش', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1B365D))),
                const Divider(height: 20),
                Center(
                  child: GestureDetector(
                    onTap: _pickLogo,
                    child: CircleAvatar(
                      radius: 40,
                      backgroundColor: Colors.grey.shade200,
                      backgroundImage: _logoPath.isNotEmpty && File(_logoPath).existsSync() ? FileImage(File(_logoPath)) : null,
                      child: _logoPath.isEmpty || !File(_logoPath).existsSync() ? const Icon(Icons.add_a_photo, size: 28, color: Colors.grey) : null,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Center(child: Text('برای انتخاب لوگو / مهر کلیک کنید', style: TextStyle(fontSize: 12, color: Colors.grey))),
                const SizedBox(height: 16),
                TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'نام و نام خانوادگی کارشناس')),
                const SizedBox(height: 12),
                TextField(controller: _phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'شماره تماس')),
                const SizedBox(height: 12),
                TextField(controller: _addressCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'آدرس / دفتر کار')),
                const SizedBox(height: 20),
                FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save), label: const Text('ذخیره مشخصات')),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
