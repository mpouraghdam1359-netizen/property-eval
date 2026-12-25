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
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(DeductionItem.fromJson)
          .toList();
    } catch (_) {
      return defaults();
    }
  }

  static Future<void> saveDeductions(List<DeductionItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _deductionsKey,
      jsonEncode(items.map((item) => item.toJson()).toList()),
    );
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

  @override
  void initState() {
    super.initState();
    _profileFuture = StorageHelper.loadProfile();
    _loadItems();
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
      _items.where((item) => item.isActive).fold<double>(0, (sum, item) => sum + item.percent) +
      (parseNumber(_manualCtrl.text) ?? 0);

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
    
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      setState(() {
        _items = edited;
        _reportText = '';
      });
      await _persistItems();
    });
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
      ..writeln('نام کارشناس: ${_profileName()}')
      ..writeln('تلفن: ${_profilePhone()}')
      ..writeln('آدرس: ${_profileAddress()}')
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
    if (manual > 0) buffer.writeln('• کسورات دستی: $manual%');
    buffer
      ..writeln('مجموع کسورات مؤثر: ${_deductionPercent.toStringAsFixed(1)}%')
      ..writeln('قیمت نهایی برآوردی: ${money(_finalTotal!)} تومان')
      ..writeln('------------------------------')
      ..writeln('این گزارش برآورد محاسباتی است و جایگزین کارشناسی رسمی نیست.');
    setState(() => _reportText = buffer.toString());
  }

  String _profileName() => _profile?.expertName.isNotEmpty == true ? _profile!.expertName : 'ثبت نشده';
  String _profilePhone() => _profile?.expertPhone.isNotEmpty == true ? _profile!.expertPhone : 'ثبت نشده';
  String _profileAddress() => _profile?.address.isNotEmpty == true ? _profile!.address : 'ثبت نشده';
  AppProfile? _profile;

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return FutureBuilder<AppProfile>(
      future: _profileFuture,
      builder: (context, snapshot) {
        if (snapshot.hasData) _profile = snapshot.data;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _sectionCard(
              title: 'اطلاعات ملک',
              child: Column(children: [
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
              title: 'کسورات',
              trailing: TextButton.icon(onPressed: _editDeductions, icon: const Icon(Icons.tune), label: const Text('مدیریت')),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('مجموع کسورات انتخاب‌شده: ${_totalDeduction.toStringAsFixed(1)}٪', style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                ..._items.map((item) => CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(item.label),
                  subtitle: Text('${item.percent.toStringAsFixed(1)}٪'),
                  value: item.isActive,
                  onChanged: (value) => setState(() {
                    item.isActive = value ?? false;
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
                  decoration: const InputDecoration(labelText: 'کسورات دستی (درصد)', helperText: 'مجموع کسورات در محاسبه حداکثر ۱۰۰٪ در نظر گرفته می‌شود.'),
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
    );
  }

  Widget _sectionCard({required String title, required Widget child, Widget? trailing}) => Card(
        elevation: 0,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))), if (trailing != null) trailing]),
            const SizedBox(height: 12),
            child,
          ]),
        ),
      );

  Widget _resultRow(String label, String value, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [Expanded(child: Text(label, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal))), Text(value, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.w600, fontSize: bold ? 17 : 14))]),
      );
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
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final profile = await StorageHelper.loadProfile();
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _nameCtrl.text = profile.expertName;
      _phoneCtrl.text = profile.expertPhone;
      _addressCtrl.text = profile.address;
      _loading = false;
    });
  }

  Future<void> _saveProfile() async {
    setState(() => _saving = true);
    _profile
      ..expertName = _nameCtrl.text.trim()
      ..expertPhone = _phoneCtrl.text.trim()
      ..address = _addressCtrl.text.trim();
    try {
      await StorageHelper.saveProfile(_profile);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اطلاعات پروفایل ذخیره شد.')));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ذخیره اطلاعات انجام نشد؛ دوباره تلاش کنید.')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickLogo() async {
    try {
      final image = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 90, maxWidth: 1600);
      if (image == null) return;
      final dir = await getApplicationDocumentsDirectory();
      final extension = image.name.contains('.') ? image.name.split('.').last : 'jpg';
      final destination = '${dir.path}/expert_logo_${DateTime.now().millisecondsSinceEpoch}.$extension';
      await image.saveTo(destination);
      _profile.logoPath = destination;
      await StorageHelper.saveProfile(_profile);
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('انتخاب یا ذخیره لوگو انجام نشد.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final hasLogo = _profile.logoPath != null && File(_profile.logoPath!).existsSync();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(elevation: 0, child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            CircleAvatar(
              radius: 42,
              backgroundColor: const Color(0xFFE5EDF1),
              backgroundImage: hasLogo ? FileImage(File(_profile.logoPath!)) : null,
              child: hasLogo ? null : const Icon(Icons.person, size: 42, color: Color(0xFF245B78)),
            ),
            const SizedBox(height: 10),
            Text(_nameCtrl.text.isEmpty ? 'پروفایل کارشناس' : _nameCtrl.text, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
            TextButton.icon(onPressed: _pickLogo, icon: const Icon(Icons.image_outlined), label: const Text('انتخاب یا تغییر لوگو')),
          ]),
        )),
        const SizedBox(height: 12),
        TextField(controller: _nameCtrl, textInputAction: TextInputAction.next, decoration: const InputDecoration(labelText: 'نام کارشناس')),
        const SizedBox(height: 12),
        TextField(controller: _phoneCtrl, keyboardType: TextInputType.phone, textInputAction: TextInputAction.next, decoration: const InputDecoration(labelText: 'تلفن تماس')),
        const SizedBox(height: 12),
        TextField(controller: _addressCtrl, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'آدرس دفتر یا کارشناس')),
        const SizedBox(height: 16),
        FilledButton.icon(onPressed: _saving ? null : _saveProfile, icon: const Icon(Icons.save_outlined), label: Text(_saving ? 'در حال ذخیره...' : 'ذخیره پروفایل')),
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
    
    final result = await showDialog<MapEntry<String, double>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(item.label.isEmpty ? 'افزودن کسر' : 'ویرایش کسر'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nameCtrl, autofocus: true, decoration: const InputDecoration(labelText: 'عنوان کسر')),
          const SizedBox(height: 10),
          TextField(controller: percentCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩٫.]'))], decoration: const InputDecoration(labelText: 'درصد کسر')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('انصراف')),
          FilledButton(onPressed: () {
            final name = nameCtrl.text.trim();
            final percent = parseNumber(percentCtrl.text);
            if (name.isEmpty || percent == null || percent < 0 || percent > 100) return;
            Navigator.pop(context, MapEntry(name, percent));
          }, child: const Text('ذخیره')),
        ],
      ),
    );
    nameCtrl.dispose();
    percentCtrl.dispose();
    if (result == null) return;
    setState(() {
      item.label = result.key;
      item.percent = result.value;
    });
  }

  Future<void> _addItem() async {
    final item = DeductionItem(id: DateTime.now().microsecondsSinceEpoch.toString(), label: '', percent: 0);
    await _editItem(item);
    if (item.label.isNotEmpty && mounted) setState(() => _items.add(item));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const TestTitleWidget('مدیریت کسورات'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: _items.map((item) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Checkbox(value: item.isActive, onChanged: (value) => setState(() => item.isActive = value ?? false)),
              title: Text(item.label),
              subtitle: Text('${item.percent.toStringAsFixed(1)}٪'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(tooltip: 'ویرایش', onPressed: () => _editItem(item), icon: const Icon(Icons.edit_outlined)),
                IconButton(tooltip: 'حذف', onPressed: () => setState(() => _items.removeWhere((e) => e.id == item.id)), icon: const Icon(Icons.delete_outline)),
              ]),
            )).toList(),
          ),
        ),
        actions: [
          TextButton.icon(onPressed: _addItem, icon: const Icon(Icons.add), label: const Text('افزودن مورد')),
          FilledButton(onPressed: () => Navigator.pop(context, _items), child: const Text('ثبت تغییرات')),
        ],
      );
}

class TestTitleWidget extends StatelessWidget {
  final String text;
  const TestTitleWidget(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Text(text);
}
