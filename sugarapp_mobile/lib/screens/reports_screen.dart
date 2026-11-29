import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/daily_log_model.dart';
import '../models/patient_model.dart';
import '../services/api_service.dart';
import 'add_log_screen.dart';

class ReportsScreen extends StatefulWidget {
  final PatientModel patient;

  const ReportsScreen({super.key, required this.patient});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  // Tab: 0 = Summary / Overview, 1 = Monthly Sheet
  int _selectedTab = 0;

  // Overview State
  bool _isLoadingStats = true;
  String? _statsErrorMessage;
  int _selectedDays = 30;
  Map<String, dynamic> _stats = {};

  // Monthly Sheet State
  int _sheetMonth = DateTime.now().month;
  int _sheetYear = DateTime.now().year;
  DateTime? _filterDate;
  bool _isLoadingSheet = false;
  String? _sheetErrorMessage;
  List<DailyLogModel> _monthLogs = [];
  List<dynamic> _loggedMonths = [];

  static const List<String> _monthNames = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];

  static const List<String> _shortMonthNames = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  @override
  void initState() {
    super.initState();
    _fetchStats();
    _fetchMonthlySheet();
  }

  @override
  void didUpdateWidget(ReportsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.patient.id != widget.patient.id) {
      _fetchStats();
      _fetchMonthlySheet();
    }
  }

  Future<void> _fetchStats() async {
    setState(() {
      _isLoadingStats = true;
      _statsErrorMessage = null;
    });

    try {
      final stats = await ApiService.getStats(
        widget.patient.id,
        days: _selectedDays,
      );
      if (mounted) {
        setState(() {
          _stats = stats;
          _isLoadingStats = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _statsErrorMessage = e.toString().replaceAll('Exception:', '').trim();
          _isLoadingStats = false;
        });
      }
    }
  }

  Future<void> _fetchMonthlySheet() async {
    setState(() {
      _isLoadingSheet = true;
      _sheetErrorMessage = null;
    });

    try {
      final res = await ApiService.getMonthlyLogs(
        widget.patient.id,
        month: _sheetMonth,
        year: _sheetYear,
      );
      if (mounted) {
        setState(() {
          _monthLogs = res['logs'] as List<DailyLogModel>;
          _loggedMonths = res['logged_months'] as List<dynamic>;
          _isLoadingSheet = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _sheetErrorMessage = e.toString().replaceAll('Exception:', '').trim();
          _isLoadingSheet = false;
        });
      }
    }
  }

  void _shiftMonth(int delta) {
    var m = _sheetMonth + delta;
    var y = _sheetYear;
    if (m < 1) {
      m = 12;
      y--;
    } else if (m > 12) {
      m = 1;
      y++;
    }
    setState(() {
      _sheetMonth = m;
      _sheetYear = y;
      _filterDate = null;
    });
    _fetchMonthlySheet();
  }

  Future<void> _pickFilterDate() async {
    final firstDayOfMonth = DateTime(_sheetYear, _sheetMonth, 1);
    final lastDayOfMonth = DateTime(_sheetYear, _sheetMonth + 1, 0);

    final picked = await showDatePicker(
      context: context,
      initialDate: _filterDate ?? firstDayOfMonth,
      firstDate: firstDayOfMonth,
      lastDate: lastDayOfMonth,
    );

    if (picked != null) {
      setState(() {
        _filterDate = picked;
      });
    }
  }

  void _showMonthPdfDialog([int? month, int? year]) async {
    final m = month ?? _sheetMonth;
    final y = year ?? _sheetYear;
    final pdfUrl = await ApiService.getPdfDownloadUrl(
      widget.patient.id,
      month: m,
      year: y,
    );

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
        title: Row(
          children: const [
            Icon(Icons.picture_as_pdf, color: Colors.red),
            SizedBox(width: 8),
            Text('Export PDF Report', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Official Sugar Log PDF for ${widget.patient.name} (${_monthNames[m - 1]} $y):',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFCBD5E1)),
              ),
              child: SelectableText(
                pdfUrl,
                style: const TextStyle(fontSize: 12, color: Color(0xFF0F766E), fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Copy or open this link in your browser to view or print the official A4 doctor log sheet.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F766E),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _openEditLog(DailyLogModel log) async {
    final res = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AddLogScreen(
          patient: widget.patient,
          existingLog: log,
        ),
      ),
    );
    if (res == true) {
      _fetchStats();
      _fetchMonthlySheet();
    }
  }

  void _onRowOptions(DailyLogModel log) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Reading: ${log.logDate}',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF12201C)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Divider(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: const Color(0xFFD9EFEB), borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.edit_outlined, color: Color(0xFF0F766E), size: 20),
                ),
                title: const Text('Edit Reading', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: const Text('Change sugar readings, insulin, date or notes', style: TextStyle(fontSize: 12)),
                onTap: () {
                  Navigator.pop(ctx);
                  _openEditLog(log);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                ),
                title: const Text('Delete Reading', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red, fontSize: 14)),
                subtitle: const Text('Permanently remove this date\'s reading', style: TextStyle(fontSize: 12)),
                onTap: () {
                  Navigator.pop(ctx);
                  _confirmDeleteLog(log);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDeleteLog(DailyLogModel log) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
        title: const Text('Delete Reading', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        content: Text('Are you sure you want to permanently delete the reading for ${log.logDate}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              setState(() => _isLoadingSheet = true);
              try {
                await ApiService.deleteLog(widget.patient.id, log.id);
                _fetchStats();
                _fetchMonthlySheet();
              } catch (e) {
                setState(() => _isLoadingSheet = false);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
                  );
                }
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  int? _calcAvg(List<DailyLogModel> logs, int? Function(DailyLogModel) getter) {
    final vals = logs.map(getter).where((v) => v != null).cast<int>().toList();
    if (vals.isEmpty) return null;
    return (vals.reduce((a, b) => a + b) / vals.length).round();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F6F5),
      appBar: AppBar(
        title: Text('${widget.patient.name} - Reports'),
        backgroundColor: Colors.white,
        elevation: 0.5,
        foregroundColor: const Color(0xFF12201C),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf, color: Colors.redAccent),
            tooltip: 'Download PDF Report',
            onPressed: () => _showMonthPdfDialog(),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Top Header & Segmented Switcher (Overview vs Sheet View)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        widget.patient.name,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF12201C),
                        ),
                      ),
                      Text(
                        'Target: ${widget.patient.targetLow}–${widget.patient.targetHigh} mg/dL',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF5F726C)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Segmented Switcher
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFD9EFEB),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    padding: const EdgeInsets.all(3),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedTab = 0),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: _selectedTab == 0 ? const Color(0xFF0F766E) : Colors.transparent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'Overview',
                                style: TextStyle(
                                  color: _selectedTab == 0 ? Colors.white : const Color(0xFF12201C),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              setState(() => _selectedTab = 1);
                              _fetchMonthlySheet();
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: _selectedTab == 1 ? const Color(0xFF0F766E) : Colors.transparent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              alignment: Alignment.center,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.table_chart_outlined,
                                    size: 15,
                                    color: _selectedTab == 1 ? Colors.white : const Color(0xFF12201C),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Monthly Sheet',
                                    style: TextStyle(
                                      color: _selectedTab == 1 ? Colors.white : const Color(0xFF12201C),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),

            // View Content
            Expanded(
              child: _selectedTab == 0 ? _buildOverviewView() : _buildSheetView(),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // VIEW 1: OVERVIEW / SUMMARY
  // ==========================================
  Widget _buildOverviewView() {
    if (_isLoadingStats) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFF0F766E)));
    }

    if (_statsErrorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_statsErrorMessage!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: _fetchStats, child: const Text('Retry')),
          ],
        ),
      );
    }

    final avg = _stats['average'] ?? '--';
    final inRange = _stats['time_in_range_percent'] ?? 0;
    final highPercent = _stats['high_percent'] ?? 0;
    final lowPercent = _stats['low_percent'] ?? 0;
    final totalReadings = _stats['total_readings'] ?? 0;
    final mealAvgs = _stats['meal_averages'] as Map<String, dynamic>? ?? {};
    final needsAttention = _stats['needs_attention'] as List<dynamic>? ?? [];

    return RefreshIndicator(
      onRefresh: _fetchStats,
      color: const Color(0xFF0F766E),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Monthly Sheet Card (Exact replica of user's mock)
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Monthly Sheet',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF12201C),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Poore mahine ki sugar aur insulin readings ek table mein dekhein.',
                    style: TextStyle(fontSize: 13, color: Color(0xFF5F726C)),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F766E),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        elevation: 0,
                      ),
                      icon: const Icon(Icons.table_chart_outlined, size: 20),
                      label: const Text(
                        'Sheet View kholein',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      onPressed: () {
                        setState(() => _selectedTab = 1);
                        _fetchMonthlySheet();
                      },
                    ),
                  ),
                ],
              ),
            ),

            // Period Selector (7 days vs 30 days)
            Row(
              children: [
                _buildFilterChip('Last 7 Days', 7),
                const SizedBox(width: 8),
                _buildFilterChip('Last 30 Days', 30),
                const Spacer(),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                    side: BorderSide(color: Colors.red.shade300),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  ),
                  icon: const Icon(Icons.picture_as_pdf, size: 16),
                  label: const Text('PDF Sheet', style: TextStyle(fontSize: 12)),
                  onPressed: () => _showMonthPdfDialog(),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Main Average Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F766E), Color(0xFF134E4A)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0F766E).withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'PERIOD AVERAGE',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
                      Text(
                        'Target: ${widget.patient.targetLow}–${widget.patient.targetHigh} mg/dL',
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '$avg',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 44,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'mg/dL',
                        style: TextStyle(color: Colors.white70, fontSize: 16),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Based on $totalReadings recorded sugar tests',
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Stats Breakdown Grid
            Row(
              children: [
                Expanded(
                  child: _buildMetricTile(
                    label: 'In Target',
                    value: '$inRange%',
                    color: const Color(0xFF10B981),
                    icon: Icons.check_circle_outline,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildMetricTile(
                    label: 'High Sugar',
                    value: '$highPercent%',
                    color: const Color(0xFFEF4444),
                    icon: Icons.arrow_upward,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildMetricTile(
                    label: 'Low Sugar',
                    value: '$lowPercent%',
                    color: const Color(0xFFF59E0B),
                    icon: Icons.arrow_downward,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Meal-wise Averages
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Meal Averages',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _buildMealAvgRow('Nashta (Breakfast)', mealAvgs['nashta']?['average']),
                  const Divider(height: 16),
                  _buildMealAvgRow('Lunch', mealAvgs['lunch']?['average']),
                  const Divider(height: 16),
                  _buildMealAvgRow('Dinner', mealAvgs['dinner']?['average']),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Needs Attention / Doctor Review Alerts
            if (needsAttention.isNotEmpty) ...[
              const Text(
                'Needs Attention (Doctor Review)',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 10),
              ...needsAttention.map((item) {
                final isHigh = item['badge_type'] == 'high';
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isHigh ? Colors.red.shade50 : const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isHigh ? Colors.red.shade200 : Colors.amber.shade300,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isHigh ? Icons.warning_rounded : Icons.info_outline,
                        color: isHigh ? Colors.red : Colors.amber.shade800,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item['title'] ?? '',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: isHigh ? Colors.red.shade900 : Colors.amber.shade900,
                              ),
                            ),
                            Text(
                              '${item['date']} • ${item['detail']}',
                              style: TextStyle(
                                fontSize: 11,
                                color: isHigh ? Colors.red.shade700 : Colors.amber.shade800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  // ==========================================
  // VIEW 2: MONTHLY SHEET (TABLE VIEW)
  // ==========================================
  Widget _buildSheetView() {
    final prevMonthStr = _shortMonthNames[(_sheetMonth + 10) % 12];
    final nextMonthStr = _shortMonthNames[_sheetMonth % 12];

    final filteredLogs = _filterDate == null
        ? _monthLogs
        : _monthLogs.where((log) {
            try {
              final parts = log.logDate.split('T').first.trim().split('-');
              return int.parse(parts[0]) == _filterDate!.year &&
                  int.parse(parts[1]) == _filterDate!.month &&
                  int.parse(parts[2]) == _filterDate!.day;
            } catch (_) {
              return false;
            }
          }).toList();

    final avgBreakfast = _calcAvg(filteredLogs, (l) => l.nashtaSugarBefore ?? l.nashtaSugar);
    final avgDinner = _calcAvg(filteredLogs, (l) => l.dinnerSugarBefore ?? l.dinnerSugar);

    return RefreshIndicator(
      onRefresh: _fetchMonthlySheet,
      color: const Color(0xFF0F766E),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Bar: Back to Overview & Month Subtitle
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF0F766E),
                    padding: EdgeInsets.zero,
                  ),
                  icon: const Icon(Icons.arrow_back, size: 16),
                  label: const Text(
                    'Reports Overview',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  onPressed: () => setState(() => _selectedTab = 0),
                ),
                Text(
                  '${_monthNames[_sheetMonth - 1]} $_sheetYear',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF12201C),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),

            // Controls Card: Navigation, Filter Date & Logged Months
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Month Navigator (‹ Oct [November] [2026] Dec ›)
                  Row(
                    children: [
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        onPressed: () => _shiftMonth(-1),
                        child: Text(
                          '‹ $prevMonthStr',
                          style: const TextStyle(fontSize: 12, color: Color(0xFF12201C), fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFD9EFEB),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<int>(
                              value: _sheetMonth,
                              isExpanded: true,
                              style: const TextStyle(color: Color(0xFF0F766E), fontWeight: FontWeight.bold, fontSize: 13),
                              items: List.generate(12, (i) {
                                return DropdownMenuItem(
                                  value: i + 1,
                                  child: Text(_monthNames[i]),
                                );
                              }),
                              onChanged: (newM) {
                                if (newM != null && newM != _sheetMonth) {
                                  setState(() {
                                    _sheetMonth = newM;
                                    _filterDate = null;
                                  });
                                  _fetchMonthlySheet();
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            value: _sheetYear,
                            style: const TextStyle(color: Color(0xFF12201C), fontWeight: FontWeight.bold, fontSize: 13),
                            items: [2024, 2025, 2026, 2027, 2028].map((y) {
                              return DropdownMenuItem(value: y, child: Text('$y'));
                            }).toList(),
                            onChanged: (newY) {
                              if (newY != null && newY != _sheetYear) {
                                setState(() {
                                  _sheetYear = newY;
                                  _filterDate = null;
                                });
                                _fetchMonthlySheet();
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        onPressed: () => _shiftMonth(1),
                        child: Text(
                          '$nextMonthStr ›',
                          style: const TextStyle(fontSize: 12, color: Color(0xFF12201C), fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),

                  // Filter Date Row
                  const SizedBox(height: 10),
                  const Divider(height: 1, color: Color(0xFFE2E8F0)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Text(
                        'Filter Date: ',
                        style: TextStyle(fontSize: 12, color: Color(0xFF5F726C), fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: _pickFilterDate,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: _filterDate != null ? const Color(0xFFD9EFEB) : const Color(0xFFF1F5F9),
                            border: Border.all(color: const Color(0xFFCBD5E1)),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.calendar_today,
                                size: 13,
                                color: _filterDate != null ? const Color(0xFF0F766E) : const Color(0xFF5F726C),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _filterDate != null ? DateFormat('MMM d, yyyy').format(_filterDate!) : 'All Days',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: _filterDate != null ? FontWeight.bold : FontWeight.normal,
                                  color: _filterDate != null ? const Color(0xFF0F766E) : const Color(0xFF12201C),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_filterDate != null) ...[
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: () => setState(() => _filterDate = null),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: Color(0xFFE2E8F0),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.close, size: 14, color: Color(0xFF5F726C)),
                          ),
                        ),
                      ],
                    ],
                  ),

                  // Logged Months Chips
                  if (_loggedMonths.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Divider(height: 1, color: Color(0xFFE2E8F0)),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Text(
                          'Logged: ',
                          style: TextStyle(fontSize: 11, color: Color(0xFF5F726C), fontWeight: FontWeight.w600),
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: _loggedMonths.map((lm) {
                                final y = lm['y'] is int ? lm['y'] : int.parse(lm['y'].toString());
                                final m = lm['m'] is int ? lm['m'] : int.parse(lm['m'].toString());
                                final count = lm['count'] ?? 0;
                                final isCur = y == _sheetYear && m == _sheetMonth;
                                final label = '${_shortMonthNames[m - 1]} $y ($count)';
                                return Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ActionChip(
                                    label: Text(label),
                                    backgroundColor: isCur ? const Color(0xFF0F766E) : const Color(0xFFF1F5F9),
                                    labelStyle: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: isCur ? Colors.white : const Color(0xFF12201C),
                                    ),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                                    padding: const EdgeInsets.symmetric(horizontal: 4),
                                    onPressed: () {
                                      setState(() {
                                        _sheetYear = y;
                                        _sheetMonth = m;
                                        _filterDate = null;
                                      });
                                      _fetchMonthlySheet();
                                    },
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Table Card
            if (_isLoadingSheet)
              Container(
                padding: const EdgeInsets.all(40),
                alignment: Alignment.center,
                child: const CircularProgressIndicator(color: Color(0xFF0F766E)),
              )
            else if (_sheetErrorMessage != null)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Text(_sheetErrorMessage!, style: const TextStyle(color: Colors.red)),
                    const SizedBox(height: 12),
                    ElevatedButton(onPressed: _fetchMonthlySheet, child: const Text('Retry')),
                  ],
                ),
              )
            else
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFE6ECEA)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Column(
                    children: [
                      // Scrollable Table
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          showCheckboxColumn: false,
                          columnSpacing: 18,
                          horizontalMargin: 12,
                          headingRowHeight: 44,
                          dataRowMinHeight: 46,
                          dataRowMaxHeight: 52,
                          headingRowColor: WidgetStateProperty.all(const Color(0xFF12201C)),
                          headingTextStyle: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                            letterSpacing: 0.6,
                          ),
                          columns: const [
                            DataColumn(label: Text('DATE')),
                            DataColumn(label: Text('BREAKFAST')),
                            DataColumn(label: Text('INS. AM')),
                            DataColumn(label: Text('LUNCH')),
                            DataColumn(label: Text('DINNER')),
                            DataColumn(label: Text('INS. PM')),
                            DataColumn(label: Text('NOTES')),
                          ],
                          rows: filteredLogs.map((log) {
                            return DataRow(
                              onSelectChanged: (_) => _onRowOptions(log),
                              cells: [
                                DataCell(_buildDateCell(log)),
                                DataCell(_buildSugarCell(log.nashtaSugarBefore ?? log.nashtaSugar, log.nashtaTime)),
                                DataCell(_buildInsulinCell(log.insulinMorning)),
                                DataCell(_buildSugarCell(log.lunchSugarBefore ?? log.lunchSugar, log.lunchTime)),
                                DataCell(_buildSugarCell(log.dinnerSugarBefore ?? log.dinnerSugar, log.dinnerTime)),
                                DataCell(_buildInsulinCell(log.insulinNight)),
                                DataCell(_buildNotesCell(log)),
                              ],
                            );
                          }).toList(),
                        ),
                      ),

                      // Empty State if no logs
                      if (filteredLogs.isEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                          alignment: Alignment.center,
                          child: Column(
                            children: [
                              Icon(Icons.event_busy, size: 48, color: Colors.grey.shade400),
                              const SizedBox(height: 10),
                              Text(
                                'No records available for ${_monthNames[_sheetMonth - 1]} $_sheetYear.',
                                style: const TextStyle(fontSize: 14, color: Color(0xFF5F726C)),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),

            // Legend
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFDE8DC),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      '191',
                      style: TextStyle(
                        color: Color(0xFFA53A12),
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Above high limit (>${widget.patient.targetHigh})',
                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF5F726C)),
                  ),
                  const SizedBox(width: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFFA53A12), width: 1.5),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      '?',
                      style: TextStyle(color: Color(0xFFA53A12), fontWeight: FontWeight.bold, fontSize: 10),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'Unclear / Doctor check',
                    style: TextStyle(fontSize: 11.5, color: Color(0xFF5F726C)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Side-by-Side Monthly Stats Cards (Avg Breakfast & Avg Dinner)
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Avg Breakfast', style: TextStyle(fontSize: 12, color: Color(0xFF5F726C))),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              avgBreakfast != null ? '$avgBreakfast' : '--',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF12201C),
                              ),
                            ),
                            if (avgBreakfast != null) ...[
                              const SizedBox(width: 4),
                              const Text('mg/dL', style: TextStyle(fontSize: 12, color: Color(0xFF5F726C))),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Avg Dinner', style: TextStyle(fontSize: 12, color: Color(0xFF5F726C))),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              avgDinner != null ? '$avgDinner' : '--',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF12201C),
                              ),
                            ),
                            if (avgDinner != null) ...[
                              const SizedBox(width: 4),
                              const Text('mg/dL', style: TextStyle(fontSize: 12, color: Color(0xFF5F726C))),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Export PDF Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF12201C),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
                  elevation: 0,
                ),
                icon: const Icon(Icons.download, size: 19),
                label: Text(
                  '⬇ Export PDF (${_shortMonthNames[_sheetMonth - 1]} $_sheetYear)',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                onPressed: () => _showMonthPdfDialog(_sheetMonth, _sheetYear),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // TABLE CELL BUILDERS
  // ==========================================
  Widget _buildDateCell(DailyLogModel log) {
    String dayLabel = '';
    try {
      final parts = log.logDate.split('T').first.trim().split('-');
      if (parts.length == 3) {
        final d = int.parse(parts[2]);
        final m = int.parse(parts[1]);
        dayLabel = '$d ${_shortMonthNames[m - 1]}';
      } else {
        dayLabel = log.logDate;
      }
    } catch (_) {
      dayLabel = log.logDate;
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          dayLabel,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13.5,
            color: Color(0xFF12201C),
          ),
        ),
      ],
    );
  }

  Widget _buildSugarCell(int? value, String? time) {
    if (value == null) {
      return const Text('-', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 14));
    }

    final isHigh = value > widget.patient.targetHigh;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isHigh)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFFDE8DC),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '$value',
              style: const TextStyle(
                color: Color(0xFFA53A12),
                fontWeight: FontWeight.bold,
                fontSize: 13.5,
              ),
            ),
          )
        else
          Text(
            '$value',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: Color(0xFF12201C),
            ),
          ),
        if (time != null && time.isNotEmpty)
          Text(
            time,
            style: const TextStyle(fontSize: 9.5, color: Color(0xFF5F726C)),
          ),
      ],
    );
  }

  Widget _buildInsulinCell(double? value) {
    if (value == null) {
      return const Text('-', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 14));
    }
    return Text(
      value.toStringAsFixed(0),
      style: const TextStyle(fontSize: 13.5, color: Color(0xFF12201C), fontWeight: FontWeight.w500),
    );
  }

  Widget _buildNotesCell(DailyLogModel log) {
    final hasNote = log.notes != null && log.notes!.trim().isNotEmpty;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (log.needsCheck)
          Container(
            margin: const EdgeInsets.only(right: 6),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFA53A12), width: 1.5),
              borderRadius: BorderRadius.circular(4),
              color: const Color(0xFFFEF3C7),
            ),
            child: const Text(
              '?',
              style: TextStyle(
                color: Color(0xFFA53A12),
                fontWeight: FontWeight.bold,
                fontSize: 10,
              ),
            ),
          ),
        Text(
          hasNote ? log.notes! : '-',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            color: hasNote ? const Color(0xFF334155) : const Color(0xFF94A3B8),
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String label, int days) {
    final isSelected = _selectedDays == days;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: const Color(0xFF0F766E),
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : const Color(0xFF1E293B),
        fontWeight: FontWeight.bold,
        fontSize: 12,
      ),
      onSelected: (val) {
        if (val) {
          setState(() {
            _selectedDays = days;
          });
          _fetchStats();
        }
      },
    );
  }

  Widget _buildMetricTile({
    required String label,
    required String value,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
          ),
        ],
      ),
    );
  }

  Widget _buildMealAvgRow(String meal, dynamic avgVal) {
    final valStr = avgVal != null ? '$avgVal mg/dL' : 'No records';
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(meal, style: const TextStyle(fontSize: 14, color: Color(0xFF334155))),
        Text(
          valStr,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Color(0xFF0F766E),
          ),
        ),
      ],
    );
  }
}
