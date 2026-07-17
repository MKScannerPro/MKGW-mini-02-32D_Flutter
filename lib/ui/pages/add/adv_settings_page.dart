import 'package:flutter/material.dart';
import 'package:mini02_flutter/ble/mini02.dart';
import 'package:mini02_flutter/ble/mini02_params_key.dart';

import '../../widgets/device_detail/bottom_picker_dialog.dart';
import '../../widgets/device_detail/settings_widgets.dart';
import 'ble_param_utils.dart';
import 'provision_common.dart';

class AdvSettingsPage extends StatefulWidget {
  const AdvSettingsPage({super.key, required this.session});

  final Mini02DeviceSession session;

  @override
  State<AdvSettingsPage> createState() => _AdvSettingsPageState();
}

class _AdvSettingsPageState extends State<AdvSettingsPage>
    with ProvisionDisconnectMixin<AdvSettingsPage> {
  bool _enabled = false;
  bool _connectable = false;
  int _txPowerIndex = 8;
  int _rssi1m = 0;
  final _majorCtrl = TextEditingController();
  final _minorCtrl = TextEditingController();
  final _uuidCtrl = TextEditingController();
  final _intervalCtrl = TextEditingController(text: '100');
  bool _loading = true;

  String _formatUuid(Mini02ParamResult result) {
    final bytes = result.data;
    if (bytes.length < 16) {
      return '';
    }
    return bytes
        .take(16)
        .map((b) => (b & 0xFF).toRadixString(16).padLeft(2, '0'))
        .join()
        .toUpperCase();
  }

  @override
  Mini02DeviceSession get provisionSession => widget.session;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _majorCtrl.dispose();
    _minorCtrl.dispose();
    _uuidCtrl.dispose();
    _intervalCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      await runProvisionTask(context, () async {
        _enabled = readU8(
          await readParam(widget.session, Mini02ParamsKey.iBeaconSwitch),
        ) == 1;
        _majorCtrl.text = '${readU16(await readParam(widget.session, Mini02ParamsKey.iBeaconMajor))}';
        _minorCtrl.text = '${readU16(await readParam(widget.session, Mini02ParamsKey.iBeaconMinor))}';
        _uuidCtrl.text = _formatUuid(
          await readParam(widget.session, Mini02ParamsKey.iBeaconUuid),
        );
        final interval = readU8(
          await readParam(widget.session, Mini02ParamsKey.iBeaconAdInterval),
        );
        _intervalCtrl.text = '${interval == 0 ? 100 : interval}';
        _txPowerIndex = readU8(
          await readParam(widget.session, Mini02ParamsKey.iBeaconTxPower),
        ).clamp(0, kMini02TxPowerLabels.length - 1);
        _rssi1m = readS8(
          await readParam(widget.session, Mini02ParamsKey.iBeaconRssi1M),
        );
        _connectable = readU8(
          await readParam(widget.session, Mini02ParamsKey.iBeaconConnectable),
        ) == 1;
        if (mounted) setState(() => _loading = false);
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<int> _uuidBytes(String uuid) {
    final normalized = uuid.replaceAll('-', '').replaceAll(':', '');
    final bytes = <int>[];
    for (var i = 0; i < normalized.length; i += 2) {
      if (i + 2 > normalized.length) break;
      bytes.add(int.parse(normalized.substring(i, i + 2), radix: 16));
    }
    while (bytes.length < 16) {
      bytes.add(0);
    }
    return bytes.take(16).toList();
  }

  Future<void> _save() async {
    final major = int.tryParse(_majorCtrl.text.trim()) ?? -1;
    final minor = int.tryParse(_minorCtrl.text.trim()) ?? -1;
    final interval = int.tryParse(_intervalCtrl.text.trim()) ?? -1;
    final uuid = _uuidCtrl.text.trim().replaceAll('-', '');

    if (_enabled) {
      if (major < 0 || major > 65535) {
        showProvisionSnack(context, 'Major range: 0~65535');
        return;
      }
      if (minor < 0 || minor > 65535) {
        showProvisionSnack(context, 'Minor range: 0~65535');
        return;
      }
      if (uuid.length != 32 || !RegExp(r'^[0-9a-fA-F]+$').hasMatch(uuid)) {
        showProvisionSnack(context, 'UUID must be 32 hex characters');
        return;
      }
      if (interval < 1 || interval > 100) {
        showProvisionSnack(context, 'Adv Interval range: 1~100');
        return;
      }
    }

    try {
      await runProvisionTask(context, () async {
        final tasks = <Future<bool>>[
          writeParam(
            widget.session,
            Mini02ParamsKey.iBeaconSwitch,
            [_enabled ? 1 : 0],
          ),
        ];
        if (_enabled) {
          tasks.addAll([
            writeParam(
              widget.session,
              Mini02ParamsKey.iBeaconMajor,
              [(major >> 8) & 0xFF, major & 0xFF],
            ),
            writeParam(
              widget.session,
              Mini02ParamsKey.iBeaconMinor,
              [(minor >> 8) & 0xFF, minor & 0xFF],
            ),
            writeParam(
              widget.session,
              Mini02ParamsKey.iBeaconUuid,
              _uuidBytes(uuid),
            ),
            writeParam(
              widget.session,
              Mini02ParamsKey.iBeaconAdInterval,
              [interval & 0xFF],
            ),
            writeParam(
              widget.session,
              Mini02ParamsKey.iBeaconRssi1M,
              [_rssi1m & 0xFF],
            ),
            writeParam(
              widget.session,
              Mini02ParamsKey.iBeaconConnectable,
              [_connectable ? 1 : 0],
            ),
            writeParam(
              widget.session,
              Mini02ParamsKey.iBeaconTxPower,
              [_txPowerIndex],
            ),
          ]);
        }
        final results = await Future.wait(tasks);
        if (results.any((ok) => !ok)) {
          throw Mini02BleException('Adv settings failed');
        }
        if (!mounted) return;
        showProvisionSnack(context, 'Setup succeed!');
        Navigator.of(context).pop(true);
      });
    } on Mini02BleException catch (e) {
      showProvisionSnack(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: 'Adv Settings',
      showSave: !_loading,
      onSave: _save,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(10),
              children: [
                SettingsCard(
                  child: SettingsSwitchRow(
                    label: 'iBeacon Enable',
                    value: _enabled,
                    onChanged: (v) => setState(() => _enabled = v),
                  ),
                ),
                if (_enabled) ...[
                  SettingsCard(
                    child: Column(
                      children: [
                        SettingsWideTextField(
                          controller: _majorCtrl,
                          label: 'Major',
                          keyboardType: TextInputType.number,
                        ),
                        const SettingsDivider(),
                        SettingsWideTextField(
                          controller: _minorCtrl,
                          label: 'Minor',
                          keyboardType: TextInputType.number,
                        ),
                        const SettingsDivider(),
                        SettingsWideTextField(
                          controller: _uuidCtrl,
                          label: 'UUID',
                        ),
                        const SettingsDivider(),
                        SettingsWideTextField(
                          controller: _intervalCtrl,
                          label: 'Adv Interval (ms)',
                          keyboardType: TextInputType.number,
                        ),
                        const SettingsDivider(),
                        SettingsNavRow(
                          title: 'Tx Power',
                          trailing: kMini02TxPowerLabels[_txPowerIndex],
                          onTap: () async {
                            final picked = await showBottomPicker(
                              context: context,
                              options: kMini02TxPowerLabels,
                              selectedIndex: _txPowerIndex,
                            );
                            if (picked != null) {
                              setState(() => _txPowerIndex = picked);
                            }
                          },
                        ),
                        const SettingsDivider(),
                        SettingsSliderRow(
                          label: 'RSSI @ 1m',
                          value: _rssi1m.toDouble().clamp(-100, 0),
                          min: -100,
                          max: 0,
                          suffix: '$_rssi1m dBm',
                          onChanged: (v) => setState(() => _rssi1m = v.round()),
                        ),
                        const SettingsDivider(),
                        SettingsSwitchRow(
                          label: 'Connectable',
                          value: _connectable,
                          onChanged: (v) => setState(() => _connectable = v),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
