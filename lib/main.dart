import 'dart:convert';
import 'dart:io';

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
      home: const MainScreen(),
    );
  }
}

class DeductionItem {
  final String id;
  String label;
  double percent;
  bool isActive;

  DeductionItem({
    required this.id,
    required this.label,
    required this.percent,
    this.isActive = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'percent': percent,
        'isActive': isActive,
      };

  factory DeductionItem.fromJson(Map<String, dynamic> json) => DeductionItem(
        id: json['id'] as String? ?? DateTime.now().microsecondsSinceEpoch.toString(),
        label: json['label'] as String? ?? 'کسورات جدید',
        percent: (json['percent'] as num?)?.toDouble() ?? 0,
        isActive: json['isActive'] as bool? ?? false,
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
  static const _deductionsKey = 'deduction_items_v2';
  static const _profileKey = 'app_profile_v2';

  static List<DeductionItem> defaults() => [
        DeductionItem(id: 'mosque', label: 'مسجد', percent: 10, isActive: true),
        DeductionItem(id: 'school', label: 'مدرسه', percent: 10, isActive: true),
        DeductionItem(id: 'no_patio', label: 'فاقد پاسیو', percent: 5, isActive: true),
        DeductionItem(id: 'dead_end_no_car', label: 'کوچه ماشین‌نرو', percent: 10, isActive: true),
        DeductionItem(id: 'alley_2m', label: 'کوچه ۲ متری', percent: 6, isActive: true),
        DeductionItem(id: 'alley_4m', label: 'کوچه ۴ متری', percent: 4, isActive: true),
        DeductionItem(id: 'alley_6m', label: 'کوچه ۶ متری', percent: 2, isActive: true),
        DeductionItem(id: 'north_facing', label: 'شمالی', percent: 0),
        DeductionItem(id: 'parking', label: 'پارکینگ', percent: 0),
        DeductionItem(id: 'elevator', label: 'آسانسور', percent: 0),
        DeductionItem(id: 'unit_count', label: 'تعداد واحد', percent: 0),
        DeductionItem(id: 'building_age', label: 'سن ساختمان', percent: 0),
        DeductionItem(id: 'facilities', label: 'نصبیات', percent: 0),
        DeductionItem(id: 'terrace', label: 'تراس', percent: 0),
        DeductionItem(id: 'balcony', label: 'بالکن', percent: 0),
      ];

  static Future<List<DeductionItem>> loadDeductions() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_deductionsKey);
    if (raw == null) return defaults();
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.whereType<Map<String, dynamic>>().map(DeductionItem.fromJson).toList();
    } catch (_) {
      return defaults();
    }
  }

  static Future<void> saveDeductions(List<DeductionItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_deductionsKey, jsonEncode(items.map((i) => i.toJson()).toList()));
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

String normalizeDigits(String value) {
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  var result = value;
  for (var i = 0; i < 10; i++) {
    result = result.replaceAll(persian[i], '$i').replaceAll(arabic[i], '$i');
  }
  return result.replaceAll(',', '').replaceAll('٬', '').replaceAll('٫', '.').trim();
}

double? parseNumber(String value) => double.tryParse(normalizeDigits(value));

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

// Persian Number to Words Converter
String numberToPersianWords(num value) {
  if (value == 0) return 'صفر';
  final n = value.round();
  if (n < 0) return 'منفی ${numberToPersianWords(-n)}';

  const ones = ['', 'یک', 'دو', 'سه', 'چهار', 'پنج', 'شش', 'هفت', 'هشت', 'نه'];
  const teens = ['ده', 'یازده', 'دوازده', 'سیزده', 'چهارده', 'پانزده', 'شانزده', 'هفده', 'هجده', 'نوزده'];
  const tens = ['', '', 'بیست', 'سی', 'چهل', 'پنجاه', 'شصت', 'هفتاد', 'هشتاد', 'نود'];
  const hundreds = ['', 'یکصد', 'دویست', 'سیصد', 'چهارصد', 'پانصد', 'ششصد', 'هفتصد', 'هشتصد', 'نهصد'];
  const scales = ['', 'هزار', 'میلیون', 'میلیارد', 'تریلیون'];

  String convertChunk(int num) {
    if (num == 0) return '';
    var parts = <String>[];
    int h = num ~/ 100;
    int rem = num % 100;
    int t = rem ~/ 10;
    int o = rem % 10;

    if (h > 0) parts.add(hundreds[h]);
    if (rem >= 10 && rem <= 19) {
      parts.add(teens[rem - 10]);
    } else {
      if (t > 0) parts.add(tens[t]);
      if (o > 0) parts.add(ones[o]);
    }
    return parts.join(' و ');
  }

  var chunks = <String>[];
  var tempN = n;
  var scaleIdx = 0;

  while (tempN > 0) {
    int chunk = tempN % 1000;
    if (chunk > 0) {
      String chunkStr = convertChunk(chunk);
      if (scaleIdx > 0) {
        chunkStr += ' ${scales[scaleIdx]}';
      }
      chunks.insert(0, chunkStr);
    }
    tempN ~/= 1000;
    scaleIdx++;
  }

  return chunks.join(' و ');
}

class ThousandsSeparatorFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    if (newValue.text.isEmpty) {
      return newValue;
    }
    final normalized = normalizeDigits(newValue.text);
    if (double.tryParse(normalized) == null) {
      return oldValue;
    }
    // Handle decimals if present
    if (normalized.contains('.')) {
      final parts = normalized.split('.');
      final intPart = int.tryParse(parts[0]) ?? 0;
      final formattedInt = money(intPart);
      final newText = '$formattedInt.${parts[1]}';
      return TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: newText.length),
      );
    } else {
      final intVal = int.tryParse(normalized) ?? 0;
      final newText = money(intVal);
      return TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: newText.length),
      );
    }
  }
}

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
        appBar: AppBar(title: const Text('ارزیابی ملک')),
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

class CalculationScreen extends StatefulWidget {
  const CalculationScreen({super.key});

  @override
  State<CalculationScreen> createState() => _CalculationScreenState();
}

class _CalculationScreenState extends State<CalculationScreen> {
  final _basePriceCtrl = TextEditingController();
  final _areaCtrl = TextEditingController();
  final _manualCtrl = TextEditingController(text: '0');
  List<DeductionItem> _items = [];
  bool _loading = true;
  String? _error;
  String _reportText = '';
  double? _baseTotal;
  double? _finalTotal;
  double _deductionPercent = 0;
  late final Future<AppProfile> _profileFuture;
  AppProfile? _profile;

  @override
  void initState() {
    super.initState();
    _profileFuture = StorageHelper.loadProfile().then((p) {
      if (mounted) setState(() => _profile = p);
      return p;
    });
    _loadItems();
    _basePriceCtrl.addListener(() => setState(() {}));
    _areaCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _basePriceCtrl.dispose();
    _areaCtrl.dispose();
    _manualCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadItems() async {
    try {
      final items = await StorageHelper.loadDeductions();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  double get _rawDeduction =>
      _items.where((i) => i.isActive).fold<double>(0, (s, i) => s + i.percent) + (parseNumber(_manualCtrl.text) ?? 0);

  double get _totalDeduction => _rawDeduction.clamp(0, 100).toDouble();

  Future<void> _persistItems() async {
    await StorageHelper.saveDeductions(_items);
  }

  Future<void> _editDeductions() async {
    final edited = await showDialog<List<DeductionItem>>(
      context: context,
      builder: (_) => DeductionEditorDialog(items: _items.map((e) => e.copy()).toList()),
    );
    if (edited == null || !mounted) return;
    setState(() {
      _items = edited;
      _reportText = '';
    });
    await _persistItems();
  }

  void _calculate() {
    final base = parseNumber(_basePriceCtrl.text);
    final area = parseNumber(_areaCtrl.text);
    final manual = parseNumber(_manualCtrl.text) ?? 0;
    if (base == null || base <= 0) {
      setState(() => _error = 'قیمت پایه را به‌صورت عددی بزرگ‌تر از صفر وارد کنید.');
      return;
    }
    if (area == null || area <= 0) {
      setState(() => _error = 'مساحت را به‌صورت عددی بزرگ‌تر از صفر وارد کنید.');
      return;
    }
    if (manual < 0 || manual > 100) {
      setState(() => _error = 'کسورات دستی باید بین صفر تا ۱۰۰ درصد باشد.');
      return;
    }
    final total = base * area;
    final percent = _totalDeduction;
    setState(() {
      _error = null;
      _baseTotal = total;
      _deductionPercent = percent;
      _finalTotal = total * (1 - percent / 100);
      _reportText = '';
    });
  }

  void _generateReport() {
    if (_baseTotal == null || _finalTotal == null) {
      _calculate();
      if (_baseTotal == null || _finalTotal == null) return;
    }
    final base = parseNumber(_basePriceCtrl.text)!;
    final area = parseNumber(_areaCtrl.text)!;
    final buffer = StringBuffer()
      ..writeln('گزارش ارزیابی ملک')
      ..writeln('تاریخ: ${DateTime.now().toLocal().toString().substring(0, 16)}')
      ..writeln('نام کارشناس: ${_profile?.expertName ?? "-"}')
      ..writeln('تلفن: ${_profile?.expertPhone ?? "-"}')
      ..writeln('آدرس: ${_profile?.address ?? "-"}')
      ..writeln('------------------------------')
      ..writeln('قیمت پایه هر متر: ${money(base)} تومان')
      ..writeln('مساحت: ${area.toStringAsFixed(2)} متر مربع')
      ..writeln('ارزش پایه ملک: ${money(_baseTotal!)} تومان')
      ..writeln('------------------------------')
      ..writeln('کسورات اعمال‌شده:');
    for (final item in _items.where((e) => e.isActive)) {
      buffer.writeln('• ${item.label}: ${item.percent}%');
    }
    final manual = parseNumber(_manualCtrl.text) ?? 0;
    if (manual > 0) {
      buffer.writeln('• کسورات دستی: $manual%');
    }
    buffer
      ..writeln('مجموع کسورات: ${_deductionPercent.toStringAsFixed(1)}%')
      ..writeln('------------------------------')
      ..writeln('ارزش نهایی ملک: ${money(_finalTotal!)} تومان')
      ..writeln('(${numberToPersianWords(_finalTotal!.round())} تومان)')
      ..writeln('------------------------------')
      ..writeln('کلیه حقوق متعلق به شرکت توسعه بستر معاملات امن');

    setState(() => _reportText = buffer.toString());
  }

  Future<void> _copyReport() async {
    if (_reportText.isEmpty) _generateReport();
    if (_reportText.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: _reportText));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('گزارش در حافظه موقت کپی شد')));
  }

  Future<void> _shareReport() async {
    if (_reportText.isEmpty) _generateReport();
    if (_reportText.isEmpty) return;
    await Share.share(_reportText);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final baseVal = parseNumber(_basePriceCtrl.text) ?? 0;
    final areaVal = parseNumber(_areaCtrl.text) ?? 0;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('اطلاعات ملک', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _basePriceCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩٬,]')),
                      ThousandsSeparatorFormatter(),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'قیمت پایه (تومان در هر متر مربع)',
                      prefixIcon: Icon(Icons.attach_money),
                    ),
                  ),
                  if (baseVal > 0) ...[
                    const SizedBox(height: 6),
                    Text(
                      'معادل حروف: ${numberToPersianWords(baseVal.round())} تومان',
                      style: TextStyle(fontSize: 12, color: Colors.grey[700], fontWeight: FontWeight.w500),
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextField(
                    controller: _areaCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩٬,.]')),
                      ThousandsSeparatorFormatter(),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'مساحت (متر مربع)',
                      prefixIcon: Icon(Icons.square_foot_outlined),
                    ),
                  ),
                  if (areaVal > 0) ...[
                    const SizedBox(height: 6),
                    Text(
                      'معادل حروف: ${numberToPersianWords(areaVal.round())} متر مربع',
                      style: TextStyle(fontSize: 12, color: Colors.grey[700], fontWeight: FontWeight.w500),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.between,
                    children: [
                      const Text('کسورات', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      TextButton.icon(
                        onPressed: _editDeductions,
                        icon: const Icon(Icons.tune, size: 18),
                        label: const Text('مدیریت'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'مجموع کسورات انتخاب‌شده: ${_totalDeduction.toStringAsFixed(1)}%',
                    style: const TextStyle(fontWeight: FontWeight.w500, color: Colors.blueGrey),
                  ),
                  const Divider(height: 24),
                  ..._items.map((item) => CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(item.label),
                        subtitle: Text('${item.percent.toStringAsFixed(1)}٪'),
                        value: item.isActive,
                        onChanged: (val) => setState(() => item.isActive = val ?? false),
                      )),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _calculate,
            style: FilledButton.styleFrom(padding: const EdgeInsets.all(16)),
            icon: const Icon(Icons.calculate),
            label: const Text('محاسبه ارزش ملک', style: TextStyle(fontSize: 16)),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ],
          if (_baseTotal != null && _finalTotal != null) ...[
            const SizedBox(height: 16),
            Card(
              color: const Color(0xFFE8F1F5),
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('نتایج ارزیابی', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF245B78))),
                    const Divider(height: 20),
                    Text('ارزش پایه ملک: ${money(_baseTotal!)} تومان'),
                    const SizedBox(height: 6),
                    Text('مجموع کسورات: ${_deductionPercent.toStringAsFixed(1)}%'),
                    const SizedBox(height: 6),
                    Text('ارزش نهایی ملک: ${money(_finalTotal!)} تومان', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 4),
                    Text('(${numberToPersianWords(_finalTotal!.round())} تومان)', style: TextStyle(fontSize: 12, color: Colors.grey[800])),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _copyReport,
                            icon: const Icon(Icons.copy),
                            label: const Text('کپی گزارش'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _shareReport,
                            icon: const Icon(Icons.share),
                            label: const Text('اشتراک‌گذاری'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (_reportText.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFDCE3E8)),
                ),
                child: SelectableText(_reportText, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
              ),
            ],
          ],
          const SizedBox(height: 24),
          const Center(
            child: Text(
              'کلیه حقوق متعلق به شرکت توسعه بستر معاملات امن',
              style: TextStyle(fontSize: 11, color: Colors.grey),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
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
  AppProfile _profile = AppProfile();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await StorageHelper.loadProfile();
    if (!mounted) return;
    setState(() {
      _profile = p;
      _nameCtrl.text = p.expertName;
      _phoneCtrl.text = p.expertPhone;
      _addressCtrl.text = p.address;
    });
  }

  Future<void> _pickLogo() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery);
    if (image == null) return;
    final dir = await getApplicationDocumentsDirectory();
    final savedPath = '${dir.path}/logo_${DateTime.now().millisecondsSinceEpoch}.jpg';
    await File(image.path).copy(savedPath);
    setState(() => _profile.logoPath = savedPath);
  }

  Future<void> _saveProfile() async {
    setState(() => _saving = true);
    _profile.expertName = _nameCtrl.text.trim();
    _profile.expertPhone = _phoneCtrl.text.trim();
    _profile.address = _addressCtrl.text.trim();
    await StorageHelper.saveProfile(_profile);
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('پروفایل با موفقیت ذخیره شد')));
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: GestureDetector(
            onTap: _pickLogo,
            child: CircleAvatar(
              radius: 50,
              backgroundColor: const Color(0xFF245B78).withOpacity(0.1),
              backgroundImage: _profile.logoPath != null ? FileImage(File(_profile.logoPath!)) : null,
              child: _profile.logoPath == null
                  ? const Icon(Icons.add_a_photo, size: 32, color: Color(0xFF245B78))
                  : null,
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Center(child: Text('برای انتخاب لوگو روی تصویر بالا بزنید', style: TextStyle(fontSize: 12, color: Colors.grey))),
        const SizedBox(height: 24),
        TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'نام و نام خانوادگی کارشناس')),
        const SizedBox(height: 12),
        TextField(controller: _phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'تلفن تماس')),
        const SizedBox(height: 12),
        TextField(controller: _addressCtrl, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'آدرس دفتر')),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _saving ? null : _saveProfile,
          icon: const Icon(Icons.save),
          label: Text(_saving ? 'در حال ذخیره...' : 'ذخیره پروفایل'),
        ),
        const SizedBox(height: 32),
        const Center(
          child: Text(
            'کلیه حقوق متعلق به شرکت توسعه بستر معاملات امن',
            style: TextStyle(fontSize: 11, color: Colors.grey),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}

class DeductionEditorDialog extends StatefulWidget {
  final List<DeductionItem> items;
  const DeductionEditorDialog({super.key, required this.items});

  @override
  State<DeductionEditorDialog> createState() => _DeductionEditorDialogState();
}

class _DeductionEditorDialogState extends State<DeductionEditorDialog> {
  late List<DeductionItem> _items;

  @override
  void initState() {
    super.initState();
    _items = widget.items;
  }

  Future<void> _editItem(DeductionItem item) async {
    final nameCtrl = TextEditingController(text: item.label);
    final percentCtrl = TextEditingController(text: item.percent.toString());
    
    final result = await showDialog<(String, double)>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(item.label.isEmpty ? 'افزودن کسر جدید' : 'ویرایش کسر'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, autofocus: true, decoration: const InputDecoration(labelText: 'عنوان کسر')),
            const SizedBox(height: 12),
            TextField(
              controller: percentCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩٫.]'))],
              decoration: const InputDecoration(labelText: 'درصد کسر'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          FilledButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              final percent = parseNumber(percentCtrl.text);
              if (name.isEmpty || percent == null || percent < 0 || percent > 100) return;
              Navigator.pop(ctx, (name, percent));
            },
            child: const Text('ذخیره'),
          ),
        ],
      ),
    );
    
    nameCtrl.dispose();
    percentCtrl.dispose();
    
    if (result == null || !mounted) return;
    setState(() {
      item.label = result.$1;
      item.percent = result.$2;
    });
  }

  Future<void> _addItem() async {
    final newItem = DeductionItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      label: '',
      percent: 0,
    );
    await _editItem(newItem);
    if (newItem.label.isNotEmpty && mounted) {
      setState(() => _items.add(newItem));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('مدیریت کسورات'),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView(
          shrinkWrap: true,
          children: _items.map((item) => ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Checkbox(
              value: item.isActive,
              onChanged: (val) => setState(() => item.isActive = val ?? false),
            ),
            title: Text(item.label),
            subtitle: Text('${item.percent.toStringAsFixed(1)}٪'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'ویرایش',
                  onPressed: () => _editItem(item),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'حذف',
                  onPressed: () => setState(() => _items.removeWhere((e) => e.id == item.id)),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          )).toList(),
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: _addItem,
          icon: const Icon(Icons.add),
          label: const Text('افزودن مورد'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _items),
          child: const Text('ثبت تغییرات'),
        ),
      ],
    );
  }
}
