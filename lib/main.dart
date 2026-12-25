import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:image_picker/image_picker.dart';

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
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blueGrey),
        useMaterial3: true,
        fontFamily: null, // استفاده از فونت پیش‌فرض سیستم
      ),
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox(),
        );
      },
      home: const MainScreen(),
    );
  }
}

// ================= MODELS =================

class DeductionItem {
  String id;
  String title;
  double percent;

  DeductionItem({
    required this.id,
    required this.title,
    required this.percent,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'percent': percent,
      };

  factory DeductionItem.fromJson(Map<String, dynamic> json) => DeductionItem(
        id: json['id'] ?? DateTime.now().toIso8601String(),
        title: json['title'] ?? '',
        percent: (json['percent'] as num?)?.toDouble() ?? 0.0,
      );
}

class AppProfile {
  String expertName;
  String expertPhone;
  String address;
  String logoPath;

  AppProfile({
    this.expertName = '',
    this.expertPhone = '',
    this.address = '',
    this.logoPath = '',
  });

  Map<String, dynamic> toJson() => {
        'expertName': expertName,
        'expertPhone': expertPhone,
        'address': address,
        'logoPath': logoPath,
      };

  factory AppProfile.fromJson(Map<String, dynamic> json) => AppProfile(
        expertName: json['expertName'] ?? '',
        expertPhone: json['expertPhone'] ?? '',
        address: json['address'] ?? '',
        logoPath: json['logoPath'] ?? '',
      );
}

// ================= STORAGE HELPER =================

class StorageHelper {
  static const String _deductionsKey = 'deductions_list_v2';
  static const String _profileKey = 'app_profile_v2';

  static List<DeductionItem> defaultDeductions = [
    DeductionItem(id: '1', title: 'قدمت بنا', percent: 10),
    DeductionItem(id: '2', title: 'نداشتن پایان‌کار / عدم خلاف', percent: 15),
    DeductionItem(id: '3', title: 'کیفیت مصالح و اسکلت', percent: 5),
    DeductionItem(id: '4', title: 'وضعیت معبر و دسترسی', percent: 5),
    DeductionItem(id: '5', title: 'تجهیزات و مشاعات (آسانسور، پارکینگ و...)', percent: 10),
    DeductionItem(id: '6', title: 'حریم‌های خاص (برق، گاز، رودخانه، حریم راه)', percent: 5),
    DeductionItem(id: '7', title: 'موقعیت قرارگیری واحد (طبقه، جهت، نورگیر)', percent: 5),
    DeductionItem(id: '8', title: 'کسر حقوقی / معارض احتمالی / سرقفلی', percent: 10),
  ];

  static Future<List<DeductionItem>> loadDeductions() async {
    final prefs = await SharedPreferences.getInstance();
    final String? data = prefs.getString(_deductionsKey);
    if (data == null) return defaultDeductions;
    try {
      final List decoded = jsonDecode(data);
      return decoded.map((e) => DeductionItem.fromJson(e)).toList();
    } catch (_) {
      return defaultDeductions;
    }
  }

  static Future<void> saveDeductions(List<DeductionItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    final String encoded = jsonEncode(items.map((e) => e.toJson()).toList());
    await prefs.setString(_deductionsKey, encoded);
  }

  static Future<AppProfile> loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final String? data = prefs.getString(_profileKey);
    if (data == null) return AppProfile();
    try {
      return AppProfile.fromJson(jsonDecode(data));
    } catch (_) {
      return AppProfile();
    }
  }

  static Future<void> saveProfile(AppProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_profileKey, jsonEncode(profile.toJson()));
  }
}

// ================= UTILITIES =================

String money(double val) {
  if (val.isNaN || val.isInfinite) return '۰';
  final int rounded = val.round();
  final String str = rounded.abs().toString();
  final reg = RegExp(r'\B(?=(\d{3})+(?!\d))');
  final formatted = str.replaceAllMapped(reg, (match) => ',');
  return (rounded < 0 ? '-' : '') + formatted;
}

double? parseNumber(String text) {
  if (text.trim().isEmpty) return null;
  String cleaned = text
      .replaceAll(',', '')
      .replaceAll('٬', '')
      .replaceAll('٫', '.')
      .replaceAll('۰', '0')
      .replaceAll('۱', '1')
      .replaceAll('۲', '2')
      .replaceAll('۳', '3')
      .replaceAll('۴', '4')
      .replaceAll('۵', '5')
      .replaceAll('۶', '6')
      .replaceAll('۷', '7')
      .replaceAll('۸', '8')
      .replaceAll('۹', '9');
  return double.tryParse(cleaned);
}

class ThousandsSeparatorFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    if (newValue.text.isEmpty) {
      return newValue.copyWith(text: '');
    }
    final cleanText = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanText.isEmpty) {
      return const TextEditingValue(text: '', selection: TextSelection.collapsed(offset: 0));
    }
    final number = int.tryParse(cleanText);
    if (number == null) return newValue;

    final reg = RegExp(r'\B(?=(\d{3})+(?!\d))');
    final formatted = cleanText.replaceAllMapped(reg, (match) => ',');

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

// تبدیل عدد به حروف فارسی
String numberToPersianWords(dynamic input) {
  if (input == null) return '';
  int number = 0;
  if (input is int) {
    number = input;
  } else if (input is double) {
    number = input.round();
  } else {
    number = int.tryParse(input.toString().replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
  }

  if (number == 0) return 'صفر تومان';

  const ones = ['', 'یک', 'دو', 'سه', 'چهار', 'پنج', 'شش', 'هفت', 'هشت', 'نه'];
  const teens = ['ده', 'یازده', 'دوازده', 'سیزده', 'چهارده', 'پانزده', 'شانزده', 'هفده', 'هجده', 'نوزده'];
  const tens = ['', '', 'بیست', 'سی', 'چهل', 'پنجاه', 'شصت', 'هفتاد', 'هشتاد', 'نود'];
  const hundreds = ['', 'صد', 'دویست', 'سیصد', 'چهارصد', 'پانصد', 'ششصد', 'هفتصد', 'هشتصد', 'نهصد'];
  const scales = ['', 'هزار', 'میلیون', 'میلیارد', 'تریلیون'];

  String convertLessThanOneThousand(int n) {
    if (n == 0) return '';
    String res = '';
    int h = n ~/ 100;
    int rem = n % 100;
    if (h > 0) {
      res += hundreds[h];
      if (rem > 0) res += ' و ';
    }
    if (rem >= 10 && rem <= 19) {
      res += teens[rem - 10];
    } else {
      int t = rem ~/ 10;
      int o = rem % 10;
      if (t > 0) {
        res += tens[t];
        if (o > 0) res += ' و ';
      }
      if (o > 0) {
        res += ones[o];
      }
    }
    return res;
  }

  String result = '';
  int scaleIndex = 0;
  int tempNum = number.abs();

  while (tempNum > 0) {
    int chunk = tempNum % 1000;
    if (chunk > 0) {
      String chunkStr = convertLessThanOneThousand(chunk);
      String scaleStr = scales[scaleIndex];
      String part = chunkStr + (scaleStr.isNotEmpty ? ' $scaleStr' : '');
      if (result.isNotEmpty) {
        result = '$part و $result';
      } else {
        result = part;
      }
    }
    tempNum ~/= 1000;
    scaleIndex++;
  }

  return (number < 0 ? 'منفی ' : '') + result + ' تومان';
}

// ================= MAIN SCREEN (BOTTOM NAV) =================

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [
    CalculationScreen(),
    DeductionManagementScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Expanded(child: _screens[_currentIndex]),
          // متن ریز و زیبا با حقوق مالکیت
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
            color: Colors.grey.shade100,
            width: double.infinity,
            child: const Text(
              'کلیه حقوق متعلق به شرکت توسعه بستر معاملات امن (طراحی و پیاده‌سازی واحد فنی)',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10, color: Colors.black54),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.calculate_outlined),
            label: 'محاسبه ارزیابی',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.playlist_add_check_rounded),
            label: 'مدیریت کسورات',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline_rounded),
            label: 'پروفایل کارشناس',
          ),
        ],
      ),
    );
  }
}

// ================= SCREEN 1: CALCULATION =================

class CalculationScreen extends StatefulWidget {
  const CalculationScreen({super.key});

  @override
  State<CalculationScreen> createState() => _CalculationScreenState();
}

class _CalculationScreenState extends State<CalculationScreen> {
  final _basePriceCtrl = TextEditingController();
  final _areaCtrl = TextEditingController();
  final _manualDeductionCtrl = TextEditingController();

  List<DeductionItem> _deductions = [];
  final Map<String, bool> _selectedDeductions = {};

  late final Future<AppProfile> _profileFuture;
  AppProfile? _profile;

  bool _loading = true;
  double _deductionPercent = 0.0;
  double? _finalTotal;
  String _reportText = '';

  @override
  void initState() {
    super.initState();
    _profileFuture = StorageHelper.loadProfile();
    _loadData();
    _basePriceCtrl.addListener(_calculate);
    _areaCtrl.addListener(_calculate);
    _manualDeductionCtrl.addListener(_calculate);
  }

  @override
  void dispose() {
    _basePriceCtrl.dispose();
    _areaCtrl.dispose();
    _manualDeductionCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final list = await StorageHelper.loadDeductions();
    final profile = await StorageHelper.loadProfile();
    if (!mounted) return;
    setState(() {
      _deductions = list;
      _profile = profile;
      for (var item in list) {
        _selectedDeductions[item.id] = false;
      }
      _loading = false;
    });
    _calculate();
  }

  void _calculate() {
    final basePrice = parseNumber(_basePriceCtrl.text) ?? 0;
    final area = parseNumber(_areaCtrl.text) ?? 0;
    final manual = parseNumber(_manualDeductionCtrl.text) ?? 0;

    double activePercent = 0;
    for (var item in _deductions) {
      if (_selectedDeductions[item.id] == true) {
        activePercent += item.percent;
      }
    }
    activePercent += manual;
    if (activePercent > 100) activePercent = 100;
    if (activePercent < 0) activePercent = 0;

    final gross = basePrice * area;
    final discountAmount = gross * (activePercent / 100);
    final net = gross - discountAmount;

    setState(() {
      _deductionPercent = activePercent;
      _finalTotal = net > 0 ? net : 0;
    });
  }

  void _generateReport() {
    final basePrice = parseNumber(_basePriceCtrl.text) ?? 0;
    final area = parseNumber(_areaCtrl.text) ?? 0;
    final gross = basePrice * area;

    final buffer = StringBuffer();
    buffer.writeln('=== گزارش ارزیابی رسمی ملک ===');
    buffer.writeln('تاریخ: ${DateTime.now().toLocal().toString().substring(0, 10)}');
    buffer.writeln('کارشناس: ${_profile?.expertName.isNotEmpty == true ? _profile!.expertName : 'ثبت نشده'}');
    buffer.writeln('شماره تماس: ${_profile?.expertPhone.isNotEmpty == true ? _profile!.expertPhone : 'ثبت نشده'}');
    buffer.writeln('آدرس دفتر: ${_profile?.address.isNotEmpty == true ? _profile!.address : 'ثبت نشده'}');
    buffer.writeln('------------------------------');
    buffer.writeln('قیمت پایه واحد: ${money(basePrice)} تومان');
    buffer.writeln('مساحت: ${money(area)} مترمربع');
    buffer.writeln('ارزش ناخالص: ${money(gross)} تومان');
    buffer.writeln('------------------------------');
    buffer.writeln('کسورات اعمال شده:');
    for (var item in _deductions) {
      if (_selectedDeductions[item.id] == true) {
        buffer.writeln('• ${item.title} (${item.percent}%)');
      }
    }
    final manual = parseNumber(_manualDeductionCtrl.text) ?? 0;
    if (manual > 0) buffer.writeln('• کسورات دستی: $manual%');
    buffer
      ..writeln('مجموع کسورات مؤثر: ${_deductionPercent.toStringAsFixed(1)}%')
      ..writeln('قیمت نهایی برآوردی: ${money(_finalTotal!)} تومان')
      ..writeln('------------------------------')
      ..writeln('این گزارش برآورد محاسباتی است و جایگزین کارشناسی رسمی نیست.')
      ..writeln('کلیه حقوق متعلق به شرکت توسعه بستر معاملات امن می‌باشد.');

    setState(() => _reportText = buffer.toString());
  }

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
              child: Column(
                children: [
                  TextField(
                    controller: _basePriceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩٬,٫.]'))
                    ],
                    decoration: const InputDecoration(
                      labelText: 'قیمت پایه هر متر (تومان)',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.attach_money),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      numberToPersianWords(parseNumber(_basePriceCtrl.text)),
                      style: const TextStyle(fontSize: 12, color: Colors.blueGrey, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _areaCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩٬,٫.]'))
                    ],
                    decoration: const InputDecoration(
                      labelText: 'مساحت (مترمربع)',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.square_foot),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      numberToPersianWords(parseNumber(_areaCtrl.text))
                          .replaceAll('تومان', 'مترمربع'),
                      style: const TextStyle(fontSize: 12, color: Colors.blueGrey, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _sectionCard(
              title: 'انتخاب کسورات و عوامل مؤثر',
              child: Column(
                children: [
                  ..._deductions.map((item) {
                    final isChecked = _selectedDeductions[item.id] ?? false;
                    return CheckboxListTile(
                      title: Text(item.title),
                      subtitle: Text('درصد کاهش: ${item.percent}%'),
                      value: isChecked,
                      onChanged: (val) {
                        setState(() {
                          _selectedDeductions[item.id] = val ?? false;
                        });
                        _calculate();
                      },
                    );
                  }),
                  const Divider(),
                  TextField(
                    controller: _manualDeductionCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'کسورات دستی اضافی (درصد)',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.percent),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Card(
              color: Colors.blueGrey.shade50,
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const Text('نتیجه محاسبه برآورد', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('مجموع کسورات:'),
                        Text('${_deductionPercent.toStringAsFixed(1)} %', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('قیمت نهایی ارزیابی:'),
                        Text(
                          '${money(_finalTotal ?? 0)} تومان',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.indigo),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        numberToPersianWords(_finalTotal),
                        style: const TextStyle(fontSize: 13, color: Colors.indigo, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: () {
                        _generateReport();
                        showDialog(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('گزارش نهایی ارزیابی'),
                            content: SingleChildScrollView(child: Text(_reportText)),
                            actions: [
                              TextButton(
                                onPressed: () {
                                  Share.share(_reportText);
                                },
                                child: const Text('اشتراک‌گذاری'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('بستن'),
                              ),
                            ],
                          ),
                        );
                      },
                      icon: const Icon(Icons.print_outlined),
                      label: const Text('مشاهده و اشتراک‌گذاری گزارش رسمی'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _sectionCard({required String title, required Widget child}) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.blueGrey)),
            const Divider(),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}

// ================= SCREEN 2: DEDUCTION MANAGEMENT =================

class DeductionManagementScreen extends StatefulWidget {
  const DeductionManagementScreen({super.key});

  @override
  State<DeductionManagementScreen> createState() => _DeductionManagementScreenState();
}

class _DeductionManagementScreenState extends State<DeductionManagementScreen> {
  List<DeductionItem> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  Future<void> _loadItems() async {
    final list = await StorageHelper.loadDeductions();
    if (!mounted) return;
    setState(() {
      _items = list;
      _loading = false;
    });
  }

  Future<void> _save() async {
    await StorageHelper.saveDeductions(_items);
  }

  void _addItem() async {
    final result = await showDialog<(String, double)>(
      context: context,
      builder: (context) => const DeductionEditorDialog(),
    );
    if (result != null) {
      setState(() {
        _items.add(DeductionItem(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          title: result.$1,
          percent: result.$2,
        ));
      });
      await _save();
    }
  }

  void _editItem(int index) async {
    final item = _items[index];
    final result = await showDialog<(String, double)>(
      context: context,
      builder: (context) => DeductionEditorDialog(
        initialTitle: item.title,
        initialPercent: item.percent,
      ),
    );
    if (result != null) {
      setState(() {
        _items[index].title = result.$1;
        _items[index].percent = result.$2;
      });
      await _save();
    }
  }

  void _deleteItem(int index) async {
    setState(() {
      _items.removeAt(index);
    });
    await _save();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    return Scaffold(
      appBar: AppBar(
        title: const Text('مدیریت کسورات و عوامل مؤثر'),
        actions: [
          IconButton(
            icon: const Icon(Icons.restore),
            tooltip: 'بازیابی پیش‌فرض‌ها',
            onPressed: () async {
              setState(() {
                _items = List.from(StorageHelper.defaultDeductions);
              });
              await _save();
            },
          ),
        ],
      ),
      body: ListView.builder(
        itemCount: _items.length,
        itemBuilder: (context, index) {
          final item = _items[index];
          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: ListTile(
              title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('درصد کاهش: ${item.percent}%'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit, color: Colors.blue),
                    onPressed: () => _editItem(index),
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addItem,
        icon: const Icon(Icons.add),
        label: const Text('افزودن مورد جدید'),
      ),
    );
  }
}

class DeductionEditorDialog extends StatefulWidget {
  final String? initialTitle;
  final double? initialPercent;

  const DeductionEditorDialog({super.key, this.initialTitle, this.initialPercent});

  @override
  State<DeductionEditorDialog> createState() => _DeductionEditorDialogState();
}

class _DeductionEditorDialogState extends State<DeductionEditorDialog> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _percentCtrl;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.initialTitle ?? '');
    _percentCtrl = TextEditingController(text: widget.initialPercent?.toString() ?? '');
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _percentCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initialTitle == null ? 'افزودن کسورات جدید' : 'ویرایش کسورات'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _titleCtrl,
            decoration: const InputDecoration(labelText: 'عنوان کسورات / عامل مؤثر', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _percentCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'درصد کاهش (%)', border: OutlineInputBorder()),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('انصراف'),
        ),
        ElevatedButton(
          onPressed: () {
            final title = _titleCtrl.text.trim();
            final percent = double.tryParse(_percentCtrl.text.trim()) ?? 0.0;
            if (title.isEmpty) return;
            Navigator.pop(context, (title, percent));
          },
          child: const Text('ذخیره'),
        ),
      ],
    );
  }
}

// ================= SCREEN 3: PROFILE =================

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();

  late final Future<AppProfile> _profileFuture;
  AppProfile _profile = AppProfile();
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _profileFuture = StorageHelper.loadProfile();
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
    _profile.expertName = _nameCtrl.text.trim();
    _profile.expertPhone = _phoneCtrl.text.trim();
    _profile.address = _addressCtrl.text.trim();
    try {
      await StorageHelper.saveProfile(_profile);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اطلاعات پروفایل ذخیره شد.')));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ذخیره اطلاعات انجام نشد.')));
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
      setState(() {
        _profile.logoPath = destination;
      });
      await StorageHelper.saveProfile(_profile);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('لوگو با موفقیت به‌روزرسانی شد.')));
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    return FutureBuilder<AppProfile>(
      future: _profileFuture,
      builder: (context, snapshot) {
        if (snapshot.hasData && _nameCtrl.text.isEmpty && _profile.expertName.isNotEmpty) {
          _nameCtrl.text = _profile.expertName;
          _phoneCtrl.text = _profile.expertPhone;
          _addressCtrl.text = _profile.address;
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: GestureDetector(
                onTap: _pickLogo,
                child: CircleAvatar(
                  radius: 50,
                  backgroundColor: Colors.grey.shade300,
                  backgroundImage: _profile.logoPath.isNotEmpty && File(_profile.logoPath).existsSync()
                      ? FileImage(File(_profile.logoPath))
                      : null,
                  child: _profile.logoPath.isEmpty || !File(_profile.logoPath).existsSync()
                      ? const Icon(Icons.business, size: 50, color: Colors.white)
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Center(child: Text('برای تغییر لوگوی اختصاصی روی تصویر بالا ضربه بزنید', style: TextStyle(fontSize: 12, color: Colors.grey))),
            const SizedBox(height: 24),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'نام و نام خانوادگی کارشناس', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'شماره تماس', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _addressCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'آدرس دفتر / محل کار', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _saving ? null : _saveProfile,
              icon: const Icon(Icons.save),
              label: Text(_saving ? 'در حال ذخیره...' : 'ذخیره مشخصات پروفایل'),
            ),
          ],
        );
      },
    );
  }
}
