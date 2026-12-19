# Field Atlas Android companion — v8.1.2

This Flutter Android app connects to a classic ESP32-WROOM-32 over Bluetooth SPP. The ESP32 acquires the TX/RX and magnetometer measurements; the phone shows telemetry, stores cell surveys locally, and exports CSV. This release supports **STANDARD** and **MANUAL MAG** only; the former PI placeholder and its command path have been removed.

## Build and pair

Use Flutter 3.50 or newer and an Android SDK configured for the generated Gradle project. From this directory run:

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

Pair the scanner in Android Bluetooth settings first, then grant Nearby devices/Bluetooth permissions and select `FieldAtlas-v8` in the app. This is Android Classic Bluetooth SPP; iOS is not supported. The app uses the locally maintained `../packages/bluetooth_serial_android` fork via `dependency_overrides` for the Android 12+ permission result flow and bounded RFCOMM reads. The Flutter app version is `8.1.2+812` (Android version code 812) and supports synchronized display selection with firmware v8.1.1. Older firmware remains readable, but cannot receive TFT display-mode commands. A connected socket without valid JSON telemetry for three seconds is reported as a stale/failed firmware stream.

## TFT and live response views

The live response selector offers **WAVE**, **BAR**, and **GAUGE**. With v8.1.1 firmware connected, selecting a view sends `SET_VIEW=WAVE`, `SET_VIEW=BAR`, or `SET_VIEW=GAUGE` over Bluetooth SPP; the firmware persists the selection in Preferences and reports `displayView` in telemetry, keeping app and TFT state aligned. A quick simultaneous NEXT+PREV tap cycles the three TFT views; holding that chord enters/exits calibration. Older firmware telemetry remains parseable, but the selector is disabled because it cannot synchronize the TFT.

The semicircular GAUGE uses the same 0–100 `signalPct` as the other views, with illustrative green/yellow/red bands. It represents normalized relative response only—not probability, a confirmed target, target identity, distance, or size. Firmware build-time TFT drivers currently support GC9A01 (default), ILI9341, and ILI9488, all over SPI. No ILI9844 driver is present in this source; verify whether the requested module is actually an ILI9488 before selecting driver 3. The drawing coordinates scale to the active panel dimensions, but panel wiring/rotation still require bench verification.

## Modes and cell survey

- **STANDARD** uses the enabled TX stage and the conditioned receiver-envelope measurement. ADS1256 is preferred; GPIO34 is a compatibility fallback if ADC initialization/readback fails. RM3100 SPI or MMC5983MA I2C remains available as magnetometer context and anomaly input. Starting a STANDARD session requires TX on, a valid per-profile receiver baseline, and a fresh RX sample.
- **MANUAL MAG** forces TX off and records the selected RM3100/MMC5983MA magnetometer only. A detected sensor and valid magnetic baseline are required; the app starts/stops firmware manual-scan telemetry for this mode.

Start a session after selecting the scanner mode. In 2D, tap a grid cell; place the sensor at that physical location and press **MARK & NEXT**. The app saves one sample per cell and advances to the next empty cell, stopping at 64 cells. Re-marking a populated cell updates it. Choose the cell label before capture: current scanner profile, live classifier match, any manual profile annotation, or no profile. The chosen profile ID, color, and label source are saved and exported to CSV. Manual labels are user annotations, not verified metal identification. Marking produces Android click/haptic feedback; the device's existing target-hit beeper and RGB indicator remain tied to firmware target state. The physical MODE button double-tap switches STANDARD/MANUAL MAG; a single tap retains category selection. In STANDARD, short-press GB performs the RX baseline when TX is already on; long-press GB toggles TX (default off). In MANUAL MAG, short-press GB measures the magnetic baseline while TX remains off. Use **STOP** to close the local session and, for MANUAL MAG, stop the firmware scan. Survey rows persist locally in app preferences and are not uploaded. CSV includes mode, category/profile ID and label source, color, TX/RX/ADC state, classifier similarity when present, magnetometer values, and timestamps.

The cell palette includes manual-only labels for **mineral rock sample** and **mineralized soil sample**; these labels do not add matching firmware profiles or automatic mineral classification. The visualization can show all captured cells, firmware response-hit flags, cells above a user-set response threshold, or the combined filter. A firmware hit means an RX and/or magnetic threshold was crossed, not a confirmed target. The 3D-style grid surface supports one-finger drag to rotate, two-finger translation/twist to rotate, and pinch to zoom. It bilinearly interpolates between complete neighboring 2×2 blocks of measured cells to smooth the **relative-response surface**; blended colors and unmeasured locations are not new sensor measurements. Surface height is a display scale, not physical depth. The app cannot derive true object shape/sharpness/size/depth, tunnel/air-space presence, or non-ferrous identity from these data. MMC5983MA/RM3100 report magnetic-field changes and do not directly identify non-ferrous metal. Soil/sand/void entries are labels or bench-test presets, not validated geological/void classifiers. The firmware's learned signature match is experimental, not a validated material classifier.

## ADS1256 and sensor wiring assumptions

Proposed classic ESP32-WROOM-32 38-pin wiring used by the firmware:

| Signal | ESP32 / module connection |
|---|---|
| Shared SPI SCK / MOSI / MISO | GPIO18 / GPIO23 / GPIO35 |
| ADS1256 CS (active low) | GPIO5; add external 10 kΩ pull-up to 3.3 V so the boot-strap pin stays high while idle |
| ADS1256 DRDY (active low) | GPIO36 (input-only) |
| ADS1256 analog input | AIN0 = conditioned MCP6002 RX envelope; AINCOM = analog common |
| RM3100 SPI CS | GPIO4; RM3100 configured for SPI, sharing the bus with independent CS |
| MMC5983MA I2C | GPIO21 SDA / GPIO22 SCL, address 0x30 |
| TX driver logic | GPIO17 to TC4427 input; the TC4427 output drives a properly designed MOSFET stage, never the coil directly |
| Legacy receiver fallback | GPIO34, conditioned envelope only |

ADS1256 firmware settings are SPI mode 1 at 1 MHz, MUX AIN0–AINCOM (`0x08`), PGA=1, input buffer off, and 1000 SPS DRATE (`0xA1`) assuming a 7.68 MHz ADC clock. The conversion uses the ADS1256 bipolar scale `2 × VREF / (PGA × (2^23 − 1))`; the configured `ADS1256_VREF_VOLTS` default is 2.500 V. These are module assumptions, not a wiring certification. **Measure the actual module reference and check its CLKIN, analog supply/common-mode range, AINCOM arrangement, CS/DRDY polarity, MISO sharing, and breakout jumpers before connecting the front end. Confirm that CS, DRDY and MISO logic levels are 3.3-V-safe for the ESP32; use proper level shifting if a module drives 5 V logic.** Never connect the search coil directly to AIN0 or ESP32 ADC pins. MCP6002 output must already be safely conditioned and remain within the ADS1256 module's analog input range. The ADC, RM3100 and TFT share physical SPI wires; their chip selects and bus transactions must remain exclusive.

ADS1256 authority: [Texas Instruments ADS1256 datasheet](https://www.ti.com/lit/ds/symlink/ads1256.pdf) (SPI timing/registers, input MUX, conversion format, DRATE and full-scale transfer function).

## Verification and limitations

The firmware includes ADS1256 initialization/readback, averaging, RX-timeout/TX-off handling and SPP health telemetry (`rxAdcSource`, `ads1256Available`, `rxReadingValid`, `receiverBaselineValid`). Switching ADC sources invalidates incompatible receiver baselines and learned signatures; legacy GPIO34 calibration is retained when fallback remains selected. A new or changed front end still requires per-profile ground-balance and, if using the experimental classifier, re-learning known sample signatures.

No physical hardware test is implied by the source code. Confirm all module rails, common ground, pull-ups, board strap behavior, and coil-driver protection on a bench before enabling TX. A successful Flutter test/analyze run cannot establish electrical safety, analog accuracy, ADS1256 module compatibility, or sensor operation.
