import 'package:flutter/material.dart';
import 'package:mini02_flutter/ble/mini02.dart';
import 'package:mini02_flutter/ble/mini02_params_key.dart';

import '../../theme/device_detail_theme.dart';
import '../../widgets/device_detail/bottom_picker_dialog.dart';
import '../../widgets/device_detail/settings_widgets.dart';
import 'ble_param_utils.dart';
import 'cert_file_utils.dart';
import 'nearby_wifi_page.dart';
import 'provision_common.dart';

class NetworkSettingsV2Page extends StatefulWidget {
  const NetworkSettingsV2Page({
    super.key,
    required this.session,
    required this.isFirstConfig,
  });

  final Mini02DeviceSession session;
  final bool isFirstConfig;

  @override
  State<NetworkSettingsV2Page> createState() => _NetworkSettingsV2PageState();
}

class _NetworkSettingsV2PageState extends State<NetworkSettingsV2Page>
    with ProvisionDisconnectMixin<NetworkSettingsV2Page> {
  int _securityType = 0;
  int _eapType = 0;
  bool _verifyServer = false;
  bool _wifiDhcp = true;
  bool _loading = true;

  String _caPath = '';
  String _clientCertPath = '';
  String _clientKeyPath = '';

  final _ssidCtrl = TextEditingController();
  final _wifiPwdCtrl = TextEditingController();
  final _eapUsernameCtrl = TextEditingController();
  final _eapPwdCtrl = TextEditingController();
  final _domainIdCtrl = TextEditingController();
  final _wifiIpCtrl = TextEditingController();
  final _wifiMaskCtrl = TextEditingController();
  final _wifiGwCtrl = TextEditingController();
  final _wifiDnsCtrl = TextEditingController();

  @override
  Mini02DeviceSession get provisionSession => widget.session;

  bool get _isEnterprise => _securityType != 0;
  bool get _isTls => _eapType == 2;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _ssidCtrl.dispose();
    _wifiPwdCtrl.dispose();
    _eapUsernameCtrl.dispose();
    _eapPwdCtrl.dispose();
    _domainIdCtrl.dispose();
    _wifiIpCtrl.dispose();
    _wifiMaskCtrl.dispose();
    _wifiGwCtrl.dispose();
    _wifiDnsCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      await runProvisionTask(context, () async {
        _securityType = readU8(
          await readParam(widget.session, Mini02ParamsKey.wifiSecurityType),
        );
        _ssidCtrl.text = readString(
          await readParam(widget.session, Mini02ParamsKey.wifiSsid),
        );
        _wifiPwdCtrl.text = readString(
          await readParam(widget.session, Mini02ParamsKey.wifiPassword),
        );
        _eapType = readU8(
          await readParam(widget.session, Mini02ParamsKey.wifiEapType),
        ).clamp(0, eapTypeOptions.length - 1);
        _eapUsernameCtrl.text = readString(
          await readParam(widget.session, Mini02ParamsKey.wifiEapUsername),
        );
        _eapPwdCtrl.text = readString(
          await readParam(widget.session, Mini02ParamsKey.wifiEapPassword),
        );
        _domainIdCtrl.text = readString(
          await readParam(widget.session, Mini02ParamsKey.wifiEapDomainId),
        );
        _verifyServer = readU8(
          await readParam(widget.session, Mini02ParamsKey.wifiEapVerifyService),
        ) == 1;
        _wifiDhcp = readU8(
          await readParam(widget.session, Mini02ParamsKey.wifiDhcp),
        ) == 1;
        final wifiIp = parseIpInfo(
          await readParam(widget.session, Mini02ParamsKey.wifiIpInfo),
        );
        _wifiIpCtrl.text = wifiIp.ip;
        _wifiMaskCtrl.text = wifiIp.mask;
        _wifiGwCtrl.text = wifiIp.gateway;
        _wifiDnsCtrl.text = wifiIp.dns;

        if (mounted) setState(() => _loading = false);
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _searchWifi() async {
    final ssid = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => NearbyWifiPage(session: widget.session),
      ),
    );
    if (ssid != null && ssid.isNotEmpty) {
      setState(() => _ssidCtrl.text = ssid);
    }
  }

  Future<void> _pickEapType() async {
    final picked = await showBottomPicker(
      context: context,
      options: eapTypeOptions,
      selectedIndex: _eapType,
    );
    if (picked != null) {
      setState(() => _eapType = picked);
    }
  }

  Future<void> _pickCaFile() async {
    final path = await pickCertFile();
    if (path != null && mounted) {
      setState(() => _caPath = path);
    }
  }

  Future<void> _pickClientCertFile() async {
    final path = await pickCertFile();
    if (path != null && mounted) {
      setState(() => _clientCertPath = path);
    }
  }

  Future<void> _pickClientKeyFile() async {
    final path = await pickCertFile();
    if (path != null && mounted) {
      setState(() => _clientKeyPath = path);
    }
  }

  Future<void> _requireWrite(Future<bool> action) async {
    if (!await action) {
      throw Mini02BleException('Network setup failed');
    }
  }

  Future<void> _save() async {
    if (_isEnterprise) {
      if (!_isTls && _verifyServer && _caPath.isEmpty) {
        showProvisionSnack(context, 'CA certificate file is required');
        return;
      }
      if (_isTls &&
          (_caPath.isEmpty ||
              _clientCertPath.isEmpty ||
              _clientKeyPath.isEmpty)) {
        showProvisionSnack(
          context,
          'CA, client certificate and key files are required',
        );
        return;
      }
    }

    try {
      await runProvisionTask(context, () async {
        final session = widget.session;

        await _requireWrite(
          writeParam(session, Mini02ParamsKey.wifiSecurityType, [_securityType]),
        );
        if (!_wifiDhcp) {
          await _requireWrite(
            writeParam(
              session,
              Mini02ParamsKey.wifiIpInfo,
              encodeIpInfo(
                IpInfo(
                  ip: _wifiIpCtrl.text.trim(),
                  mask: _wifiMaskCtrl.text.trim(),
                  gateway: _wifiGwCtrl.text.trim(),
                  dns: _wifiDnsCtrl.text.trim(),
                ),
              ),
            ),
          );
        }
        await _requireWrite(session.setWifiDhcp(_wifiDhcp ? 1 : 0));
        await _requireWrite(session.setWifiEapType(_eapType));

        if (_securityType == 0) {
          await _requireWrite(
            writeString(session, Mini02ParamsKey.wifiSsid, _ssidCtrl.text.trim()),
          );
          await _requireWrite(
            writeString(session, Mini02ParamsKey.wifiPassword, _wifiPwdCtrl.text),
          );
        } else if (!_isTls) {
          await _requireWrite(
            writeString(session, Mini02ParamsKey.wifiSsid, _ssidCtrl.text.trim()),
          );
          await _requireWrite(
            session.setWifiEapUsername(_eapUsernameCtrl.text.trim()),
          );
          await _requireWrite(session.setWifiEapPassword(_eapPwdCtrl.text));
          await _requireWrite(
            session.setWifiEapVerifyService(_verifyServer ? 1 : 0),
          );
          if (_verifyServer) {
            final caBytes = await readCertFileBytes(_caPath);
            if (caBytes == null) {
              throw Mini02BleException('Failed to read CA certificate file');
            }
            await _requireWrite(session.setWifiCaBytes(caBytes));
          }
        } else {
          await _requireWrite(
            writeString(session, Mini02ParamsKey.wifiSsid, _ssidCtrl.text.trim()),
          );
          await _requireWrite(
            session.setWifiEapDomainId(_domainIdCtrl.text.trim()),
          );
          final caBytes = await readCertFileBytes(_caPath);
          final certBytes = await readCertFileBytes(_clientCertPath);
          final keyBytes = await readCertFileBytes(_clientKeyPath);
          if (caBytes == null || certBytes == null || keyBytes == null) {
            throw Mini02BleException('Failed to read certificate files');
          }
          await _requireWrite(session.setWifiCaBytes(caBytes));
          await _requireWrite(session.setWifiClientCertBytes(certBytes));
          await _requireWrite(session.setWifiClientKeyBytes(keyBytes));
        }

        if (!mounted) return;
        showProvisionSnack(context, 'Setup succeed!');
        Navigator.of(context).pop({'success': true});
      });
    } on Mini02BleException catch (e) {
      showProvisionSnack(context, e.message);
    }
  }

  Widget _ipPanel() {
    return SettingsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'WiFi IP',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: DeviceDetailTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: 'Network Settings',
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
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'WiFi',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (widget.isFirstConfig)
                            IconButton(
                              tooltip: 'Search WiFi',
                              onPressed: _searchWifi,
                              icon: const Icon(Icons.wifi_find),
                            ),
                        ],
                      ),
                      const SettingsDivider(),
                      SettingsNavRow(
                        title: 'Security',
                        trailing:
                            _securityType == 0 ? 'Personal' : 'Enterprise',
                        onTap: () async {
                          final picked = await showBottomPicker(
                            context: context,
                            options: const ['Personal', 'Enterprise'],
                            selectedIndex: _securityType,
                          );
                          if (picked != null) {
                            setState(() => _securityType = picked);
                          }
                        },
                      ),
                      const SettingsDivider(),
                      SettingsWideTextField(
                        controller: _ssidCtrl,
                        label: 'SSID',
                      ),
                      if (_securityType == 0) ...[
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
                          CertFileSelectRow(
                            label: 'CA Certificate',
                            fileName: fileNameOf(_caPath),
                            onSelect: _pickCaFile,
                          ),
                        ],
                        if (_isTls) ...[
                          const SettingsDivider(),
                          CertFileSelectRow(
                            label: 'Client Certificate',
                            fileName: fileNameOf(_clientCertPath),
                            onSelect: _pickClientCertFile,
                          ),
                          const SettingsDivider(),
                          CertFileSelectRow(
                            label: 'Client Key',
                            fileName: fileNameOf(_clientKeyPath),
                            onSelect: _pickClientKeyFile,
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
                _ipPanel(),
              ],
            ),
    );
  }
}
