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
  // Tab: 0 = Summary & Analytics, 1 = Monthly Sheet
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
        title: const Row(
          children: [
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
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Day Log: ${log.logDate}',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                      ),
                      Text(
                        'Target Range: ${widget.patient.targetLow}–${widget.patient.targetHigh} mg/dL',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20, color: Color(0xFF64748B)),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Detailed Readings Breakdown Card
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    _buildDetailRow('🌅 Breakfast (Nashta)', log.nashtaSugarBefore, log.nashtaSugarAfter, log.insulinMorning, log.nashtaTime),
                    const Divider(height: 16),
                    _buildDetailRow('☀️ Lunch', log.lunchSugarBefore, log.lunchSugarAfter, log.insulinLunch, log.lunchTime),
                    const Divider(height: 16),
                    _buildDetailRow('🌙 Dinner', log.dinnerSugarBefore, log.dinnerSugarAfter, log.insulinNight, log.dinnerTime),
                  ],
                ),
              ),

              if (log.notes != null && log.notes!.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.notes, size: 18, color: Color(0xFFD97706)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          log.notes!,
                          style: const TextStyle(fontSize: 12, color: Color(0xFF92400E)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F766E),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit Reading', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openEditLog(log);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFEF4444),
                      side: const BorderSide(color: Color(0xFFEF4444)),
                      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('Delete', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _confirmDeleteLog(log);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String mealTitle, int? before, int? after, double? insulin, String? time) {
    final hasReading = before != null || after != null || (insulin != null && insulin > 0);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          mealTitle,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF0F172A)),
        ),
        if (!hasReading)
          const Text('No reading', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12))
        else
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (before != null)
                Text(
                  '$before mg',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F766E)),
                ),
              if (before != null && after != null)
                const Text(' / ', style: TextStyle(color: Colors.grey)),
              if (after != null)
                Text(
                  'After: $after',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF0F766E)),
                ),
              if (insulin != null && insulin > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF2FF),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '💉${insulin.toStringAsFixed(0)}u',
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF4F46E5)),
                  ),
                ),
              ],
            ],
          ),
      ],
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
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          '${widget.patient.name} - Reports',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        backgroundColor: Colors.white,
        elevation: 0.5,
        foregroundColor: const Color(0xFF0F172A),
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
            // Top Header & Modern Segmented Switcher (Overview vs Sheet View)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.person_outline, size: 18, color: Color(0xFF0F766E)),
                          const SizedBox(width: 6),
                          Text(
                            widget.patient.name,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Text(
                          'Target: ${widget.patient.targetLow}–${widget.patient.targetHigh} mg/dL',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Pill-style Segmented Switcher
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.all(3),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedTab = 0),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: _selectedTab == 0 ? const Color(0xFF0F766E) : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                                boxShadow: _selectedTab == 0
                                    ? [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.08),
                                          blurRadius: 4,
                                          offset: const Offset(0, 1),
                                        ),
                                      ]
                                    : [],
                              ),
                              alignment: Alignment.center,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.insights,
                                    size: 16,
                                    color: _selectedTab == 0 ? Colors.white : const Color(0xFF475569),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Analytics',
                                    style: TextStyle(
                                      color: _selectedTab == 0 ? Colors.white : const Color(0xFF475569),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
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
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: _selectedTab == 1 ? const Color(0xFF0F766E) : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                                boxShadow: _selectedTab == 1
                                    ? [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.08),
                                          blurRadius: 4,
                                          offset: const Offset(0, 1),
                                        ),
                                      ]
                                    : [],
                              ),
                              alignment: Alignment.center,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.table_chart_outlined,
                                    size: 16,
                                    color: _selectedTab == 1 ? Colors.white : const Color(0xFF475569),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Monthly Sheet',
                                    style: TextStyle(
                                      color: _selectedTab == 1 ? Colors.white : const Color(0xFF475569),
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
  // VIEW 1: OVERVIEW / SUMMARY & CHARTS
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
            // Quick Sheet View Card
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD9EFEB),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.table_chart, color: Color(0xFF0F766E), size: 20),
                      ),
                      const SizedBox(width: 12),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Monthly Sheet View',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            'Full month sugar & insulin table',
                            style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F766E),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      icon: const Icon(Icons.calendar_view_month, size: 18),
                      label: const Text(
                        'Open Sheet View',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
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
                    foregroundColor: const Color(0xFFDC2626),
                    side: const BorderSide(color: Color(0xFFFCA5A5)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.picture_as_pdf, size: 15),
                  label: const Text('PDF Sheet', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  onPressed: () => _showMonthPdfDialog(),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Main Period Average Card (Modern Deep Gradient)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0D5C54), Color(0xFF0F766E)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0F766E).withValues(alpha: 0.25),
                    blurRadius: 12,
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
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Target: ${widget.patient.targetLow}–${widget.patient.targetHigh} mg',
                          style: const TextStyle(color: Colors.white, fontSize: 11),
                        ),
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
                        style: TextStyle(color: Colors.white70, fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Calculated from $totalReadings recorded sugar tests',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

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
            const SizedBox(height: 16),

            // Meal-wise Averages Card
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
                    'Meal-wise Average Sugar',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _buildMealAvgRow('🌅 Nashta (Breakfast)', mealAvgs['nashta']?['average']),
                  const Divider(height: 16),
                  _buildMealAvgRow('☀️ Lunch (Dopahar)', mealAvgs['lunch']?['average']),
                  const Divider(height: 16),
                  _buildMealAvgRow('🌙 Dinner (Raat)', mealAvgs['dinner']?['average']),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Doctor Attention Review Alerts
            if (needsAttention.isNotEmpty) ...[
              const Text(
                'Needs Attention (Doctor Review)',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 10),
              ...needsAttention.map((item) {
                final isHigh = item['badge_type'] == 'high';
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isHigh ? const Color(0xFFFEF2F2) : const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isHigh ? const Color(0xFFFECACA) : const Color(0xFFFDE68A),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isHigh ? Icons.warning_rounded : Icons.info_outline,
                        color: isHigh ? const Color(0xFFDC2626) : const Color(0xFFD97706),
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
                                color: isHigh ? const Color(0xFF991B1B) : const Color(0xFF92400E),
                              ),
                            ),
                            Text(
                              '${item['date']} • ${item['detail']}',
                              style: TextStyle(
                                fontSize: 11,
                                color: isHigh ? const Color(0xFFB91C1C) : const Color(0xFFB45309),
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
  // VIEW 2: MONTHLY SHEET (RESPONSIVE - ZERO HORIZONTAL SCROLL)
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

    final avgBreakfast = _calcAvg(filteredLogs, (l) => l.nashtaSugar);
    final avgDinner = _calcAvg(filteredLogs, (l) => l.dinnerSugar);

    return RefreshIndicator(
      onRefresh: _fetchMonthlySheet,
      color: const Color(0xFF0F766E),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Controls Card: Navigation, Filter Date & Logged Months
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Month Navigator Row
                  Row(
                    children: [
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                        onPressed: () => _shiftMonth(-1),
                        child: Text(
                          '‹ $prevMonthStr',
                          style: const TextStyle(fontSize: 12, color: Color(0xFF0F172A), fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFD9EFEB),
                            borderRadius: BorderRadius.circular(10),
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
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            value: _sheetYear,
                            style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 13),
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
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                        onPressed: () => _shiftMonth(1),
                        child: Text(
                          '$nextMonthStr ›',
                          style: const TextStyle(fontSize: 12, color: Color(0xFF0F172A), fontWeight: FontWeight.bold),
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
                        style: TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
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
                                color: _filterDate != null ? const Color(0xFF0F766E) : const Color(0xFF64748B),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _filterDate != null ? DateFormat('MMM d, yyyy').format(_filterDate!) : 'All Days',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: _filterDate != null ? FontWeight.bold : FontWeight.normal,
                                  color: _filterDate != null ? const Color(0xFF0F766E) : const Color(0xFF0F172A),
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
                            child: const Icon(Icons.close, size: 14, color: Color(0xFF64748B)),
                          ),
                        ),
                      ],
                    ],
                  ),

                  // Logged Months Quick Jump Chips
                  if (_loggedMonths.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Divider(height: 1, color: Color(0xFFE2E8F0)),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Text(
                          'Logged: ',
                          style: TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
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
                                      color: isCur ? Colors.white : const Color(0xFF0F172A),
                                    ),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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

            // ==========================================
            // RESPONSIVE LOG SHEET (100% NO HORIZONTAL SCROLL)
            // ==========================================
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
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Column(
                    children: [
                      // Responsive Table Header: Exactly 100% Screen Width, 0 Horizontal Scroll!
                      Container(
                        color: const Color(0xFF0F172A),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        child: const Row(
                          children: [
                            SizedBox(
                              width: 72,
                              child: Text(
                                'DATE',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                'BREAKFAST',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                'LUNCH',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                'DINNER',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Rows (Each row fits on mobile screen, with tap to view/edit)
                      if (filteredLogs.isEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                          alignment: Alignment.center,
                          child: Column(
                            children: [
                              Icon(Icons.event_busy, size: 44, color: Colors.grey.shade400),
                              const SizedBox(height: 10),
                              Text(
                                'No records for ${_monthNames[_sheetMonth - 1]} $_sheetYear.',
                                style: const TextStyle(fontSize: 14, color: Color(0xFF64748B)),
                              ),
                            ],
                          ),
                        )
                      else
                        ...filteredLogs.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final log = entry.value;
                          final isEven = idx % 2 == 0;
                          return _buildResponsiveRow(log, isEven);
                        }),
                    ],
                  ),
                ),
              ),

            // Legend Row
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(color: const Color(0xFFFFEDD5), borderRadius: BorderRadius.circular(4)),
                        child: const Text('191', style: TextStyle(color: Color(0xFFC2410C), fontWeight: FontWeight.bold, fontSize: 10)),
                      ),
                      const SizedBox(width: 4),
                      Text('High (>${widget.patient.targetHigh})', style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(4)),
                        child: const Text('110', style: TextStyle(color: Color(0xFF15803D), fontWeight: FontWeight.bold, fontSize: 10)),
                      ),
                      const SizedBox(width: 4),
                      const Text('In Target', style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(color: const Color(0xFFEEF2FF), borderRadius: BorderRadius.circular(4)),
                        child: const Text('💉30u', style: TextStyle(color: Color(0xFF4F46E5), fontWeight: FontWeight.bold, fontSize: 10)),
                      ),
                      const SizedBox(width: 4),
                      const Text('Insulin', style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
                    ],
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
                          color: Colors.black.withValues(alpha: 0.02),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Avg Breakfast', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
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
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            if (avgBreakfast != null) ...[
                              const SizedBox(width: 4),
                              const Text('mg/dL', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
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
                          color: Colors.black.withValues(alpha: 0.02),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Avg Dinner', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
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
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            if (avgDinner != null) ...[
                              const SizedBox(width: 4),
                              const Text('mg/dL', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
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
                  backgroundColor: const Color(0xFF0F172A),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
                icon: const Icon(Icons.download, size: 19),
                label: Text(
                  '⬇ Export Official PDF (${_shortMonthNames[_sheetMonth - 1]} $_sheetYear)',
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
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
  // RESPONSIVE ROW BUILDER (ZERO HORIZONTAL SCROLL)
  // ==========================================
  Widget _buildResponsiveRow(DailyLogModel log, bool isEven) {
    String dayNum = '';
    String dayName = '';
    try {
      final parts = log.logDate.split('T').first.trim().split('-');
      if (parts.length == 3) {
        final d = DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
        dayNum = '${d.day} ${_shortMonthNames[d.month - 1]}';
        dayName = DateFormat('E').format(d);
      } else {
        dayNum = log.logDate;
      }
    } catch (_) {
      dayNum = log.logDate;
    }

    return InkWell(
      onTap: () => _onRowOptions(log),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isEven ? Colors.white : const Color(0xFFF8FAFC),
          border: const Border(
            bottom: BorderSide(color: Color(0xFFE2E8F0), width: 0.8),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Date Column (72px fixed)
            SizedBox(
              width: 72,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        dayNum,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      if (log.needsCheck) ...[
                        const SizedBox(width: 3),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 0.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            border: Border.all(color: const Color(0xFFEF4444), width: 1),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: const Text('?', style: TextStyle(color: Color(0xFFEF4444), fontSize: 9, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    dayName,
                    style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),

            // Breakfast Column
            Expanded(
              child: _buildMealColumn(
                sugar: log.nashtaSugar,
                insulin: log.insulinMorning,
              ),
            ),

            // Lunch Column
            Expanded(
              child: _buildMealColumn(
                sugar: log.lunchSugar,
                insulin: log.insulinLunch,
              ),
            ),

            // Dinner Column
            Expanded(
              child: _buildMealColumn(
                sugar: log.dinnerSugar,
                insulin: log.insulinNight,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMealColumn({int? sugar, double? insulin}) {
    if (sugar == null && (insulin == null || insulin <= 0)) {
      return const Center(
        child: Text('-', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13, fontWeight: FontWeight.w500)),
      );
    }

    final isHigh = sugar != null && sugar > widget.patient.targetHigh;
    final isLow = sugar != null && sugar < widget.patient.targetLow;

    Color bgColor = const Color(0xFFF1F5F9);
    Color textColor = const Color(0xFF0F172A);

    if (isHigh) {
      bgColor = const Color(0xFFFFEDD5); // Warm Soft Peach/Amber
      textColor = const Color(0xFFC2410C); // Dark Orange/Red
    } else if (isLow) {
      bgColor = const Color(0xFFFEF3C7);
      textColor = const Color(0xFFB45309);
    } else if (sugar != null) {
      bgColor = const Color(0xFFDCFCE7); // Soft Green
      textColor = const Color(0xFF15803D);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (sugar != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '$sugar',
              style: TextStyle(
                color: textColor,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          )
        else
          const Text('-', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12)),
        if (insulin != null && insulin > 0) ...[
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: const Color(0xFFEEF2FF),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              '💉${insulin.toStringAsFixed(0)}u',
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.bold,
                color: Color(0xFF4F46E5),
              ),
            ),
          ),
        ],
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
        color: isSelected ? Colors.white : const Color(0xFF0F172A),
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
        Text(meal, style: const TextStyle(fontSize: 13.5, color: Color(0xFF334155), fontWeight: FontWeight.w500)),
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
