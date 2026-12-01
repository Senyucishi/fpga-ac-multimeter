# Quartus 功能演示波形

每份 VWF 都包含完整的顶层输入激励，以及 GHDL 仿真记录的输出参考轨迹。在 Quartus 波形编辑器里打开即可查看，运行功能仿真可以重新计算输出。ADC 数据总线在每次 EOC 上升前更新，并保持到下一次更新。

| 波形 | 总时长 | 演示内容 |
| --- | ---: | --- |
| [01_adc_handshake.vwf](01_adc_handshake.vwf) | 380 μs | 放大 125–245 μs。看两路 ALE、START 同步，EOC 分别返回，OE 各拉高 500 ns。首对样本为电压 `0xC0`、电流 `0xA0`。 |
| [02_measurement_modes.vwf](02_measurement_modes.vwf) | 24 ms | 电压、电流均为 50 Hz，电流滞后 60°。约 20.129 ms 显示 428.3 V，随后切换到 28.56 A、06.11 kW、10.60 kvar、0.499，并返回电压档。第一次按键加入抖动，观察 `ledr[4:0]` 只切换一档。 |
| [03_overrange.vwf](03_overrange.vwf) | 42 ms | 首个窗口有一次电压码触及 `0xFF`。约 20.129 ms 电压档显示 `OL`、LEDR5 亮。约 21.100 ms 切到电流档时仍有正常读数，约 22.100 ms 切到有功档时再次显示 `OL`。第二个窗口正常，约 40.129 ms 清除告警。 |
| [04_adc_timeout.vwf](04_adc_timeout.vwf) | 42 ms | 约 21.004 ms 发出电流 ADC 的 START，该时隙没有 EOC 低脉冲和 OE。约 21.125 ms LEDR6 点亮并显示 `----`。连续收到下一组 160 对样本后，约 41.129 ms 恢复读数。 |
| [05_reverse_power.vwf](05_reverse_power.vwf) | 23 ms | 电流与电压反相。约 21.300 ms 切到有功档，显示 −12.25 kW，`hex5` 段码变为 `0x3F`。 |

数码管按 `hex5` 到 `hex0` 从左到右排列。段码为低电平点亮，`0x3F` 是负号或横线，`0x77` 是小数点位置，`0x7F` 是空白。LEDR0–4 分别对应电压、电流、有功、无功和功率因数。

## 在 Quartus 中重新运行

1. 打开 [ac_multimeter_demo.qpf](ac_multimeter_demo.qpf)，运行 **Processing → Start Compilation**。演示工程将顶层参数设为 `WINDOW_SAMPLES = 160` 和 `DEBOUNCE_CYCLES = 5000`，对应 20 ms 测量窗口和 100 μs 消抖。板级工程 [ac_multimeter.qpf](../ac_multimeter/ac_multimeter.qpf) 使用原来的 1 s 窗口和 20 ms 消抖。
2. 使用 **File → Open** 选中某个 `.vwf`，在 Simulation Waveform Editor 中选择 **Simulation → Run Functional Simulation**。使用 Quartus 中已配置的 ModelSim 或 Questa。若新版 Questa 提示 `-novopt` 已弃用，可在 **Simulation Settings** 中去掉该选项。[Altera 的设置说明](https://community.altera.com/discussions/quartus-prime/university-program-vwf-simulation/337599)
3. 放大表中的时间段，核对 `ledr` 和 `hex5…hex0`。表中时间以 GHDL 的 RTL 仿真为准。

当前环境已验证 RTL 激励和输出，并检查 VWF 的节点和各段时长。Quartus 图形界面的打开和重跑尚待在安装 Quartus 的环境中验证。
