class VehicleIdentity {
  const VehicleIdentity({this.plate = '', this.vehicle = ''});
  final String plate;
  final String vehicle;

  factory VehicleIdentity.fromInput(String plate, String vehicle) => VehicleIdentity(
    plate: _clean(plate, 24).toUpperCase(),
    vehicle: _clean(vehicle, 80),
  );

  static String _clean(String text, int limit) {
    final cleaned = text.replaceAll(RegExp(r'[^A-Za-z0-9À-ÿ .()/&+-]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ').trim();
    return cleaned.length > limit ? cleaned.substring(0, limit).trim() : cleaned;
  }

  bool get isEmpty => plate.isEmpty && vehicle.isEmpty;
  Map<String, String> toJson() => {'plate': plate, 'vehicle': vehicle};

  factory VehicleIdentity.fromJson(Object? value) {
    if (value is! Map || value['plate'] is! String || value['vehicle'] is! String) {
      throw const FormatException('Identificação inválida.');
    }
    return VehicleIdentity.fromInput(value['plate'] as String, value['vehicle'] as String);
  }

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final compact = q.replaceAll(RegExp(r'[^a-z0-9]'), '');
    return vehicle.toLowerCase().contains(q) ||
        (compact.isNotEmpty && plate.toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]'), '').contains(compact));
  }
}
