const Duration jakartaOffset = Duration(hours: 7);

const List<String> jamOptions = [
  '08:00',
  '09:00',
  '10:00',
  '11:00',
  '12:00',
  '13:00',
  '14:00',
  '15:00',
  '16:00',
  '17:00',
  '18:00',
  '19:00',
  '20:00',
  '21:00',
  '22:00',
];

int jamKe(String time) => int.tryParse(time.split(':').first) ?? 0;

String formatJam(String time) => time.padLeft(5, '0').replaceFirst(':', ' : ');

String formatTanggalInput(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

String formatTanggalTampil(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/'
    '${date.year}';

DateTime waktuJakarta(DateTime now) {
  final shifted = now.toUtc().add(jakartaOffset);
  return DateTime(shifted.year, shifted.month, shifted.day, shifted.hour);
}

bool samaHari(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

DateTime hariJakarta(DateTime now) {
  final jakarta = waktuJakarta(now);
  return DateTime(jakarta.year, jakarta.month, jakarta.day);
}

({DateTime date, String startTime, String endTime}) jadwalAwal(DateTime now) {
  final jakarta = waktuJakarta(now);
  final today = DateTime(jakarta.year, jakarta.month, jakarta.day);
  final tomorrow = today.add(const Duration(days: 1));
  final startHour = jakarta.hour < 8 ? 8 : jakarta.hour + 1;

  if (startHour >= 22) {
    return (date: tomorrow, startTime: '08:00', endTime: '10:00');
  }

  final endHour = startHour + 2 > 22 ? 22 : startHour + 2;
  return (
    date: today,
    startTime: '${startHour.toString().padLeft(2, '0')}:00',
    endTime: '${endHour.toString().padLeft(2, '0')}:00',
  );
}

bool jamSudahLewat(DateTime date, String time, DateTime now) {
  final jakarta = waktuJakarta(now);
  return samaHari(date, jakarta) && jamKe(time) <= jakarta.hour;
}

({DateTime date, String startTime, String endTime}) sesuaikanSaatGantiTanggal({
  required DateTime nextDate,
  required String startTime,
  required String endTime,
  required DateTime now,
}) {
  final chosen = DateTime(nextDate.year, nextDate.month, nextDate.day);
  final jakarta = waktuJakarta(now);
  final today = DateTime(jakarta.year, jakarta.month, jakarta.day);

  if (!samaHari(chosen, today)) {
    return (date: chosen, startTime: startTime, endTime: endTime);
  }

  final minStartHour = jakarta.hour < 8 ? 8 : jakarta.hour + 1;
  if (minStartHour >= 22) {
    return (
      date: today.add(const Duration(days: 1)),
      startTime: '08:00',
      endTime: '10:00',
    );
  }

  var nextStart = startTime;
  var nextEnd = endTime;
  if (jamKe(nextStart) < minStartHour) {
    nextStart = '${minStartHour.toString().padLeft(2, '0')}:00';
    if (jamKe(nextEnd) <= minStartHour) {
      final endHour = minStartHour + 2 > 22 ? 22 : minStartHour + 2;
      nextEnd = '${endHour.toString().padLeft(2, '0')}:00';
    }
  }
  return (date: chosen, startTime: nextStart, endTime: nextEnd);
}
