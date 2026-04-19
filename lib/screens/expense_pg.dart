// ============================================================
// expense_pg.dart  (Lumina – Expense Tracker)
// Fully adapted from reference lib/screens/expense_screen.dart
// ============================================================

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../widgets/app_bottom_nav.dart';
import '../utils/app_routes.dart';

class ExpensePage extends StatefulWidget {
  const ExpensePage({super.key});

  @override
  State<ExpensePage> createState() => _ExpensePageState();
}

class _ExpensePageState extends State<ExpensePage>
    with SingleTickerProviderStateMixin {
  static const int _navIndex = 4;

  final _titleCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  String _selectedCategory = 'Food';
  bool _isAdding = false;

  final List<String> _categories = [
    'Food',
    'Travel',
    'Shopping',
    'Study',
    'Health',
    'Other',
  ];

  final _dateFmt = DateFormat('MMM dd');
  String? _userId;
  Stream<QuerySnapshot>? _expenseStream;

  late final AnimationController _anim;

  // ── Category meta ─────────────────────────────────────────────

  static const Map<String, _CatMeta> _catMeta = {
    'Food': _CatMeta(Icons.restaurant_rounded, Color(0xFFEF4444)),
    'Travel': _CatMeta(Icons.directions_bus_rounded, Color(0xFF8EB7A2)),
    'Shopping': _CatMeta(Icons.shopping_bag_rounded, Color(0xFFF6D186)),
    'Study': _CatMeta(Icons.menu_book_rounded, Color(0xFF2E2E2E)),
    'Health': _CatMeta(Icons.favorite_rounded, Color(0xFF8EB7A2)),
    'Other': _CatMeta(Icons.more_horiz_rounded, Color(0xFFA3D2CA)),
  };

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600))
      ..forward();

    _userId = FirebaseAuth.instance.currentUser?.uid;
    _expenseStream = _buildStream();

    FirebaseAuth.instance.authStateChanges().listen((user) {
      if (mounted) {
        setState(() {
          _userId = user?.uid;
          _expenseStream = _buildStream();
        });
      }
    });
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _anim.dispose();
    super.dispose();
  }

  Stream<QuerySnapshot> _buildStream() {
    final uid = _userId ?? FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const Stream.empty();
    return FirebaseFirestore.instance
        .collection('expenses')
        .where('userId', isEqualTo: uid)
        .orderBy('date', descending: true)
        .snapshots();
  }

  // ── Nav ──────────────────────────────────────────────────────

  void _onNavTap(int index) {
    if (index == _navIndex) return;
    final routes = [
      AppRoutes.dashboard,
      AppRoutes.timetable,
      AppRoutes.attendance,
      AppRoutes.tasks,
      AppRoutes.expenses,
    ];
    Navigator.pushReplacementNamed(context, routes[index]);
  }

  // ── Add expense ───────────────────────────────────────────────

  Future<void> _addExpense() async {
    final title = _titleCtrl.text.trim();
    final amountStr = _amountCtrl.text.trim();

    if (title.isEmpty || amountStr.isEmpty) {
      _snack('Please fill all fields', const Color(0xFFEF4444));
      return;
    }

    final amount = double.tryParse(amountStr);
    if (amount == null || amount <= 0) {
      _snack('Enter a valid amount', const Color(0xFFEF4444));
      return;
    }

    setState(() => _isAdding = true);

    try {
      await FirebaseFirestore.instance.collection('expenses').add({
        'title': title,
        'amount': amount,
        'category': _selectedCategory,
        'date': Timestamp.now(),
        'userId': _userId,
      });

      _titleCtrl.clear();
      _amountCtrl.clear();
      setState(() => _selectedCategory = 'Food');
      if (mounted) Navigator.pop(context);
      _snack('Expense added! 💰', const Color(0xFF8EB7A2));
    } catch (e) {
      _snack('Error: $e', const Color(0xFFEF4444));
    } finally {
      if (mounted) setState(() => _isAdding = false);
    }
  }

  Future<void> _deleteExpense(String docId) async {
    try {
      await FirebaseFirestore.instance
          .collection('expenses')
          .doc(docId)
          .delete();
      _snack('Expense deleted', const Color(0xFF8EB7A2));
    } catch (_) {}
  }

  void _snack(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: const TextStyle(fontWeight: FontWeight.w600)),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      margin: const EdgeInsets.all(16),
    ));
  }

  // ── Add expense sheet ─────────────────────────────────────────

  void _showAddSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 36),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius:
                  BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle bar
                Center(
                  child: Container(
                    width: 40, height: 4,
                    decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(99)),
                  ),
                ),
                const SizedBox(height: 20),
                const Text('Add Expense',
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF2E2E2E))),
                const SizedBox(height: 20),

                // Title
                _sheetField(
                  ctrl: _titleCtrl,
                  label: 'Title',
                  hint: 'e.g. Lunch at canteen',
                  icon: Icons.edit_outlined,
                ),
                const SizedBox(height: 14),

                // Amount
                TextField(
                  controller: _amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _fieldDecor(
                    label: 'Amount (₹)',
                    hint: '0.00',
                    icon: Icons.currency_rupee_outlined,
                  ),
                ),
                const SizedBox(height: 14),

                // Category chips
                Text('Category',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF2E2E2E).withAlpha(130))),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _categories.map((cat) {
                    final meta =
                        _catMeta[cat] ?? _catMeta['Other']!;
                    final selected = cat == _selectedCategory;
                    return GestureDetector(
                      onTap: () => setLocal(
                              () => _selectedCategory = cat),
                      child: AnimatedContainer(
                        duration:
                            const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: selected
                              ? meta.color
                              : meta.color.withAlpha(22),
                          borderRadius:
                              BorderRadius.circular(99),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(meta.icon,
                                size: 14,
                                color: selected
                                    ? Colors.white
                                    : meta.color),
                            const SizedBox(width: 6),
                            Text(cat,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? Colors.white
                                      : meta.color,
                                )),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 28),

                // Save button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isAdding ? null : _addExpense,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                      backgroundColor: const Color(0xFF8EB7A2),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    child: _isAdding
                        ? const SizedBox(
                            width: 22, height: 22,
                            child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white))
                        : const Text('Save Expense',
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _fieldDecor({
    required String label,
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, color: const Color(0xFF8EB7A2)),
      filled: true,
      fillColor: const Color(0xFFFAFAF4),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:
              const BorderSide(color: Color(0xFF8EB7A2), width: 1.4)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none),
    );
  }

  Widget _sheetField({
    required TextEditingController ctrl,
    required String label,
    required String hint,
    required IconData icon,
  }) {
    return TextField(
      controller: ctrl,
      textCapitalization: TextCapitalization.sentences,
      decoration: _fieldDecor(label: label, hint: hint, icon: icon),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAF4),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddSheet,
        backgroundColor: const Color(0xFF8EB7A2),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Expense',
            style: TextStyle(fontWeight: FontWeight.w700)),
        elevation: 4,
      ),
      bottomNavigationBar:
          AppBottomNav(currentIndex: _navIndex, onTap: _onNavTap),
      body: SafeArea(
        child: Column(children: [
          _buildTopBar(),
          Expanded(
            child: _expenseStream == null || _userId == null
                ? const Center(
                    child: CircularProgressIndicator(
                        color: Color(0xFF8EB7A2)))
                : StreamBuilder<QuerySnapshot>(
                    stream: _expenseStream!,
                    builder: (ctx, snap) {
                      if (snap.hasError) {
                        return Center(
                            child:
                                Text('Error: ${snap.error}'));
                      }
                      if (snap.connectionState ==
                          ConnectionState.waiting) {
                        return const Center(
                            child: CircularProgressIndicator(
                                color: Color(0xFF8EB7A2)));
                      }
                      if (!snap.hasData ||
                          snap.data!.docs.isEmpty) {
                        return _buildEmptyState();
                      }

                      final docs = snap.data!.docs;
                      return CustomScrollView(
                        physics: const BouncingScrollPhysics(),
                        slivers: [
                          SliverToBoxAdapter(
                              child: _buildSummaryCard(docs)),
                          SliverToBoxAdapter(
                            child: _buildCategoryBreakdown(docs),
                          ),
                          SliverToBoxAdapter(
                            child: Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(
                                      20, 8, 20, 12),
                              child: Row(children: [
                                const Text('Recent Expenses',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF2E2E2E),
                                      letterSpacing: -0.3,
                                    )),
                                const Spacer(),
                                Text('${docs.length} items',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: const Color(0xFF2E2E2E).withAlpha(120),
                                      fontWeight: FontWeight.w500,
                                    )),
                              ]),
                            ),
                          ),
                          SliverPadding(
                            padding:
                                const EdgeInsets.fromLTRB(
                                    20, 0, 20, 100),
                            sliver: SliverList(
                              delegate:
                                  SliverChildBuilderDelegate(
                                (ctx, i) =>
                                    _buildExpenseItem(docs[i]),
                                childCount: docs.length,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }

  // ── Top Bar ──────────────────────────────────────────────────

  Widget _buildTopBar() {
    return Container(
      color: const Color(0xFFFAFAF4),
      padding:
          const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(children: [
        Container(
          width: 38, height: 38,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF8EB7A2), Color(0xFFA3D2CA)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.account_balance_wallet_rounded,
              color: Colors.white, size: 20),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Expenses',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF2E2E2E),
                    letterSpacing: -0.5,
                  )),
              Text('Track your spending • Saved to Firebase',
                  style: TextStyle(
                      fontSize: 11, color: Color(0xFF5A8B7E))),
            ],
          ),
        ),
      ]),
    );
  }

  // ── Hero Summary Card ─────────────────────────────────────────

  Widget _buildSummaryCard(List<QueryDocumentSnapshot> docs) {
    final now = DateTime.now();
    final weekAgo = now.subtract(const Duration(days: 7));
    final monthStart = DateTime(now.year, now.month, 1);

    double weekTotal = 0, monthTotal = 0, allTotal = 0;
    for (final doc in docs) {
      final data = doc.data() as Map<String, dynamic>;
      final date = (data['date'] as Timestamp).toDate();
      final amount = (data['amount'] as num).toDouble();
      allTotal += amount;
      if (date.isAfter(monthStart)) monthTotal += amount;
      if (date.isAfter(weekAgo)) weekTotal += amount;
    }

    return AnimatedBuilder(
      animation: _anim,
      builder: (_, child) => Opacity(
          opacity: _anim.value,
          child: Transform.translate(
              offset: Offset(0, 20 * (1 - _anim.value)),
              child: child)),
      child: Container(
        margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF8EB7A2), Color(0xFFA3D2CA)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF8EB7A2).withAlpha(77),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('This Week',
                    style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5)),
                const SizedBox(height: 6),
                Text('₹${weekTotal.toStringAsFixed(0)}',
                    style: const TextStyle(
                        fontSize: 42,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: -1.5)),
                const SizedBox(height: 10),
                Row(children: [
                  _summaryChip(
                      'This Month', '₹${monthTotal.toStringAsFixed(0)}'),
                  const SizedBox(width: 10),
                  _summaryChip(
                      'All Time', '₹${allTotal.toStringAsFixed(0)}'),
                ]),
              ],
            ),
          ),
          const Column(children: [
            Text('💰', style: TextStyle(fontSize: 44)),
            SizedBox(height: 6),
            Text('spent',
                style: TextStyle(
                    color: Colors.white60,
                    fontSize: 12,
                    fontWeight: FontWeight.w600)),
          ]),
        ]),
      ),
    );
  }

  Widget _summaryChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
          color: Colors.white.withAlpha(38),
          borderRadius: BorderRadius.circular(10)),
      child: Column(children: [
        Text(value,
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Colors.white)),
        Text(label,
            style: const TextStyle(
                fontSize: 9,
                color: Colors.white60,
                fontWeight: FontWeight.w600)),
      ]),
    );
  }

  // ── Category Breakdown ────────────────────────────────────────

  Widget _buildCategoryBreakdown(List<QueryDocumentSnapshot> docs) {
    final Map<String, double> catTotals = {};
    double total = 0;
    for (final doc in docs) {
      final data = doc.data() as Map<String, dynamic>;
      final cat = data['category'] as String? ?? 'Other';
      final amount = (data['amount'] as num).toDouble();
      catTotals[cat] = (catTotals[cat] ?? 0) + amount;
      total += amount;
    }

    if (catTotals.isEmpty) return const SizedBox.shrink();

    final sorted = catTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('By Category',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF2E2E2E),
                  letterSpacing: -0.3)),
          const SizedBox(height: 12),
          ...sorted.map((e) {
            final meta = _catMeta[e.key] ?? _catMeta['Other']!;
            final pct = total == 0 ? 0.0 : e.value / total;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(children: [
                Container(
                  width: 34, height: 34,
                  decoration: BoxDecoration(
                      color: meta.color.withAlpha(25),
                      borderRadius: BorderRadius.circular(10)),
                  child: Icon(meta.icon,
                      color: meta.color, size: 18),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Text(e.key,
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF2E2E2E))),
                        const Spacer(),
                        Text('₹${e.value.toStringAsFixed(0)}',
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: meta.color)),
                      ]),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: pct.clamp(0.0, 1.0),
                          minHeight: 5,
                          backgroundColor:
                              meta.color.withAlpha(20),
                          valueColor: AlwaysStoppedAnimation<Color>(
                              meta.color),
                        ),
                      ),
                    ],
                  ),
                ),
              ]),
            );
          }),
        ],
      ),
    );
  }

  // ── Empty State ──────────────────────────────────────────────

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 90, height: 90,
              decoration: BoxDecoration(
                  color: const Color(0xFF8EB7A2).withAlpha(28),
                  shape: BoxShape.circle),
              child: const Icon(Icons.receipt_long_rounded,
                  color: Color(0xFF8EB7A2), size: 44),
            ),
            const SizedBox(height: 24),
            const Text('No expenses yet',
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF2E2E2E))),
            const SizedBox(height: 8),
            Text('Tap + to log your first expense',
                style: TextStyle(
                    fontSize: 14,
                    color: const Color(0xFF2E2E2E).withAlpha(120),
                    fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }

  // ── Expense List Item ─────────────────────────────────────────

  Widget _buildExpenseItem(QueryDocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final date = (data['date'] as Timestamp).toDate();
    final amount = (data['amount'] as num).toDouble();
    final category = data['category'] as String? ?? 'Other';
    final title = data['title'] as String? ?? 'Unknown';
    final meta = _catMeta[category] ?? _catMeta['Other']!;

    return Dismissible(
      key: Key(doc.id),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFEF4444),
          borderRadius: BorderRadius.circular(18),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: const Icon(Icons.delete_outline_rounded,
            color: Colors.white, size: 28),
      ),
      onDismissed: (_) => _deleteExpense(doc.id),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(10),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(children: [
          Container(
            width: 48, height: 48,
            decoration: BoxDecoration(
                color: meta.color.withAlpha(25),
                borderRadius: BorderRadius.circular(14)),
            child: Icon(meta.icon, color: meta.color, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF2E2E2E))),
                const SizedBox(height: 4),
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                        color: meta.color.withAlpha(20),
                        borderRadius: BorderRadius.circular(8)),
                    child: Text(category,
                        style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: meta.color)),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.schedule_rounded,
                      size: 11, color: const Color(0xFF2E2E2E).withAlpha(100)),
                  const SizedBox(width: 4),
                  Text(_dateFmt.format(date),
                      style: TextStyle(
                          fontSize: 11,
                          color: const Color(0xFF2E2E2E).withAlpha(120))),
                ]),
              ],
            ),
          ),
          Text('₹${amount.toStringAsFixed(0)}',
              style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF2E2E2E))),
        ]),
      ),
    );
  }
}

// ── Meta helper ───────────────────────────────────────────────

class _CatMeta {
  final IconData icon;
  final Color color;
  const _CatMeta(this.icon, this.color);
}


