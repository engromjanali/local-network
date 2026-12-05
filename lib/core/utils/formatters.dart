/// Human-readable sizes and speeds.
abstract final class Formatters {
  static String bytes(num value) {
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    var v = value.toDouble();
    var i = 0;
    while (v >= 1024 && i < units.length - 1) {
      v /= 1024;
      i++;
    }
    return i == 0
        ? '${v.toInt()} B'
        : '${v.toStringAsFixed(v < 10 ? 1 : 0)} ${units[i]}';
  }

  static String speed(num bytesPerSecond) => '${bytes(bytesPerSecond)}/s';
}
