import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

// D-Day계산기 페이지
// 시작일-종료일을 기준으로 계산
class DDayCalculatorPage extends StatefulWidget {
  const DDayCalculatorPage({super.key});

  @override
  State<DDayCalculatorPage> createState() => _DDayCalculatorPageState();
}

class _DDayCalculatorPageState extends State<DDayCalculatorPage> {
  static const _radius = BorderRadius.all(Radius.circular(10));
  static const _shape = RoundedRectangleBorder(borderRadius: _radius);
  static const _coefficients = {
    '2.5단위': 0.08333333333,
    '3단위': 0.1,
    '4단위': 0.125,
    '4.3단위': 0.1428571429,
    '5단위': 0.1666666666,
    '6단위': 0.2,
    '7.5단위': 0.25,
  };
  String? _selectedDose;

  // 정확한 날짜 계산을 위해 DateTime에서 시/분/초를 제거하고 날짜(자정 00:00:00)만 반환
  DateTime _stripTime(DateTime d) => DateTime(d.year, d.month, d.day);
  // 시작 날짜를 년-월-일만 저장할 변수
  DateTime _startDate = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  // 종료 날짜를 저장할 변수 & 사용자의 선택 전까지는 null
  DateTime? _endDate;
  // 과거 날짜를 지정하거나했을때 오류를 띄우기 위한 변수
  String? _errorMessage;
  // 사용자에게 YYMMDD로 입력된 날짜를 YYYY-MM-DD형태로 보여주기위한 변수
  final DateFormat _displayFormatter = DateFormat('yyyy-MM-dd');
  // 시작일 입력 컨트롤러
  final TextEditingController _startCtrl = TextEditingController();
  // 종료일 입력 컨트롤러
  final TextEditingController _endCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _startCtrl.text = DateFormat('yyMMdd').format(_startDate);
  }

  @override
  void dispose() {
    _startCtrl.dispose();
    _endCtrl.dispose();
    super.dispose();
  }

  // YYMMDD 문자열 → DateTime 변환
  // YY > 50이면 1900년대, 이하면 2000년대로 해석
  // 유효하지 않은 월/일이면 FormatException throw
  DateTime _parseYYMMDD(String value) {
    int yearPrefix = int.parse(value.substring(0, 2));
    int fullYear = (yearPrefix > 50 ? 1900 : 2000) + yearPrefix;
    int month = int.parse(value.substring(2, 4));
    int day = int.parse(value.substring(4, 6));

    if (month < 1 || month > 12) throw FormatException('Invalid Month');
    int daysInMonth = DateTime(fullYear, month + 1, 0).day;
    if (day < 1 || day > daysInMonth) throw FormatException('Invalid Day');

    return DateTime(fullYear, month, day);
  }

  void _onDateTextChanged(bool isStart, String value) {
    if (value.length != 6) return;
    try {
      DateTime parsed = _parseYYMMDD(value);
      setState(() {
        if (isStart) {
          _startDate = parsed;
        } else {
          _endDate = parsed;
        }
        _validateDates();
      });
    } catch (e) {
      setState(() {});
    }
  }

  // 달력 아이콘 탭 시 날짜 피커 오픈
  // 종료일 미선택 상태면 오늘 +90일(3개월)을 기본 표시
  Future<void> _pickDate({required bool isStart}) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: isStart
          ? _startDate
          : (_endDate ?? _stripTime(DateTime.now().add(const Duration(days: 90)))),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Colors.indigo, // 선택된 날짜 배경색
              onPrimary: Colors.white, // 선택된 날짜 글자색
              onSurface: Colors.black87, // 기본 글자색
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      DateTime stripped = _stripTime(picked);
      setState(() {
        if (isStart) {
          _startDate = stripped;
          _startCtrl.text = DateFormat('yyMMdd').format(stripped);
        } else {
          _endDate = stripped;
          _endCtrl.text = DateFormat('yyMMdd').format(stripped);
        }
        _validateDates();
      });
    }
  }

  // 날짜 유효성 검사
  // _endDate null이면 오류 없음, 종료일 < 시작일이면 오류 메시지 설정
  void _validateDates() {
    if (_endDate == null) {
      _errorMessage = null;
      return;
    }
    if (_endDate!.isBefore(_startDate)) {
      _errorMessage = '종료일은 시작일 이후여야 합니다.';
    } else {
      _errorMessage = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final int? dDay = (_endDate != null && _errorMessage == null)
        ? _endDate!.difference(_startDate).inDays
        : null;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bool isWideScreen = constraints.maxWidth >= 700;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: isWideScreen
                  ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildLeftPanel(dDay)),
                  const SizedBox(width: 32),
                  Expanded(child: _buildRightPanel()),
                ],
              )
                  : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildLeftPanel(dDay),
                  const SizedBox(height: 32),
                  const Divider(),
                  const SizedBox(height: 16),
                  _buildRightPanel(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildLeftPanel(int? dDay) {
    final dose = _selectedDose;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildDateInputRow(
          label: '시작일',
          controller: _startCtrl,
          date: _startDate,
          isStart: true,
          onTodayPressed: () {
            setState(() {
              _startDate = _stripTime(DateTime.now());
              _startCtrl.text = DateFormat('yyMMdd').format(_startDate);
              _validateDates();
            });
          },
        ),
        const SizedBox(height: 16),
        if (dDay == null)
          Text(
            _errorMessage ?? '종료일을 선택해주세요',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: _errorMessage == null ? Colors.indigo : Colors.red,
            ),
          )
        else
          _buildMetric('그날까지', '$dDay', '일', 46, 80),
        const SizedBox(height: 16),
        const Text('용량 선택', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xFFF0F2F7),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              for (final label in _coefficients.keys)
                Expanded(child: _buildDoseButton(label, dose == label)),
            ],
          ),
        ),
        if (dose != null && dDay != null) ...[
          const SizedBox(height: 16),
          _buildMetric(
            '$dose 필요량',
            (dDay * _coefficients[dose]!).toStringAsFixed(1),
            '개',
            36,
            64,
          ),
          const SizedBox(height: 8),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    shape: _shape,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: () => _copyPrescription(dose, includeOral: false),
                  child: _actionLabel(Icons.copy, '호르몬만 복사'),
                ),
              ),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    shape: _shape,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: () => _copyPrescription(dose, includeOral: true),
                  child: _actionLabel(Icons.medication, '먹는 약 포함 복사'),
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.red.shade700,
                  foregroundColor: Colors.white,
                  shape: _shape,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 48),
                ),
                onPressed: _openParkingSite,
                child: _actionLabel(Icons.directions_car_rounded, '주차등록'),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildDoseButton(String label, bool selected) {
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          shape: _shape,
          side: BorderSide.none,
          padding: const EdgeInsets.symmetric(horizontal: 2),
          minimumSize: const Size(0, 48),
          backgroundColor: selected ? Colors.indigo.shade800 : Colors.transparent,
          foregroundColor: selected ? Colors.white : const Color(0xFF505C71),
          animationDuration: const Duration(milliseconds: 160),
        ),
        onPressed: () => setState(() => _selectedDose = label),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label.replaceFirst('단위', ''),
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }

  Widget _actionLabel(IconData icon, String label) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        spacing: 6,
        children: [Icon(icon, size: 18), Text(label)],
      ),
    );
  }

  Widget _buildMetric(
    String label,
    String value,
    String suffix,
    double labelSize,
    double valueSize,
  ) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text.rich(
        TextSpan(
          text: '$label ',
          children: [
            TextSpan(
              text: value,
              style: TextStyle(
                fontSize: valueSize,
                fontWeight: FontWeight.w900,
                color: Colors.indigo.shade800,
              ),
            ),
            TextSpan(text: suffix),
          ],
        ),
        style: TextStyle(
          fontSize: labelSize,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF74819B),
        ),
      ),
    );
  }

  Widget _buildRightPanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildDateInputRow(
          label: '종료일',
          controller: _endCtrl,
          date: _endDate,
          isStart: false,
        ),
        const SizedBox(height: 12),

        Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade300),
            borderRadius: BorderRadius.circular(12),
          ),
          child: CalendarDatePicker(
            key: ValueKey(_endDate),
            initialDate: _endDate ?? _stripTime(DateTime.now().add(const Duration(days: 90))),
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
            onDateChanged: (picked) {
              DateTime stripped = _stripTime(picked);
              setState(() {
                _endDate = stripped;
                _endCtrl.text = DateFormat('yyMMdd').format(stripped);
                _validateDates();
              });
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDateInputRow({
    required String label,
    required TextEditingController controller,
    required DateTime? date,
    required bool isStart,
    VoidCallback? onTodayPressed,
  }) {
    bool isError = false;
    if (controller.text.length == 6) {
      try {
        _parseYYMMDD(controller.text);
      } catch (e) {
        isError = true;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 36),
              child: Center(
                child: Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
            ),
            Row(
              children: [
                Text(
                  date != null ? _displayFormatter.format(date) : '선택 안 됨',
                  style: TextStyle(
                    fontSize: 14,
                    color: date != null ? Colors.black87 : Colors.grey.shade500,
                  ),
                ),
                //오늘 버튼
                if (onTodayPressed != null) ...[
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: onTodayPressed,
                    borderRadius: _radius,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.indigo.shade50,
                        border: Border.all(color: Colors.indigo.shade200),
                        borderRadius: _radius,
                      ),
                      child: const Text(
                        '오늘',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.indigo,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: isError ? Colors.red : Colors.grey.shade300),
            borderRadius: _radius,
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  decoration: InputDecoration(
                    hintText: 'YYMMDD',
                    hintStyle: const TextStyle(color: Colors.black26, fontSize: 16),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    errorText: isError ? '' : null,
                    errorStyle: const TextStyle(height: 0),
                  ),
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 2),
                  onChanged: (val) => _onDateTextChanged(isStart, val),
                ),
              ),
              Container(width: 1, height: 24, color: Colors.grey.shade300, margin: const EdgeInsets.symmetric(horizontal: 8)),
              IconButton(
                style: IconButton.styleFrom(shape: _shape),
                onPressed: () => _pickDate(isStart: isStart),
                icon: const Icon(Icons.calendar_month, size: 24, color: Colors.indigo),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openParkingSite() async {
    final url = Uri.parse('https://bphyosung.parkingweb.kr');
    try {
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
    } on PlatformException {
      // 브라우저 실행 실패 시 아래에서 직접 열 수 있는 주소를 안내합니다.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('주차 페이지를 열 수 없습니다. $url')));
  }

  Future<void> _copyPrescription(String dose, {required bool includeOral}) async {
    final text = includeOral
        ? 'D C ($dose) > 호르몬: 개 먹는 약: 알 처방부탁드려요. (호르몬: 개/먹는 약: 알 보유)'
        : 'D C ($dose) > 호르몬: 개 처방부탁드려요.(호르몬: 개 보유)';
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    final type = includeOral ? '먹는 약 포함' : '호르몬만';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$dose ($type) 문구를 복사했습니다.')));
  }
}
