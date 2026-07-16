/// MINI02 gateway firmware capability from BLE advertisement service data.
class Mini02DeviceType {
  Mini02DeviceType._();

  /// V1.X firmware (Android `0x70`).
  static const int v1 = 0x70;

  /// V2.X firmware (Android `0x71`).
  static const int v2 = 0x71;

  /// Manufacturer data company ID for first-config detection.
  static const int manufacturerCompanyId = 0xAA0B;

  static bool isV1(int deviceType) => deviceType == v1;

  static bool isV2(int deviceType) => deviceType == v2;

  static bool isSupported(int deviceType) => isV1(deviceType) || isV2(deviceType);
}
