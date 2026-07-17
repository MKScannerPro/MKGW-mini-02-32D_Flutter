import 'package:flutter/material.dart';

import '../../../models/gateway_device.dart';
import '../../../mqtt/mqtt_msg_id.dart';
import '../../widgets/device_detail/bottom_picker_dialog.dart';
import '../../widgets/device_detail/settings_widgets.dart';
import '../add/cert_file_utils.dart';
import '../add/provision_common.dart';
import 'detail_mqtt_common.dart';

/// MINI02 remote WiFi settings — mirrors native ModifyWifiSettingsActivity.
class ModifyWifiSettingsPage extends StatefulWidget {
  const ModifyWifiSettingsPage({super.key, required this.device});

  final GatewayDevice device;

  @override
  State<ModifyWifiSettingsPage> createState() => _ModifyWifiSettingsPageState();
}

class _ModifyWifiSettingsPageState extends State<ModifyWifiSettingsPage>
    with MqttDetailPageMixin<ModifyWifiSettingsPage> {
  @override
  GatewayDevice get device => widget.device;

  static const _securityLabels = ['Personal', 'Enterprise'];

  int _securityType = 0;
  int _eapType = 0;
  bool _verifyServer = false;
  bool _wifiDhcp = true;
  bool _loading = true;

  final _ssidCtrl = TextEditingController();
  final _wifiPwdCtrl = TextEditingController();
  final _eapUsernameCtrl = TextEditingController();
  final _eapPwdCtrl = TextEditingController();
  final _domainIdCtrl = TextEditingController();
  final _caUrlCtrl = TextEditingController();
  final _clientCertUrlCtrl = TextEditingController();
  final _clientKeyUrlCtrl = TextEditingController();
  final _wifiIpCtrl = TextEditingController();
  final _wifiMaskCtrl = TextEditingController();
  final _wifiGwCtrl = TextEditingController();
  final _wifiDnsCtrl = TextEditingController();

  bool get _isEnterprise => _securityType != 0;
  bool get _isTls => _eapType == 2;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    for (final c in [
      _ssidCtrl,
      _wifiPwdCtrl,
      _eapUsernameCtrl,
      _eapPwdCtrl,
      _domainIdCtrl,
      _caUrlCtrl,
      _clientCertUrlCtrl,
      _clientKeyUrlCtrl,
      _wifiIpCtrl,
      _wifiMaskCtrl,
      _wifiGwCtrl,
      _wifiDnsCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    await loadWithFeedback(() async {
      final wifi = await api.read(device, MqttMsgId.READ_MSG_ID_WIFI_SETTINGS);
      final network =
          await api.read(device, MqttMsgId.READ_MSG_ID_NETWORK_SETTINGS);
      if (!mounted) return;
      setState(() {
        _securityType = readInt(wifi?['security_type']);
        _eapType =
            readInt(wifi?['eap_type']).clamp(0, eapTypeOptions.length - 1);
        _ssidCtrl.text = readString(wifi?['ssid']);
        _wifiPwdCtrl.text = readString(wifi?['passwd']);
        _eapUsernameCtrl.text = readString(wifi?['eap_username']);
        _eapPwdCtrl.text = readString(wifi?['eap_passwd']);
        _domainIdCtrl.text = readString(wifi?['eap_id']);
        _verifyServer = readInt(wifi?['eap_verify_server']) == 1;
        _wifiDhcp = readInt(network?['dhcp_en']) == 1;
        _wifiIpCtrl.text = readString(network?['ip']);
        _wifiMaskCtrl.text = readString(network?['netmask']);
        _wifiGwCtrl.text = readString(network?['gw']);
        _wifiDnsCtrl.text = readString(network?['dns']);
        _loading = false;
      });
    }, onTimeout: () => setState(() => _loading = false));
  }

  Map<String, dynamic> _buildWifiSettingsPayload() {
    return {
      'security_type': _securityType,
      'ssid': _ssidCtrl.text.trim(),
      'passwd': _securityType == 0 ? _wifiPwdCtrl.text : '',
      'eap_type': _eapType,
      'eap_id': _isTls ? _domainIdCtrl.text.trim() : '',
      'eap_username': _isEnterprise ? _eapUsernameCtrl.text.trim() : '',
      'eap_passwd': _isEnterprise ? _eapPwdCtrl.text : '',
      'eap_verify_server': _verifyServer ? 1 : 0,
    };
  }

  Map<String, dynamic> _buildNetworkSettingsPayload() {
    return {
      'dhcp_en': _wifiDhcp ? 1 : 0,
      'ip': _wifiIpCtrl.text.trim(),
      'netmask': _wifiMaskCtrl.text.trim(),
      'gw': _wifiGwCtrl.text.trim(),
      'dns': _wifiDnsCtrl.text.trim(),
    };
  }

  bool _shouldSendCert() {
    if (!_isEnterprise) return false;
    final caUrl = _caUrlCtrl.text.trim();
    final certUrl = _clientCertUrlCtrl.text.trim();
    final keyUrl = _clientKeyUrlCtrl.text.trim();
    if (!_isTls) return caUrl.isNotEmpty;
    return caUrl.isNotEmpty || certUrl.isNotEmpty || keyUrl.isNotEmpty;
  }

  Future<void> _save() async {
    await saveWithFeedback(() async {
      final status =
          await api.read(device, MqttMsgId.READ_MSG_ID_DEVICE_STATUS);
      if (readInt(status?['status']) == 1) {
        throw StateError('Device is OTA, please wait');
      }

      await api.config(
        device,
        MqttMsgId.CONFIG_MSG_ID_WIFI_SETTINGS,
        _buildWifiSettingsPayload(),
      );
      await api.config(
        device,
        MqttMsgId.CONFIG_MSG_ID_NETWORK_SETTINGS,
        _buildNetworkSettingsPayload(),
      );

      if (_securityType == 0 || !_shouldSendCert()) {
        return true;
      }

      await api.config(
        device,
        MqttMsgId.CONFIG_MSG_ID_WIFI_CERT_FILE,
        {
          'ca_url': _caUrlCtrl.text.trim(),
          'client_cert_url': _clientCertUrlCtrl.text.trim(),
          'client_key_url': _clientKeyUrlCtrl.text.trim(),
        },
        timeout: const Duration(seconds: 60),
      );

      final notify = await api.waitFor(
        device,
        MqttMsgId.NOTIFY_MSG_ID_WIFI_CERT_RESULT,
        timeout: const Duration(seconds: 60),
      );
      if (notify == null) {
        return false;
      }
      if (readInt(notify.data['result_code']) != 1) {
        throw StateError('Update failed');
      }
      return true;
    });
  }

  Future<void> _pickSecurity() async {
    final picked = await showBottomPicker(
      context: context,
      options: _securityLabels,
      selectedIndex: _securityType,
    );
    if (picked != null) setState(() => _securityType = picked);
  }

  Future<void> _pickEapType() async {
    final picked = await showBottomPicker(
      context: context,
      options: eapTypeOptions,
      selectedIndex: _eapType,
    );
    if (picked != null) setState(() => _eapType = picked);
  }

  Widget _ipFields() {
    return Column(
      children: [
        SettingsSwitchRow(
          label: 'DHCP',
          value: _wifiDhcp,
          onChanged: (v) => setState(() => _wifiDhcp = v),
        ),
        if (!_wifiDhcp) ...[
          const SettingsDivider(),
          SettingsWideTextField(controller: _wifiIpCtrl, label: 'IP'),
          const SettingsDivider(),
          SettingsWideTextField(controller: _wifiMaskCtrl, label: 'Mask'),
          const SettingsDivider(),
          SettingsWideTextField(controller: _wifiGwCtrl, label: 'Gateway'),
          const SettingsDivider(),
          SettingsWideTextField(controller: _wifiDnsCtrl, label: 'DNS'),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: 'Modify Network',
      showSave: !_loading,
      onSave: _save,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(10),
              children: [
                SettingsCard(
                  child: Column(
                    children: [
                      SettingsNavRow(
                        title: 'Security',
                        trailing: _securityLabels[_securityType],
                        onTap: _pickSecurity,
                      ),
                      const SettingsDivider(),
                      SettingsWideTextField(
                        controller: _ssidCtrl,
                        label: 'SSID',
                      ),
                      if (!_isEnterprise) ...[
                        const SettingsDivider(),
                        SettingsWideTextField(
                          controller: _wifiPwdCtrl,
                          label: 'Password',
                          obscureText: true,
                        ),
                      ],
                      if (_isEnterprise) ...[
                        const SettingsDivider(),
                        SettingsNavRow(
                          title: 'EAP Type',
                          trailing: eapTypeOptions[_eapType],
                          onTap: _pickEapType,
                        ),
                        if (!_isTls) ...[
                          const SettingsDivider(),
                          SettingsWideTextField(
                            controller: _eapUsernameCtrl,
                            label: 'EAP Username',
                          ),
                          const SettingsDivider(),
                          SettingsWideTextField(
                            controller: _eapPwdCtrl,
                            label: 'EAP Password',
                            obscureText: true,
                          ),
                          const SettingsDivider(),
                          SettingsSwitchRow(
                            label: 'Verify Server',
                            value: _verifyServer,
                            onChanged: (v) =>
                                setState(() => _verifyServer = v),
                          ),
                        ],
                        if (_isTls) ...[
                          const SettingsDivider(),
                          SettingsWideTextField(
                            controller: _domainIdCtrl,
                            label: 'Domain ID',
                          ),
                        ],
                        if (_isTls || _verifyServer) ...[
                          const SettingsDivider(),
                          SettingsWideTextField(
                            controller: _caUrlCtrl,
                            label: 'CA URL',
                          ),
                        ],
                        if (_isTls) ...[
                          const SettingsDivider(),
                          SettingsWideTextField(
                            controller: _clientCertUrlCtrl,
                            label: 'Client Cert URL',
                          ),
                          const SettingsDivider(),
                          SettingsWideTextField(
                            controller: _clientKeyUrlCtrl,
                            label: 'Client Key URL',
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
                SettingsCard(child: _ipFields()),
              ],
            ),
    );
  }
}
