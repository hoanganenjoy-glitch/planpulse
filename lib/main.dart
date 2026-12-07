import 'dart:convert';
import 'dart:math';
import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PlanPulseApp());
}

class PlanPulseApp extends StatelessWidget {
  const PlanPulseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PlanPulse',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('vi', 'VN')],
      locale: const Locale('vi', 'VN'),
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF10B981),
        textTheme: GoogleFonts.beVietnamProTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
      ),
      home: const PlanTrackerHome(),
    );
  }
}

class PlanItem {
  String id;
  String name;
  String icon;
  int colorValue;
  int targetDays;
  bool isMonthlyMode; // true = Theo từng tháng, false = Tổng cộng dồn
  List<String> selectedDates; // Định dạng YYYY-MM-DD

  PlanItem({
    required this.id,
    required this.name,
    required this.icon,
    required this.colorValue,
    required this.targetDays,
    required this.isMonthlyMode,
    required this.selectedDates,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'icon': icon,
    'colorValue': colorValue,
    'targetDays': targetDays,
    'isMonthlyMode': isMonthlyMode,
    'selectedDates': selectedDates,
  };

  factory PlanItem.fromJson(Map<String, dynamic> json) => PlanItem(
    id: json['id'],
    name: json['name'],
    icon: json['icon'] ?? '🌱',
    colorValue: json['colorValue'] ?? 0xFF10B981,
    targetDays: json['targetDays'] ?? 10,
    isMonthlyMode: json['isMonthlyMode'] ?? true,
    selectedDates: List<String>.from(json['selectedDates'] ?? []),
  );
}

class PlanTrackerHome extends StatefulWidget {
  const PlanTrackerHome({super.key});

  @override
  State<PlanTrackerHome> createState() => _PlanTrackerHomeState();
}

class _PlanTrackerHomeState extends State<PlanTrackerHome> {
  static const String _storageKey = 'planpulse_flutter_plans_v1';

  List<PlanItem> _plans = [];
  String? _activePlanId;
  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  bool _isLoading = true;

  late ConfettiController _confettiController;

  final List<String> _presetIcons = [
    '🌱',
    '🥗',
    '🏃',
    '📚',
    '🧘',
    '💧',
    '💪',
    '🎯',
    '✍️',
    '💰',
    '🚴',
    '🛌',
  ];

  final List<int> _presetColors = [
    0xFF10B981, // Emerald
    0xFF3B82F6, // Blue
    0xFF8B5CF6, // Violet
    0xFFF59E0B, // Amber
    0xFFEC4899, // Pink
    0xFF06B6D4, // Cyan
    0xFFEF4444, // Red
    0xFF6366F1, // Indigo
  ];

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(
      duration: const Duration(seconds: 4),
    );
    _loadPlans();
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  Future<void> _loadPlans() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);

    if (raw != null && raw.isNotEmpty) {
      final List<dynamic> decoded = jsonDecode(raw);
      _plans = decoded.map((e) => PlanItem.fromJson(e)).toList();
    }

    if (_plans.isEmpty) {
      final now = DateTime.now();
      final d1 = _formatDate(DateTime(now.year, now.month, 1));
      final d2 = _formatDate(DateTime(now.year, now.month, 15));
      _plans = [
        PlanItem(
          id: 'default_an_chay',
          name: 'Ăn chay',
          icon: '🌱',
          colorValue: 0xFF10B981,
          targetDays: 10,
          isMonthlyMode: true,
          selectedDates: [d1, d2],
        ),
      ];
      await _savePlans();
    }

    setState(() {
      _activePlanId = _plans.first.id;
      _isLoading = false;
    });
  }

  Future<void> _savePlans() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(_plans.map((e) => e.toJson()).toList());
    await prefs.setString(_storageKey, encoded);
  }

  PlanItem get _activePlan {
    return _plans.firstWhere(
      (p) => p.id == _activePlanId,
      orElse: () => _plans.first,
    );
  }

  String _formatDate(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  int _getCurrentCount(PlanItem plan) {
    if (!plan.isMonthlyMode) {
      return plan.selectedDates.length;
    }
    final prefix =
        '${_focusedMonth.year.toString().padLeft(4, '0')}-${_focusedMonth.month.toString().padLeft(2, '0')}-';
    return plan.selectedDates.where((d) => d.startsWith(prefix)).length;
  }

  void _toggleDate(DateTime date) {
    final plan = _activePlan;
    final dateStr = _formatDate(date);
    final prevCount = _getCurrentCount(plan);

    HapticFeedback.lightImpact();

    setState(() {
      if (plan.selectedDates.contains(dateStr)) {
        plan.selectedDates.remove(dateStr);
      } else {
        plan.selectedDates.add(dateStr);
      }
    });

    _savePlans();

    final newCount = _getCurrentCount(plan);
    if (prevCount < plan.targetDays && newCount >= plan.targetDays) {
      HapticFeedback.heavyImpact();
      _confettiController.play();
      _showCelebrationDialog(plan, newCount);
    }
  }

  void _showCelebrationDialog(PlanItem plan, int count) {
    final themeColor = Color(plan.colorValue);
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        contentPadding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: themeColor.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: Text('🏆', style: TextStyle(fontSize: 40)),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Chúc mừng hoàn thành!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: themeColor,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Bạn đã đạt $count/${plan.targetDays} ngày cho kế hoạch "${plan.name}". Tuyệt vời!',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                color: Color(0xFF475569),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      _confettiController.play();
                    },
                    icon: const Text('🎆'),
                    label: const Text('Pháo hoa'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      setState(() {
                        plan.targetDays += 5;
                      });
                      _savePlans();
                      Navigator.pop(ctx);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: themeColor,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Mục tiêu +5'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Đóng'),
            ),
          ],
        ),
      ),
    );
  }

  void _openPlanEditor({PlanItem? existingPlan}) {
    final isEditing = existingPlan != null;
    final nameController = TextEditingController(
      text: existingPlan?.name ?? '',
    );
    final targetController = TextEditingController(
      text: (existingPlan?.targetDays ?? 10).toString(),
    );
    String selectedIcon = existingPlan?.icon ?? _presetIcons.first;
    int selectedColor = existingPlan?.colorValue ?? _presetColors.first;
    bool isMonthlyMode = existingPlan?.isMonthlyMode ?? true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isEditing ? 'Chỉnh sửa kế hoạch' : 'Tạo kế hoạch mới',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: 'Tên kế hoạch (VD: Ăn chay, Đọc sách...)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: targetController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Số ngày mục tiêu',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Chế độ tính ngày:',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(
                        value: true,
                        label: Text('Theo từng tháng'),
                        icon: Icon(Icons.calendar_month),
                      ),
                      ButtonSegment(
                        value: false,
                        label: Text('Tổng cộng dồn'),
                        icon: Icon(Icons.all_inclusive),
                      ),
                    ],
                    selected: {isMonthlyMode},
                    onSelectionChanged: (val) {
                      setModalState(() => isMonthlyMode = val.first);
                    },
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Biểu tượng:',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _presetIcons.map((ic) {
                      final active = ic == selectedIcon;
                      return GestureDetector(
                        onTap: () => setModalState(() => selectedIcon = ic),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: active
                                ? Color(selectedColor).withOpacity(0.18)
                                : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: active
                                  ? Color(selectedColor)
                                  : Colors.transparent,
                              width: 2,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              ic,
                              style: const TextStyle(fontSize: 20),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Màu chủ đạo:',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    children: _presetColors.map((col) {
                      final active = col == selectedColor;
                      return GestureDetector(
                        onTap: () => setModalState(() => selectedColor = col),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Color(col),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: active ? Colors.black87 : Colors.white,
                              width: 2.5,
                            ),
                          ),
                          child: active
                              ? const Icon(
                                  Icons.check,
                                  color: Colors.white,
                                  size: 18,
                                )
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        final name = nameController.text.trim();
                        if (name.isEmpty) return;
                        final target =
                            int.tryParse(targetController.text.trim()) ?? 10;
                        final validTarget = target < 1 ? 1 : target;

                        setState(() {
                          if (isEditing) {
                            existingPlan.name = name;
                            existingPlan.icon = selectedIcon;
                            existingPlan.colorValue = selectedColor;
                            existingPlan.targetDays = validTarget;
                            existingPlan.isMonthlyMode = isMonthlyMode;
                          } else {
                            final newPlan = PlanItem(
                              id: 'plan_${DateTime.now().millisecondsSinceEpoch}',
                              name: name,
                              icon: selectedIcon,
                              colorValue: selectedColor,
                              targetDays: validTarget,
                              isMonthlyMode: isMonthlyMode,
                              selectedDates: [],
                            );
                            _plans.add(newPlan);
                            _activePlanId = newPlan.id;
                          }
                        });
                        _savePlans();
                        Navigator.pop(ctx);
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: Color(selectedColor),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        isEditing ? 'Lưu thay đổi' : 'Tạo kế hoạch',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _deleteCurrentPlan() {
    if (_plans.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cần giữ lại ít nhất 1 kế hoạch trong ứng dụng.'),
        ),
      );
      return;
    }
    final targetPlan = _activePlan;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa kế hoạch?'),
        content: Text(
          'Bạn có chắc chắn muốn xóa kế hoạch "${targetPlan.name}" và toàn bộ ngày đã đánh dấu?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              setState(() {
                _plans.removeWhere((p) => p.id == targetPlan.id);
                _activePlanId = _plans.first.id;
              });
              _savePlans();
              Navigator.pop(ctx);
            },
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final plan = _activePlan;
    final themeColor = Color(plan.colorValue);
    final currentCount = _getCurrentCount(plan);
    final progress = (currentCount / plan.targetDays).clamp(0.0, 1.0);
    final percentInt = ((currentCount / plan.targetDays) * 100).round();
    final isGoalReached = currentCount >= plan.targetDays;

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Scaffold(
          appBar: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: themeColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text('📅', style: TextStyle(fontSize: 18)),
                ),
                const SizedBox(width: 10),
                const Text(
                  'PlanPulse',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
                ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton.icon(
                  onPressed: () => _openPlanEditor(),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Kế hoạch mới'),
                  style: FilledButton.styleFrom(
                    backgroundColor: themeColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Thanh chọn các kế hoạch
                  SizedBox(
                    height: 44,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _plans.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (ctx, index) {
                        final item = _plans[index];
                        final selected = item.id == plan.id;
                        final c = Color(item.colorValue);
                        return ChoiceChip(
                          selected: selected,
                          label: Text('${item.icon} ${item.name}'),
                          selectedColor: c.withOpacity(0.18),
                          labelStyle: TextStyle(
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: selected ? c : const Color(0xFF334155),
                          ),
                          side: BorderSide(
                            color: selected ? c : Colors.grey.shade300,
                          ),
                          onSelected: (_) {
                            setState(() => _activePlanId = item.id);
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Thẻ thống kê Tổng số nhảy thời gian thực
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                color: themeColor.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Center(
                                child: Text(
                                  plan.icon,
                                  style: const TextStyle(fontSize: 26),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    plan.name,
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    plan.isMonthlyMode
                                        ? 'Mục tiêu tháng ${_focusedMonth.month}/${_focusedMonth.year}: ${plan.targetDays} ngày'
                                        : 'Mục tiêu tích lũy: ${plan.targetDays} ngày',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () =>
                                  _openPlanEditor(existingPlan: plan),
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              tooltip: 'Sửa kế hoạch',
                            ),
                            IconButton(
                              onPressed: _deleteCurrentPlan,
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 20,
                                color: Colors.redAccent,
                              ),
                              tooltip: 'Xóa kế hoạch',
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            // Ô Tổng số nhảy động
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                  horizontal: 16,
                                ),
                                decoration: BoxDecoration(
                                  color: themeColor.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: themeColor.withOpacity(0.25),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'TỔNG SỐ NGÀY ĐẠT',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.6,
                                        color: Color(0xFF475569),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.baseline,
                                      textBaseline: TextBaseline.alphabetic,
                                      children: [
                                        AnimatedSwitcher(
                                          duration: const Duration(
                                            milliseconds: 220,
                                          ),
                                          transitionBuilder: (child, anim) =>
                                              ScaleTransition(
                                                scale: anim,
                                                child: child,
                                              ),
                                          child: Text(
                                            '$currentCount',
                                            key: ValueKey<int>(currentCount),
                                            style: TextStyle(
                                              fontSize: 34,
                                              fontWeight: FontWeight.w900,
                                              color: themeColor,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          ' / ${plan.targetDays} ngày',
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            // Vòng tròn phần trăm
                            SizedBox(
                              width: 78,
                              height: 78,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  CircularProgressIndicator(
                                    value: progress,
                                    strokeWidth: 8,
                                    backgroundColor: Colors.grey.shade200,
                                    color: themeColor,
                                    strokeCap: StrokeCap.round,
                                  ),
                                  Center(
                                    child: Text(
                                      '$percentInt%',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16,
                                        color: themeColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (isGoalReached) ...[
                          const SizedBox(height: 14),
                          InkWell(
                            onTap: () {
                              _confettiController.play();
                              _showCelebrationDialog(plan, currentCount);
                            },
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                vertical: 10,
                                horizontal: 14,
                              ),
                              decoration: BoxDecoration(
                                color: themeColor,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text('🎉 ', style: TextStyle(fontSize: 18)),
                                  Text(
                                    'Đã hoàn thành mục tiêu! Chạm xem pháo hoa',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Khung Lịch tương tác
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  _focusedMonth = DateTime(
                                    _focusedMonth.year,
                                    _focusedMonth.month - 1,
                                  );
                                });
                              },
                              icon: const Icon(Icons.chevron_left),
                            ),
                            Text(
                              'Tháng ${_focusedMonth.month}, ${_focusedMonth.year}',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  _focusedMonth = DateTime(
                                    _focusedMonth.year,
                                    _focusedMonth.month + 1,
                                  );
                                });
                              },
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Row(
                          children: [
                            _WeekdayLabel('T2'),
                            _WeekdayLabel('T3'),
                            _WeekdayLabel('T4'),
                            _WeekdayLabel('T5'),
                            _WeekdayLabel('T6'),
                            _WeekdayLabel('T7'),
                            _WeekdayLabel('CN', isWeekend: true),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _buildCalendarGrid(plan, themeColor),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // Hiệu ứng pháo hoa phủ toàn màn hình
        IgnorePointer(
          child: ConfettiWidget(
            confettiController: _confettiController,
            blastDirection: pi / 2,
            blastDirectionality: BlastDirectionality.explosive,
            shouldLoop: false,
            numberOfParticles: 35,
            gravity: 0.25,
            colors: [
              themeColor,
              Colors.amber,
              Colors.pinkAccent,
              Colors.lightBlueAccent,
              Colors.deepPurpleAccent,
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCalendarGrid(PlanItem plan, Color themeColor) {
    final firstDayOfMonth = DateTime(
      _focusedMonth.year,
      _focusedMonth.month,
      1,
    );
    final daysInMonth = DateTime(
      _focusedMonth.year,
      _focusedMonth.month + 1,
      0,
    ).day;
    // Thứ 2 = 1 ... Chủ Nhật = 7 -> offset 0..6
    final startOffset = firstDayOfMonth.weekday - 1;
    final totalCells = ((startOffset + daysInMonth) / 7).ceil() * 7;
    final todayStr = _formatDate(DateTime.now());

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: totalCells,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemBuilder: (ctx, index) {
        final dayNumber = index - startOffset + 1;
        if (dayNumber < 1 || dayNumber > daysInMonth) {
          return const SizedBox.shrink();
        }

        final cellDate = DateTime(
          _focusedMonth.year,
          _focusedMonth.month,
          dayNumber,
        );
        final cellStr = _formatDate(cellDate);
        final isSelected = plan.selectedDates.contains(cellStr);
        final isToday = cellStr == todayStr;

        return GestureDetector(
          onTap: () => _toggleDate(cellDate),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              color: isSelected
                  ? themeColor
                  : (isToday
                        ? themeColor.withOpacity(0.1)
                        : Colors.grey.shade50),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isSelected
                    ? themeColor
                    : (isToday ? themeColor : Colors.grey.shade200),
                width: isToday && !isSelected ? 1.8 : 1,
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: themeColor.withOpacity(0.32),
                        blurRadius: 6,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  '$dayNumber',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: isSelected || isToday
                        ? FontWeight.w800
                        : FontWeight.w600,
                    color: isSelected ? Colors.white : const Color(0xFF1E293B),
                  ),
                ),
                if (isSelected)
                  Positioned(
                    bottom: 3,
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _WeekdayLabel extends StatelessWidget {
  final String text;
  final bool isWeekend;
  const _WeekdayLabel(this.text, {this.isWeekend = false});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: isWeekend ? Colors.redAccent : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }
}
