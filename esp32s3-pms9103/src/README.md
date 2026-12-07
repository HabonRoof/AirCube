# ESP32-S3 + PMS9103M

用目前這份 AirCube 的 ESPHome **2024.12.0**（API、OTA、MQTT、`secrets.yaml`、網頁伺服器、`pmsx003`）接到攀藤 PMS9103M。第一版硬體是多餘的 nixie clock 主機板，感測器經 `hardware/` 的轉接板插在主機板 J3。

PMS9103M 的主動輸出是 32 byte、9600 8N1，和 AirCube 預設的 `PMSX003` 相同，所以韌體型號用 `PMSX003`，不是 `PMS5003ST`。

## 目錄

| 路徑 | 內容 |
| --- | --- |
| `hardware/` | KiCad 9 原理圖與 PCB：nixie J3 轉 PMS9103 的小轉接板 |
| `src/firmware/` | ESPHome 韌體 |
| `src/README.md` | 這份接線與編譯說明 |

AirCube 原本的 `Firmware/`、`Hardware/` 保持不動。

## 先決條件

- 多餘的 nixie clock **主機板**（ESP32-S3-WROOM-1，8 MB flash，CP2102）。顯示板先拔掉，因為 J3 是顯示板插座。
- Plantower PMS9103M。供電 5.0 V（4.5–5.5 V），UART 為 3.3 V TTL。
- USB-A 轉 USB-C 線。這塊板的 USB-C 資料腳接到 CP2102，C-to-C 線不能燒錄。
- ESPHome 2024.12.0：`pip install 'esphome==2024.12.0'`

## J3 接腳

J3 是 2.00 mm、2×5、odd/even 排針。Pin 1 是方焊盤，在 nixie PCB 上座標約 (112.25, 141)、元件旋轉 180° 後的腳位原點。

| J3 | 主機板網路 | ESP32-S3 | 本專案 |
| --- | --- | --- | --- |
| 1 | I2C0_SDA | GPIO6 | 不要用。BQ25601、BQ27441 |
| 2 | +3V3 | — | 不要用 |
| 3 | I2C0_SCL | GPIO5 | 不要用。BQ25601、BQ27441 |
| 4 | NIXIE_OE | GPIO4 | ESP TX → PMS RXD |
| 5 | I2C1_SDA | GPIO18 | 不要用。DS3231 |
| 6 | RGB_LED_DI | GPIO7 | ESP RX ← PMS TXD |
| 7 | I2C1_SCL | GPIO17 | 不要用。DS3231 |
| 8 | 未接 | — | 空腳 |
| 9 | +5V | TPS61022 輸出 | PMS VCC。韌體把 GPIO35 拉高才有 5 V |
| 10 | GND | GND | PMS GND |

PMS9103M 插座（面向感測器，1.25 mm 8 pin）：

| Pin | 名稱 | 轉接板 |
| --- | --- | --- |
| 1 | VCC | J3 pin 9，+5 V |
| 2 | GND | J3 pin 10 |
| 3 | SET | 不接。模組內部上拉，懸空就是連續量測 |
| 4 | RXD | J3 pin 4，ESP GPIO4 |
| 5 | TXD | J3 pin 6，ESP GPIO7 |
| 6 | RESET | 不接。內部上拉，低電位才重置 |
| 7 | NC | 不接 |
| 8 | NC | 不接 |

金屬外殼是 GND，不要碰到其他網路。進風口和出風口不要互吹。

## 其他 GPIO

預設只用 J3 上、顯示板拔掉之後不會跟其他晶片打架的兩支腳。UART 可以改到任何 GPIO，編譯時覆蓋：

```bash
PMS_TX=GPIO36 PMS_RX=GPIO37 ./build.sh compile
```

`PMS_TX` 是 ESP 送到感測器 RXD 的腳，`PMS_RX` 是 ESP 接收感測器 TXD 的腳。數字或 `GPIO36` 都可以。

主機板上這些腳已經接到別的零件，改過去之前要確認那顆零件沒有在推這條線：

| GPIO | 現況 |
| --- | --- |
| 43 / 44 | CP2102，燒錄與 log，不要拿去接感測器 |
| 0、3、45、46 | 開機 strap |
| 19 / 20 | 顯示板種類、VIN 狀態，也是 S3 的 USB D−/D+ |
| 5 / 6 | I2C0，充電器與電量計 |
| 17 / 18 | I2C1，DS3231 |
| 35 | 5 V 升壓使能，韌體必須維持輸出高電位 |
| 8、12、13 | 按鍵 |
| 9、10、11 | 陽極多工 |
| 15 | 高壓電源使能 |
| 16 | DFPlayer 的 5 V 開關 |
| 2 | RTC 中斷 |
| 41 / 42 | DFPlayer UART。模組沒焊上就可以拿來當 PMS UART |
| 1、14、21、36、37、40、47、48 | 模組焊盤上沒有走出線，要自己焊線 |

## 已編譯韌體

ESPHome 2024.12.0 已編成這兩個檔，在 `src/firmware/dist/`：

| 檔案 | 用途 |
| --- | --- |
| `pms9103-portable.factory.bin` | 整包映像，從 0x0 燒錄 |
| `pms9103-portable.ota.bin` | 之後做 OTA 用 |

這包是用 `secrets.example.yaml` 的佔位 Wi-Fi 編的。燒進去後若連不上家裡的網路，會開熱點 `PMS9103 Portal`，密碼 `12345678`。要改成自己的 Wi-Fi，先填 `secrets.yaml` 再執行 `./build.sh compile`。

用 USB-A 轉 USB-C 線，在接得上 CP2102 的電腦燒錄：

```bash
esptool.py --chip esp32s3 --port /dev/ttyUSB0 --baud 460800 write_flash 0x0 pms9103-portable.factory.bin
```

Windows 的序列埠通常是 `COMx`。

## 編譯與燒錄

```bash
cd src/firmware
cp secrets.example.yaml secrets.yaml
# 填 wifi_ssid、wifi_password、mqtt_broker，鍵名和 AirCube 一樣

./build.sh compile
./build.sh upload
```

`ROOM` 會進裝置名稱 `pms9103-<room>`。指定位址後，OTA 用：

```bash
ROOM=lab IP=192.168.1.50 OTA=true ./build.sh upload
```

序列埠是 CP2102、115200。燒錄後打開 `http://<裝置IP>/` 可看 PM 值。Home Assistant 用 ESPHome API，密碼空白，和 AirCube 一樣。MQTT broker 連不上不會重開機。

`5V Boost` 開機就是開。關掉之後 J3 pin 9 沒有 5 V，風扇會停。ESPHome 會警告 GPIO35 在帶 octal PSRAM 的 S3R8 上被佔用。這塊 nixie 主機板是沒有 PSRAM 的 WROOM-1，GPIO35 就是 TPS61022 的使能腳，警告可以忽略。

感測器上電後約 30 秒數值才穩定。韌體每 30 秒發布一次，和 AirCube 的 PMS 間隔相同。`PM 1.0` / `PM 2.5` / `PM 10` 是大氣環境濃度（µg/m³）。`CF1` 是廠測標準粒子濃度。粒子數是每 0.1 L 空氣、大於該粒徑的顆數。

## 轉接板

`hardware/nixie_j3_pms9103.kicad_pro` 用 KiCad 9 開啟。

- J1：2.00 mm 2×5 排針，pin 1 對準 nixie J3 pin 1 後插上。顯示板不要同時插。
- J2：JST GH `SM08B-GHS-TB`，1.25 mm 8 pin，給 PMS9103 的排線。Pin 1 是 VCC。
- C1 100 nF、C2 10 µF，跨在 5 V 與 GND。PMS 規格要求紋波 ≤ 200 mV。

5 V 來自主機板 TPS61022，不是這張轉接板自己升壓。韌體沒有把 GPIO35 拉高之前，J3 pin 9 沒有電。
