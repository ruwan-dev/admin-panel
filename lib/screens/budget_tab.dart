import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:intl/intl.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:screenshot/screenshot.dart';
import 'package:path_provider/path_provider.dart';
import '../theme/app_theme.dart';

class BudgetTab extends StatefulWidget {
  const BudgetTab({super.key});

  @override
  State<BudgetTab> createState() => _BudgetTabState();
}

class _BudgetTabState extends State<BudgetTab> {
  late FirebaseFirestore _firestore;
  final ScreenshotController _screenshotController = ScreenshotController();
  
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  String? _selectedCategory;
  String _paymentMethod = 'Cash';
  final DateTime _currentMonth = DateTime.now();

  double _cashAllocation = 0;
  double _ccAllocation = 0;
  double _bocInstallment = 0; 
  double _bocTotalAmount = 3800000;
  int _bocTotalTerms = 0; // Total installments count
  double _scInstallment = 0;
  double _scTotalAmount = 0;
  int _scTotalTerms = 0; // Total installments count

  bool _showLoans = false;
  bool _showSummary = true; 
  bool _showFullHistory = false;
  bool _isLoading = false;

  String _historyFilter = 'This Month';

  static const Color lightPurple = Color(0xFFD8B4FE); 

  @override
  void initState() {
    super.initState();
    _initializeFirestore();
    _loadConfigAndSyncLoans(); 
  }

  void _initializeFirestore() {
    try {
      _firestore = FirebaseFirestore.instanceFor(app: Firebase.app('FinanceProject'));
    } catch (e) {
      debugPrint("Firebase FinanceProject error: $e");
    }
  }

  Future<void> _loadConfigAndSyncLoans() async {
    var doc = await _firestore.collection('metadata').doc('config').get();
    if (doc.exists) {
      var data = doc.data()!;
      setState(() {
        _cashAllocation = (data['cashLimit'] ?? 0).toDouble();
        _ccAllocation = (data['ccLimit'] ?? 0).toDouble();
        _bocInstallment = (data['bocInstallment'] ?? 0).toDouble();
        _bocTotalAmount = (data['bocTotal'] ?? 3800000).toDouble();
        _bocTotalTerms = (data['bocTotalTerms'] ?? 0).toInt();
        _scInstallment = (data['scInstallment'] ?? 0).toDouble();
        _scTotalAmount = (data['scTotal'] ?? 0).toDouble();
        _scTotalTerms = (data['scTotalTerms'] ?? 0).toInt();
      });
      _syncLoan('BOC Loan', _bocInstallment, 'BOC Loan Installment');
      _syncLoan('SC Loan', _scInstallment, 'SC Loan Installment');
    }
  }

  Future<void> _syncLoan(String category, double amount, String name) async {
    if (amount <= 0) return;
    final now = DateTime.now();
    final firstDay = DateTime(now.year, now.month, 1);
    final lastDay = DateTime(now.year, now.month + 1, 0);

    var query = await _firestore.collection('expenses')
        .where('category', isEqualTo: category)
        .where('date', isGreaterThanOrEqualTo: firstDay)
        .where('date', isLessThanOrEqualTo: lastDay)
        .get();

    if (query.docs.isEmpty) {
      await _firestore.collection('expenses').add({
        'name': name, 'amount': amount, 'method': 'Cash', 'category': category, 'date': lastDay, 
      });
    }
  }

  Future<void> _saveConfig(double cash, double cc, double bocInst, double bocTot, int bocTerms, double scInst, double scTot, int scTerms) async {
    await _firestore.collection('metadata').doc('config').set({
      'cashLimit': cash, 'ccLimit': cc, 
      'bocInstallment': bocInst, 'bocTotal': bocTot, 'bocTotalTerms': bocTerms,
      'scInstallment': scInst, 'scTotal': scTot, 'scTotalTerms': scTerms,
    });
    _loadConfigAndSyncLoans();
  }

  Future<void> _shareSummaryImage(double total, double cash, double cc, Map<String, double> catSpends, Map<String, double> catAllocs) async {
    final Uint8List? imageBytes = await _screenshotController.captureFromWidget(
      _buildShareableCard(total, cash, cc, catSpends, catAllocs),
    );
    if (imageBytes != null) {
      final directory = await getApplicationDocumentsDirectory();
      final imagePath = await File('${directory.path}/summary.png').create();
      await imagePath.writeAsBytes(imageBytes);
      await Share.shareXFiles([XFile(imagePath.path)], text: 'Financial Summary - ${DateFormat('MMM yyyy').format(_currentMonth)}');
    }
  }

  Widget _buildShareableCard(double total, double cash, double cc, Map<String, double> catSpends, Map<String, double> catAllocs) {
    return Container(
      width: 400, padding: const EdgeInsets.all(25),
      decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E293B)])),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(DateFormat('MMMM yyyy').format(_currentMonth).toUpperCase(), style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 18, fontWeight: FontWeight.bold)),
        const Text("Monthly Budget Report", style: TextStyle(color: Colors.white54, fontSize: 12)),
        const SizedBox(height: 25),
        _buildShareRow("Total Spent", total, _cashAllocation + _ccAllocation, Colors.orangeAccent),
        _buildShareRow("Cash", cash, _cashAllocation, Colors.greenAccent),
        _buildShareRow("Credit Card", cc, _ccAllocation, lightPurple),
        const Divider(color: Colors.white10, height: 30),
        ...catAllocs.entries.map((e) => _buildShareRow(e.key, catSpends[e.key] ?? 0, e.value, const Color(0xFF38BDF8))),
      ]),
    );
  }

  Widget _buildShareRow(String label, double spent, double alloc, Color color) {
    return Padding(padding: const EdgeInsets.only(bottom: 12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 13)),
        Text("LKR ${spent.toStringAsFixed(0)} / ${alloc.toStringAsFixed(0)}", style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold)),
      ]),
      const SizedBox(height: 5),
      LinearProgressIndicator(value: (spent / (alloc > 0 ? alloc : 1)).clamp(0, 1), backgroundColor: Colors.white10, color: color, minHeight: 6),
    ]));
  }

  void _showConfigDialog() {
    final cashCtrl = TextEditingController(text: _cashAllocation.toString());
    final ccCtrl = TextEditingController(text: _ccAllocation.toString());
    final bocInstCtrl = TextEditingController(text: _bocInstallment.toString());
    final bocTotCtrl = TextEditingController(text: _bocTotalAmount.toString());
    final bocTermsCtrl = TextEditingController(text: _bocTotalTerms.toString());
    final scInstCtrl = TextEditingController(text: _scInstallment.toString());
    final scTotCtrl = TextEditingController(text: _scTotalAmount.toString());
    final scTermsCtrl = TextEditingController(text: _scTotalTerms.toString());

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Configuration", style: TextStyle(color: Colors.white)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _buildTextField(cashCtrl, "Cash Limit", isNumber: true, label: "CASH ALLOCATION"),
            const SizedBox(height: 12),
            _buildTextField(ccCtrl, "CC Limit", isNumber: true, label: "CC ALLOCATION"),
            const Divider(color: Colors.white10, height: 30),
            _buildTextField(bocInstCtrl, "Monthly Installment", isNumber: true, label: "BOC INSTALLMENT"),
            const SizedBox(height: 12),
            _buildTextField(bocTotCtrl, "Total Loan Amount", isNumber: true, label: "BOC LOAN TOTAL"),
            const SizedBox(height: 12),
            _buildTextField(bocTermsCtrl, "Total Installments (e.g. 60)", isNumber: true, label: "BOC TOTAL TERMS"),
            const Divider(color: Colors.white10, height: 30),
            _buildTextField(scInstCtrl, "Monthly Installment", isNumber: true, label: "SC INSTALLMENT"),
            const SizedBox(height: 12),
            _buildTextField(scTotCtrl, "Total Loan Amount", isNumber: true, label: "SC LOAN TOTAL"),
            const SizedBox(height: 12),
            _buildTextField(scTermsCtrl, "Total Installments (e.g. 48)", isNumber: true, label: "SC TOTAL TERMS"),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(onPressed: () {
            _saveConfig(
              double.tryParse(cashCtrl.text) ?? 0, 
              double.tryParse(ccCtrl.text) ?? 0, 
              double.tryParse(bocInstCtrl.text) ?? 0, 
              double.tryParse(bocTotCtrl.text) ?? 0, 
              int.tryParse(bocTermsCtrl.text) ?? 0,
              double.tryParse(scInstCtrl.text) ?? 0, 
              double.tryParse(scTotCtrl.text) ?? 0,
              int.tryParse(scTermsCtrl.text) ?? 0
            );
            Navigator.pop(context);
          }, child: const Text("Save")),
        ],
      ),
    );
  }

  void _showAddCategoryDialog() {
    final catNameCtrl = TextEditingController();
    final catAllocCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("New Category", style: TextStyle(color: Colors.white)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          _buildTextField(catNameCtrl, "Name", label: "CATEGORY NAME"),
          const SizedBox(height: 15),
          _buildTextField(catAllocCtrl, "LKR", isNumber: true, label: "MONTHLY ALLOCATION"),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(onPressed: () async {
            if (catNameCtrl.text.isNotEmpty) {
              await _firestore.collection('expense_categories').add({'name': catNameCtrl.text, 'allocation': double.tryParse(catAllocCtrl.text) ?? 0.0});
              if (mounted) Navigator.pop(context);
            }
          }, child: const Text("Save")),
        ],
      ),
    );
  }

  Future<void> _saveExpense() async {
    if (_nameController.text.isEmpty || _amountController.text.isEmpty || _selectedCategory == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please fill all fields!"), backgroundColor: Colors.orange));
      return;
    }
    setState(() => _isLoading = true);
    try {
      double amount = double.parse(_amountController.text);
      await _firestore.collection('expenses').add({
        'name': _nameController.text, 'amount': amount, 'method': _paymentMethod, 'category': _selectedCategory, 'date': DateTime.now(),
      });
      List<String> fundsList = ['Emergency Fund', 'Savings', 'Medical Fund'];
      if (fundsList.contains(_selectedCategory)) {
        final fundRef = _firestore.collection('funds').doc(_selectedCategory);
        await _firestore.runTransaction((transaction) async {
          DocumentSnapshot snapshot = await transaction.get(fundRef);
          double current = 0;
          if (snapshot.exists) current = (snapshot.get('balance') as num).toDouble();
          transaction.set(fundRef, {'balance': current + amount});
          _firestore.collection('fund_transactions').add({'fundName': _selectedCategory, 'amount': amount, 'note': "From Budget: ${_nameController.text}", 'date': DateTime.now()});
        });
      }
      _nameController.clear(); _amountController.clear();
      setState(() { _selectedCategory = null; _paymentMethod = 'Cash'; _isLoading = false; });
      FocusScope.of(context).unfocus();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Transaction added successfully! ✅"), backgroundColor: Colors.green));
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: ${e.toString()}"), backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: StreamBuilder<QuerySnapshot>(
        stream: _firestore.collection('expense_categories').snapshots(),
        builder: (context, catSnapshot) {
          if (catSnapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          
          List<DocumentSnapshot> categoryDocs = catSnapshot.hasData ? catSnapshot.data!.docs : [];
          Map<String, double> categoryAllocations = {};
          for (var doc in categoryDocs) {
            var data = doc.data() as Map<String, dynamic>;
            if ((data['allocation'] ?? 0) > 0) categoryAllocations[data['name']] = (data['allocation']).toDouble();
          }

          return StreamBuilder<QuerySnapshot>(
            stream: _firestore.collection('expenses').orderBy('date', descending: true).snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              
              var allDocs = snapshot.data!.docs;
              double totalSpent = 0, cashSpent = 0, ccSpent = 0, bocPaid = 0, scPaid = 0;
              int bocPaidCount = 0, scPaidCount = 0;
              Map<String, double> categorySpends = {};
              for (String cat in categoryAllocations.keys) categorySpends[cat] = 0.0;

              for (var doc in allDocs) {
                double amt = (doc['amount'] as num).toDouble();
                String cat = doc['category'] ?? '';
                
                // Count loan installments
                if (cat == 'BOC Loan') {
                  bocPaid += amt;
                  bocPaidCount++;
                }
                if (cat == 'SC Loan') {
                  scPaid += amt;
                  scPaidCount++;
                }

                DateTime d = (doc['date'] as Timestamp).toDate();
                if (d.month == _currentMonth.month && d.year == _currentMonth.year) {
                  totalSpent += amt;
                  if (doc['method'] == 'Cash') cashSpent += amt;
                  if (doc['method'] == 'Credit Card') ccSpent += amt;
                  if (categoryAllocations.containsKey(cat)) categorySpends[cat] = (categorySpends[cat] ?? 0) + amt;
                }
              }

              var historyDocs = allDocs.where((doc) {
                DateTime date = (doc['date'] as Timestamp).toDate();
                DateTime now = DateTime.now();
                if (_historyFilter == 'This Month') return date.month == now.month && date.year == now.year;
                if (_historyFilter == 'Last Week') return date.isAfter(now.subtract(const Duration(days: 7)));
                if (_historyFilter == 'Last Month') {
                  DateTime lastMonth = DateTime(now.year, now.month - 1, 1);
                  return date.month == lastMonth.month && date.year == lastMonth.year;
                }
                return true; 
              }).toList();

              return SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _buildInputSection(categoryDocs.map((d) => d['name'] as String).toList()),
                  _buildLoanSection(bocPaid, scPaid, bocPaidCount, scPaidCount),
                  const SizedBox(height: 25),
                  
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 25), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    const Text("FINANCIAL SUMMARY", style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                    Row(children: [
                      IconButton(onPressed: () => _shareSummaryImage(totalSpent, cashSpent, ccSpent, categorySpends, categoryAllocations), icon: const Icon(Icons.share_rounded, color: Color(0xFF38BDF8), size: 18)),
                      IconButton(onPressed: () => setState(() => _showSummary = !_showSummary), icon: Icon(_showSummary ? Icons.visibility : Icons.visibility_off, color: const Color(0xFF38BDF8), size: 18)),
                    ]),
                  ])),

                  if (_showSummary) _buildSummaryTable(totalSpent, cashSpent, ccSpent, categoryAllocations, categorySpends),

                  const SizedBox(height: 30),
                  _buildHistoryHeader(),
                  _buildHistoryList(historyDocs),
                  const SizedBox(height: 50),
                ]),
              );
            },
          );
        }
      ),
    );
  }

  Widget _buildSummaryTable(double total, double cash, double cc, Map<String, double> catAllocs, Map<String, double> catSpends) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.03), borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.white10)),
      child: Table(
        columnWidths: const {0: FlexColumnWidth(2.5), 1: FlexColumnWidth(3.5), 2: FlexColumnWidth(1)},
        children: [
          _buildTableHeader(),
          _buildTableRow("TOTAL SPENT", total, _cashAllocation + _ccAllocation, Colors.orangeAccent),
          _buildTableRow("CASH", cash, _cashAllocation, Colors.greenAccent),
          _buildTableRow("CREDIT CARD", cc, _ccAllocation, lightPurple),
          if (catAllocs.isNotEmpty) const TableRow(children: [Divider(color: Colors.white10), Divider(color: Colors.white10), Divider(color: Colors.white10)]),
          ...catAllocs.entries.map((e) => _buildTableRow(e.key, catSpends[e.key] ?? 0, e.value, const Color(0xFF38BDF8))),
        ],
      ),
    );
  }

  TableRow _buildTableHeader() {
    return TableRow(
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: const BorderRadius.vertical(top: Radius.circular(15))),
      children: const [
        Padding(padding: EdgeInsets.all(12), child: Text("TYPE / CAT", style: TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.bold))),
        Padding(padding: EdgeInsets.all(12), child: Text("SPENT / ALLOC", style: TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.bold))),
        Padding(padding: EdgeInsets.all(12), child: Text("PROG", style: TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.bold))),
      ],
    );
  }

  TableRow _buildTableRow(String label, double spent, double allocation, Color color) {
    double prog = (allocation > 0) ? (spent / allocation).clamp(0.0, 1.0) : 0.0;
    bool isOver = allocation > 0 && spent > allocation;
    return TableRow(children: [
      Padding(padding: const EdgeInsets.all(12), child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold))),
      Padding(padding: const EdgeInsets.all(12), child: Text("LKR ${spent.toStringAsFixed(0)} / ${allocation.toStringAsFixed(0)}", style: TextStyle(color: isOver ? Colors.redAccent : Colors.white70, fontSize: 10))),
      Padding(padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 10), child: LinearProgressIndicator(value: prog, minHeight: 4, backgroundColor: Colors.white10, color: isOver ? Colors.redAccent : color, borderRadius: BorderRadius.circular(5))),
    ]);
  }

  Widget _buildHistoryHeader() {
    return Padding(padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 5), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      const Text("TRANSACTION HISTORY", style: TextStyle(color: Colors.white38, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(10)),
        child: DropdownButton<String>(
          value: _historyFilter, dropdownColor: const Color(0xFF1E293B),
          style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 11, fontWeight: FontWeight.bold),
          underline: const SizedBox(),
          items: ['Last Week', 'This Month', 'Last Month', 'All'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
          onChanged: (val) { if (val != null) setState(() => _historyFilter = val); },
        ),
      ),
    ]));
  }

  Widget _buildHistoryList(List<QueryDocumentSnapshot> docs) {
    int displayCount = _showFullHistory ? docs.length : (docs.length > 5 ? 5 : docs.length);
    return Column(children: [
      ListView.builder(
        key: PageStorageKey(_historyFilter),
        shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: displayCount,
        itemBuilder: (ctx, idx) {
          var data = docs[idx];
          return _buildExpenseItem(data['name'], "LKR ${data['amount'].toStringAsFixed(0)}", data['category'], data['method'] == 'Credit Card');
        },
      ),
      if (docs.length > 5)
        TextButton(
          onPressed: () => setState(() => _showFullHistory = !_showFullHistory),
          child: Text(_showFullHistory ? "Show Less" : "Show More (${docs.length - 5} others)", style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 12)),
        ),
    ]);
  }

  Widget _buildInputSection(List<String> cats) {
    return Container(
      padding: const EdgeInsets.all(15), margin: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white10)),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(DateFormat('MMMM yyyy').format(_currentMonth).toUpperCase(), style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 14)),
          IconButton(onPressed: _showConfigDialog, icon: const Icon(Icons.settings_suggest_rounded, color: Colors.white54, size: 22)),
        ]),
        Row(children: [
          Expanded(flex: 2, child: _buildTextField(_nameController, 'Item Name')),
          const SizedBox(width: 10),
          Expanded(flex: 1, child: _buildTextField(_amountController, 'Amount', isNumber: true)),
        ]),
        const SizedBox(height: 10),
        _buildCategorySelection(cats),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Row(children: [_buildRadioOption("Cash"), _buildRadioOption("Credit Card")]),
          _buildAddButton(),
        ]),
      ]),
    );
  }

  Widget _buildLoanSection(double boc, double sc, int bocPaidCount, int scPaidCount) {
    return Column(children: [
      Padding(padding: const EdgeInsets.symmetric(horizontal: 25), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        const Text("BANK LOANS", style: TextStyle(color: Colors.white38, fontSize: 12, fontWeight: FontWeight.bold)),
        IconButton(onPressed: () => setState(() => _showLoans = !_showLoans), icon: Icon(_showLoans ? Icons.visibility : Icons.visibility_off, color: const Color(0xFF38BDF8), size: 18)),
      ])),
      if (_showLoans) Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Row(children: [
        Expanded(child: _buildLoanMiniCard("BOC", _bocTotalAmount - boc, boc / _bocTotalAmount, Colors.purpleAccent, bocPaidCount, _bocTotalTerms)),
        const SizedBox(width: 12),
        Expanded(child: _buildLoanMiniCard("SC", _scTotalAmount - sc, sc / _scTotalAmount, Colors.blueAccent, scPaidCount, _scTotalTerms)),
      ])),
    ]);
  }

  Widget _buildLoanMiniCard(String title, double bal, double prog, Color color, int paid, int total) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(15), border: Border.all(color: color.withOpacity(0.2))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold)),
            Text("$paid/$total", style: TextStyle(color: color.withOpacity(0.7), fontSize: 8, fontWeight: FontWeight.bold)),
          ],
        ),
        FittedBox(child: Text("LKR ${bal.toStringAsFixed(0)}", style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold))),
        const SizedBox(height: 5),
        LinearProgressIndicator(value: prog.clamp(0, 1), minHeight: 2, backgroundColor: Colors.white10, color: color, borderRadius: BorderRadius.circular(5)),
      ]),
    );
  }

  Widget _buildTextField(TextEditingController ctrl, String hint, {bool isNumber = false, String? label}) {
    return TextField(
      controller: ctrl, keyboardType: isNumber ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
      inputFormatters: isNumber ? [FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d*'))] : [],
      style: const TextStyle(color: Colors.white, fontSize: 13),
      decoration: InputDecoration(
        labelText: label, labelStyle: const TextStyle(color: Color(0xFF38BDF8), fontSize: 11),
        hintText: hint, hintStyle: const TextStyle(color: Colors.white24),
        filled: true, fillColor: Colors.white.withOpacity(0.05),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
    );
  }

  Widget _buildCategorySelection(List<String> categories) {
    return InkWell(
      onTap: () => _showCategoryPicker(categories), 
      child: Container(
        padding: const EdgeInsets.all(12), 
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(12)),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(_selectedCategory ?? 'Select Category', style: TextStyle(color: _selectedCategory == null ? Colors.white24 : Colors.white, fontSize: 13)),
          const Icon(Icons.arrow_drop_down, color: Colors.white54),
        ]),
      ),
    );
  }

  Widget _buildAddButton() {
    return ElevatedButton(
      onPressed: _isLoading ? null : _saveExpense,
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.greenAccent, foregroundColor: Colors.black,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        minimumSize: const Size(140, 45), elevation: 5,
      ), 
      child: _isLoading 
        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2)) 
        : const Text("ADD TRANSACTION", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
    );
  }

  void _showCategoryPicker(List<String> categories) {
    showModalBottomSheet(context: context, backgroundColor: const Color(0xFF1E293B), shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))), builder: (context) => Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text("Select Category", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)), IconButton(onPressed: () { Navigator.pop(context); _showAddCategoryDialog(); }, icon: const Icon(Icons.add_circle, color: Color(0xFF38BDF8)))]),
      const Divider(color: Colors.white10),
      Expanded(child: ListView(children: categories.map((cat) => ListTile(title: Text(cat, style: const TextStyle(color: Colors.white)), onTap: () { setState(() => _selectedCategory = cat); Navigator.pop(context); })).toList())),
    ])));
  }

  Widget _buildRadioOption(String value) {
    return Row(children: [
      Radio<String>(value: value, groupValue: _paymentMethod, activeColor: const Color(0xFF38BDF8), onChanged: (val) => setState(() => _paymentMethod = val!)),
      Text(value == "Credit Card" ? "CC" : value, style: const TextStyle(color: Colors.white70, fontSize: 12)),
    ]);
  }

  Widget _buildExpenseItem(String title, String amt, String cat, bool isCC) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.03), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Icon(isCC ? Icons.credit_card : Icons.payments, color: isCC ? lightPurple : Colors.greenAccent, size: 18), 
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)), Text(cat, style: const TextStyle(color: Colors.white24, fontSize: 10))])),
        Text(amt, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
      ]),
    );
  }
}