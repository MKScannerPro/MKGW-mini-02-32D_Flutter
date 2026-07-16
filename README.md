# MKGW-mini 02-32D Flutter

Flutter configuration and management app for the **MKGW-mini 02-32D** Bluetooth gateway. Provision the gateway over BLE, then manage it remotely via MQTT. After the gateway is online, connect to scanned Beacons through the gateway and configure them downlink.

Native Android reference: [MKGW_mini_02_32D_Android](https://github.com/MKScannerPro/MKGW-mini-02-32D_Android).

---

## Overview

```
┌────────────────┐  MQTT (APP)  ┌──────────────┐  MQTT (device) ┌──────────────────┐
│    MINI32D     │◄────────────►│  MQTT Broker │◄──────────────►│ MKGW-mini 02-32D │
│     APP        │              └──────────────┘                └────────┬─────────┘
└───────┬────────┘                                                       │ BLE scan
        │ BLE provisioning                                               │
        └──────────────────────► MKGW-mini 02-32D ◄──────────────────────┘
                                                                         │
                                                                  Nearby Beacons
                                                                  (downlink config
                                                                   after connect)
```

Main flow:

1. **Connect APP MQTT** — Connect to the broker using locally saved MQTT settings.
2. **Scan and add a gateway** — Long-press the device button to enter config mode, then scan for Service Data `0xAA0B` (device type `0x70` / `0x71`).
3. **Provision over BLE** — Write MQTT, Wi‑Fi, NTP, and related params; after leaving config mode the gateway joins the network.
4. **Subscribe to device topics** — Subscribe to the gateway Publish / LWT topics; inbound data means the device is online.
5. **Device detail (remote)** — Configure filters, upload options, and system features (LED, time, OTA, device info, etc.).
6. **Beacon downlink** — From scanned Beacon data, instruct the gateway to BLE-connect and configure the peripheral; pages differ by product type and firmware (V1 / V2).

---

## Features

- **APP MQTT connection** — broker host/port, client ID, credentials, QoS, topics, TLS/certificate modes
- **BLE provisioning** — scan gateways, set MQTT/network/NTP/scanner params, exit config mode
- **V1 / V2 branching** — different provisioning menus, Wi‑Fi (V2 nearby scan), filters, upload, BLE manager, OTA
- **Remote gateway management** — scan control, live beacon list, filters, upload options, system settings, OTA
- **Beacon downlink** — connect to nearby Beacons via the gateway and configure by product type:
  - Other (raw GATT)
  - BXP-B-D / BXP-B-CR / BXP-C / BXP-D / BXP-T / BXP-S
  - MK PIR / MK TOF

---

## Project Structure

| Path | Description |
|------|-------------|
| `lib/main.dart` | App entry, theme, splash routing |
| `lib/ble/` | BLE client, protocol codec, param keys, device type (`0x70`/`0x71`) |
| `lib/mqtt/` | MQTT client, config, message envelope, `msg_id` constants |
| `lib/models/` | `GatewayDevice`, scan models |
| `lib/services/app_controller.dart` | Device list, MQTT routing, online status |
| `lib/ui/pages/add/` | BLE provisioning wizard |
| `lib/ui/pages/detail/` | Remote gateway detail, filters, settings, OTA, BLE manager |
| `lib/ui/pages/detail/beacon/` | Beacon downlink configuration |

---

## MQTT Topics

Default topic format (model `MKGW-mini 02-32D`):

| Direction | Default topic |
|-----------|---------------|
| Device subscribe (APP → device) | `/MKGW-mini 02-32D/{mac}/receive` |
| Device publish (device → APP) | `/MKGW-mini 02-32D/{mac}/send` |

---

## V1 vs V2

| Aspect | V1 (`0x70`) | V2 (`0x71`) |
|--------|-------------|-------------|
| Provisioning filters | Scanner Filter page | Scan & Upload page |
| Nearby Wi‑Fi scan | Hidden | Available on first config |
| Duplicate filter | Sub-page | Inline |
| Scan mode / upload interval / data parsing | Hidden | Visible |
| BLE manager | Auto type from scan | Manual product picker |
| BLE module OTA notify | `3018` | `3018` |
| Communication timeout msg | `1010` | `1209` |

---

## BLE Protocol

BLE frames use header `0xED` (short) / `0xEE` (long). Param keys live in `lib/ble/mini02_params_key.dart`.

Custom BLE service `0xAA00`:

| Characteristic | Purpose |
|----------------|---------|
| `0xAA00` | Password verification |
| `0xAA01` | Disconnect reason notify |
| `0xAA03` | Device parameter R/W |

---

## Getting Started

```bash
flutter pub get
flutter run
```

Requires BLE and location permissions (Android 12+). Configure APP MQTT before opening remote device detail.

---

## Screen Index

```
splash_page.dart              Splash & permissions
app_mqtt_settings_page.dart   APP MQTT settings
home_page.dart                Device list / online status
add/device_scanner_page.dart  BLE scan & add
add/device_config_page.dart   Provisioning flow hub
detail/device_detail_page.dart Detail + scan list
detail/scanner_upload_option_page.dart  Remote filter & upload
detail/device_setting_page.dart         Remote system settings
detail/ota_page.dart                    Gateway OTA
detail/ble_manager_page.dart            BLE manager (V1/V2)
detail/beacon/                          Beacon downlink pages
```
