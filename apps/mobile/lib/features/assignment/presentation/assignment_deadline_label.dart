import 'package:shared_domain/shared_domain.dart';

String assignmentDateOnlyLabel(DateTime instant) {
  final civil = JapanTime.civil(instant);
  return '${civil.month}月${civil.day}日（時刻指定なし）';
}
