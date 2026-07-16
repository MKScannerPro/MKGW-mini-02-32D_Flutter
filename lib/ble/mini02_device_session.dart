import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:mini02_flutter/ble/mini02_device_type.dart';
import 'package:mini02_flutter/ble/mini02_ble_client.dart';
import 'package:mini02_flutter/ble/mini02_params_key.dart';
import 'package:mini02_flutter/ble/mini02_uuids.dart';

/// Scan / session metadata for a connected MINI02 gateway.
class Mini02DeviceInfo {
  Mini02DeviceInfo({
    required this.name,
    required this.mac,
    required this.deviceType,
    required this.isFirstConfig,
    required this.rssi,
    required this.bluetoothDevice,
  });

  final String name;
  final String mac;
  final int deviceType;
  final bool isFirstConfig;
  final int rssi;
  final BluetoothDevice bluetoothDevice;

  /// Parses advertisement fields aligned with Android `DeviceScannerActivity`.
  static Mini02DeviceInfo? fromScanResult({
    required ScanResult scanResult,
    required String mac,
  }) {
    final record = scanResult.advertisementData;
    final serviceData = record.serviceData;
    final advUuid = Guid(Mini02Uuids.advServiceData);
    final advBytes = serviceData[advUuid];
    if (advBytes == null || advBytes.length != 1) {
      return null;
    }

    final deviceType = advBytes[0] & 0xFF;
    if (!Mini02DeviceType.isSupported(deviceType)) {
      return null;
    }

    final manufacturerData = record.manufacturerData;
    final isFirstConfig = manufacturerData.isEmpty ||
        manufacturerData.containsKey(Mini02DeviceType.manufacturerCompanyId);

    return Mini02DeviceInfo(
      name: record.advName.isNotEmpty
          ? record.advName
          : scanResult.device.platformName,
      mac: mac,
      deviceType: deviceType,
      isFirstConfig: isFirstConfig,
      rssi: scanResult.rssi,
      bluetoothDevice: scanResult.device,
    );
  }
}

/// High-level session wrapper around [Mini02BleClient].
class Mini02DeviceSession {
  Mini02DeviceSession._({
    required this.deviceInfo,
    required this.client,
  });

  final Mini02DeviceInfo deviceInfo;
  final Mini02BleClient client;

  static Mini02DeviceSession? _active;
  static Mini02DeviceSession? get active => _active;

  static Future<Mini02DeviceSession> connect({
    required Mini02DeviceInfo deviceInfo,
    required String password,
  }) async {
    final client = Mini02BleClient();
    await client.connectWithRetry(deviceInfo.bluetoothDevice);

    final verified = await client.verifyPassword(password);
    if (!verified) {
      await client.disconnect();
      throw Mini02BleException('Password verification failed');
    }

    final session = Mini02DeviceSession._(
      deviceInfo: deviceInfo,
      client: client,
    );
    _active = session;
    return session;
  }

  Future<void> disconnect() async {
    await client.disconnect();
    if (_active == this) {
      _active = null;
    }
  }

  Future<bool> verifyPassword(String password) => client.verifyPassword(password);

  // ---------------------------------------------------------------------------
  // Device actions
  // ---------------------------------------------------------------------------

  Future<bool> exitConfigMode() =>
      client.writeParam(Mini02ParamsKey.exitConfigMode.code, const []);

  Future<bool> reboot() =>
      client.writeParam(Mini02ParamsKey.reboot.code, const []);

  // ---------------------------------------------------------------------------
  // MQTT
  // ---------------------------------------------------------------------------

  Future<bool> setMqttHost(String host) =>
      client.writeStringParam(Mini02ParamsKey.mqttHost.code, host);

  Future<bool> setMqttPort(int port) =>
      client.writeU16(Mini02ParamsKey.mqttPort.code, port);

  Future<bool> setMqttClientId(String clientId) =>
      client.writeStringParam(Mini02ParamsKey.mqttClientId.code, clientId);

  Future<bool> setMqttUsername(String username) =>
      client.writeLongString(Mini02ParamsKey.mqttUsername.code, username);

  Future<bool> setMqttPassword(String password) =>
      client.writeLongString(Mini02ParamsKey.mqttPassword.code, password);

  Future<bool> setMqttCleanSession(int enable) =>
      client.writeU8(Mini02ParamsKey.mqttCleanSession.code, enable);

  Future<bool> setMqttKeepAlive(int seconds) =>
      client.writeU8(Mini02ParamsKey.mqttKeepAlive.code, seconds);

  Future<bool> setMqttQos(int qos) =>
      client.writeU8(Mini02ParamsKey.mqttQos.code, qos);

  Future<bool> setMqttSubscribeTopic(String topic) =>
      client.writeStringParam(Mini02ParamsKey.mqttSubscribeTopic.code, topic);

  Future<bool> setMqttPublishTopic(String topic) =>
      client.writeStringParam(Mini02ParamsKey.mqttPublishTopic.code, topic);

  Future<bool> setMqttLwtEnable(int enable) =>
      client.writeU8(Mini02ParamsKey.mqttLwtEnable.code, enable);

  Future<bool> setMqttLwtQos(int qos) =>
      client.writeU8(Mini02ParamsKey.mqttLwtQos.code, qos);

  Future<bool> setMqttLwtRetain(int retain) =>
      client.writeU8(Mini02ParamsKey.mqttLwtRetain.code, retain);

  Future<bool> setMqttLwtTopic(String topic) =>
      client.writeStringParam(Mini02ParamsKey.mqttLwtTopic.code, topic);

  Future<bool> setMqttLwtPayload(String payload) =>
      client.writeStringParam(Mini02ParamsKey.mqttLwtPayload.code, payload);

  Future<bool> setMqttConnectMode(int mode) =>
      client.writeU8(Mini02ParamsKey.mqttConnectMode.code, mode);

  Future<bool> setMqttCa(String ca) =>
      client.writeLongString(Mini02ParamsKey.mqttCa.code, ca);

  Future<bool> setMqttCaBytes(List<int> data) =>
      client.writeLongParam(Mini02ParamsKey.mqttCa.code, data);

  Future<bool> setMqttClientCert(String cert) =>
      client.writeLongString(Mini02ParamsKey.mqttClientCert.code, cert);

  Future<bool> setMqttClientCertBytes(List<int> data) =>
      client.writeLongParam(Mini02ParamsKey.mqttClientCert.code, data);

  Future<bool> setMqttClientKey(String key) =>
      client.writeLongString(Mini02ParamsKey.mqttClientKey.code, key);

  Future<bool> setMqttClientKeyBytes(List<int> data) =>
      client.writeLongParam(Mini02ParamsKey.mqttClientKey.code, data);

  // ---------------------------------------------------------------------------
  // Network / Wi-Fi
  // ---------------------------------------------------------------------------

  Future<bool> setNetworkType(int type) =>
      client.writeU8(Mini02ParamsKey.networkType.code, type);

  Future<bool> setWifiSsid(String ssid) =>
      client.writeStringParam(Mini02ParamsKey.wifiSsid.code, ssid);

  Future<bool> setWifiPassword(String password) =>
      client.writeStringParam(Mini02ParamsKey.wifiPassword.code, password);

  Future<bool> setWifiEapType(int type) =>
      client.writeU8(Mini02ParamsKey.wifiEapType.code, type);

  Future<bool> setWifiEapUsername(String username) =>
      client.writeStringParam(Mini02ParamsKey.wifiEapUsername.code, username);

  Future<bool> setWifiEapPassword(String password) =>
      client.writeStringParam(Mini02ParamsKey.wifiEapPassword.code, password);

  Future<bool> setWifiEapDomainId(String domainId) =>
      client.writeStringParam(Mini02ParamsKey.wifiEapDomainId.code, domainId);

  Future<bool> setWifiEapVerifyService(int enable) =>
      client.writeU8(Mini02ParamsKey.wifiEapVerifyService.code, enable);

  Future<bool> setWifiCaBytes(List<int> data) =>
      client.writeLongParam(Mini02ParamsKey.wifiCa.code, data);

  Future<bool> setWifiClientCertBytes(List<int> data) =>
      client.writeLongParam(Mini02ParamsKey.wifiClientCert.code, data);

  Future<bool> setWifiClientKeyBytes(List<int> data) =>
      client.writeLongParam(Mini02ParamsKey.wifiClientKey.code, data);

  Future<bool> setWifiDhcp(int enable) =>
      client.writeU8(Mini02ParamsKey.wifiDhcp.code, enable);

  Future<bool> setEthernetDhcp(int enable) =>
      client.writeU8(Mini02ParamsKey.ethernetDhcp.code, enable);

  Future<bool> startWifiSearch() =>
      client.writeParam(Mini02ParamsKey.wifiSearch.code, const []);

  // ---------------------------------------------------------------------------
  // NTP
  // ---------------------------------------------------------------------------

  Future<bool> setNtpEnable(int enable) =>
      client.writeU8(Mini02ParamsKey.ntpEnable.code, enable);

  Future<bool> setNtpUrl(String url) =>
      client.writeStringParam(Mini02ParamsKey.ntpUrl.code, url);

  Future<bool> setNtpTimeZone(int timezone) =>
      client.writeU8(Mini02ParamsKey.ntpTimeZone.code, timezone);

  // ---------------------------------------------------------------------------
  // GATT Device Information (180A)
  // ---------------------------------------------------------------------------

  Future<String> readModelNumber() => client.readModelNumber();

  Future<String> readFirmwareRevision() => client.readFirmwareRevision();

  Future<String> readHardwareRevision() => client.readHardwareRevision();

  Future<String> readSoftwareRevision() => client.readSoftwareRevision();

  Future<String> readManufacturerName() => client.readManufacturerName();

  // ---------------------------------------------------------------------------
  // Params read helpers
  // ---------------------------------------------------------------------------

  Future<Mini02ParamResult> readDeviceName() =>
      client.readParam(Mini02ParamsKey.deviceName.code);

  Future<Mini02ParamResult> readBleMac() =>
      client.readParam(Mini02ParamsKey.bleMac.code);

  Future<Mini02ParamResult> readWifiMac() =>
      client.readParam(Mini02ParamsKey.wifiMac.code);

  Future<Mini02ParamResult> readEthernetMac() =>
      client.readParam(Mini02ParamsKey.ethernetMac.code);

  Future<Mini02ParamResult> readDeviceMode() =>
      client.readParam(Mini02ParamsKey.deviceMode.code);
}
