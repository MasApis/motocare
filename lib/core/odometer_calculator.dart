/// Logika murni perhitungan odometer dan rata-rata KM harian sesuai docs/SPEC.md bagian 2.1
library;

/// Nilai default asumsi rata-rata KM harian jika data belum mencukupi
const double kDefaultDailyAverageKm = 20.0;

/// Ambang minimal selisih hari antar catatan untuk menghitung rata-rata harian
const int kMinDaysDifferenceForAverage = 3;

/// Rentang waktu pencatatan yang diperhitungkan (30 hari terakhir)
const int kOdometerLookbackDays = 30;

/// Model data murni entri odometer untuk kalkulasi di core
class OdometerEntry {
  const OdometerEntry({required this.km, required this.date});

  final int km;
  final DateTime date;
}

/// Menghitung selisih hari kalender murni antara dua tanggal
int calendarDaysDifference(DateTime from, DateTime to) {
  final fromDate = DateTime(from.year, from.month, from.day);
  final toDate = DateTime(to.year, to.month, to.day);
  return toDate.difference(fromDate).inDays;
}

/// Menghitung rata-rata KM harian dari catatan odometer sesuai docs/SPEC.md bagian 2.1:
/// - Dari catatan odometer 30 hari terakhir: `(km terbaru - km tertua) / selisih hari`
/// - Dibutuhkan minimal dua catatan dengan selisih ≥ 3 hari
/// - Jika belum cukup, gunakan perkiraan pemilik, lalu nilai awal 20 km/hari.
double calculateDailyAverageKm(
  List<OdometerEntry> entries, {
  DateTime? referenceDate,
  double? estimatedDailyKm,
}) {
  return resolveDailyMileage(
    entries,
    referenceDate: referenceDate,
    estimatedDailyKm: estimatedDailyKm,
  ).km;
}

({double km, bool isEstimate}) resolveDailyMileage(
  List<OdometerEntry> entries, {
  DateTime? referenceDate,
  double? estimatedDailyKm,
}) {
  final measured = _recordedDailyAverageKm(
    entries,
    referenceDate: referenceDate,
  );
  return (
    km: measured ?? estimatedDailyKm ?? kDefaultDailyAverageKm,
    isEstimate: measured == null,
  );
}

/// Rata-rata terukur. Dua pembacaan bulanan boleh berjarak 28–31 hari.
double? _recordedDailyAverageKm(
  List<OdometerEntry> entries, {
  DateTime? referenceDate,
}) {
  if (entries.length < 2) {
    return null;
  }

  final now = referenceDate ?? DateTime.now();
  final nowDate = DateTime(now.year, now.month, now.day);
  final cutoffDate = nowDate.subtract(
    const Duration(days: kOdometerLookbackDays),
  );

  final datedEntries = entries.where((entry) {
    final entryDate = DateTime(
      entry.date.year,
      entry.date.month,
      entry.date.day,
    );
    return !entryDate.isAfter(nowDate);
  }).toList();

  if (datedEntries.length < 2) {
    return null;
  }

  // Urutkan entri berdasarkan tanggal (lama -> baru), lalu KM jika tanggal sama
  datedEntries.sort((a, b) {
    final dateComp = a.date.compareTo(b.date);
    if (dateComp != 0) return dateComp;
    return a.km.compareTo(b.km);
  });

  final firstRecent = datedEntries.indexWhere(
    (e) => !e.date.isBefore(cutoffDate),
  );
  if (firstRecent < 0) return null;
  var oldest = datedEntries[firstRecent];
  final newest = datedEntries.last;
  if (firstRecent > 0 &&
      calendarDaysDifference(oldest.date, newest.date) <
          kMinDaysDifferenceForAverage) {
    final previous = datedEntries[firstRecent - 1];
    final gap = calendarDaysDifference(previous.date, newest.date);
    if (gap >= 28 && gap <= 31) oldest = previous;
  }

  final daysDiff = calendarDaysDifference(oldest.date, newest.date);
  if (daysDiff < kMinDaysDifferenceForAverage) {
    return null;
  }

  final kmDiff = newest.km - oldest.km;
  if (kmDiff < 0) {
    // Anomali data (KM turun)
    return null;
  }

  return kmDiff / daysDiff;
}

/// Format rata-rata harian untuk pengguna (misal "Sekitar 25 km per hari").
String formatDailyAverageKm(double avgKm) {
  if (avgKm > 0 && avgKm < 1) return 'Kurang dari 1 km per hari';
  final rounded = avgKm.round();
  return 'Sekitar $rounded km per hari';
}
