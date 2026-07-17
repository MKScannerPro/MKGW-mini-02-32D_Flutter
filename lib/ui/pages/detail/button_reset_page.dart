import 'package:flutter/material.dart';

import '../../../models/gateway_device.dart';
import '../../../mqtt/mqtt_msg_id.dart';
import '../../theme/device_detail_theme.dart';
import '../../widgets/device_detail/settings_widgets.dart';
import 'detail_mqtt_common.dart';

/// Mirrors native [ButtonResetActivity].
class ButtonResetPage extends StatefulWidget {
  const ButtonResetPage({super.key, required this.device});

  final GatewayDevice device;

  @override
  State<ButtonResetPage> createState() => _ButtonResetPageState();
}

class _ButtonResetPageState extends State<ButtonResetPage>
    with MqttDetailPageMixin<ButtonResetPage> {
  @override
  GatewayDevice get device => widget.device;

  static const _options = [
    'Press in 1 minutes after powered',
    'Press any time',
  ];

  int _resetType = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await loadWithFeedback(() async {
      final data = await api.read(device, MqttMsgId.READ_MSG_ID_BUTTON_RESET);
      if (!mounted) return;
      setState(() {
        _resetType = readInt(data?['key_reset_type']).clamp(0, 1);
        _loading = false;
      });
    }, onTimeout: () => setState(() => _loading = false));
  }

  Future<void> _save() async {
    await saveWithFeedback(
      () => api.config(
        device,
        MqttMsgId.CONFIG_MSG_ID_BUTTON_RESET,
        {'key_reset_type': _resetType},
      ),
    );
  }

  void _select(int value) {
    if (_resetType == value) return;
    setState(() => _resetType = value);
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: 'Reset device by button',
      showSave: !_loading,
      onSave: _save,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                Material(
                  color: Colors.white,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    child: SettingsToggleRow(
                      label: _options[0],
                      value: _resetType == 0,
                      onTap: () => _select(0),
                    ),
                  ),
                ),
                Container(height: 1, color: DeviceDetailTheme.divider),
                Material(
                  color: Colors.white,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    child: SettingsToggleRow(
                      label: _options[1],
                      value: _resetType == 1,
                      onTap: () => _select(1),
                    ),
                  ),
                ),
                Container(height: 1, color: DeviceDetailTheme.divider),
              ],
            ),
    );
  }
}
