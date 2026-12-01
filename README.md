# 基于 FPGA 的数字式工频有效值多用表

本项目对应《EDA 技术自主性学习与研究项目》PPT 第 19–29 页。使用 DE1-SoC（Cyclone V 5CSEMA5F31C6N）和两片外接 ADC0809，对同一路 49–51 Hz 交流信号同步测量电压、电流、有功功率、无功功率和功率因数。

## Quartus 工程

| 工程 | 用途 | 说明 |
| --- | --- | --- |
| [正式测量](projects/ac_multimeter/ac_multimeter.qpf) | 接两片外部 ADC0809，在 DE1-SoC 上实测 | [外接 ADC 接线](#外接-adc0809) |
| [波形演示](projects/ac_multimeter_demo/ac_multimeter_demo.qpf) | 用五份 VWF 演示双 ADC 握手、测量和异常处理 | [波形与操作步骤](projects/ac_multimeter_demo/README.md) |
| [无 ADC 自检](projects/ac_multimeter_selftest/ac_multimeter_selftest.qpf) | 用 SW1、SW0 选择三组内置样本，测试按键、LED、数码管和测量逻辑 | [自检步骤、预期读数与波形](projects/ac_multimeter_selftest/README.md) |

三个工程共用根目录的 `rtl/`。下载或移动时请保留完整的仓库目录结构。

## 设计与模块

参考 DTTIMES 的分频、模块例化和低电平七段译码。内部逻辑使用同一个 50 MHz 时钟。板载数码管各有独立段线，采用静态驱动。两片 ADC0809 接收同一时刻的转换触发，各自等待 EOC 先低后高，OE 置高 0.5 μs 后读数。电压、电流样本齐备后才写入同一采样窗口。

| 文件 | 功能 |
| --- | --- |
| [clock_gen.vhd](rtl/clock_gen.vhd) | 50 MHz 分频，输出 1 MHz ADC 时钟和 8 kHz 采样使能 |
| [adc0809.vhd](rtl/adc0809.vhd) | 单片 ADC0809 控制，顶层分别为电压和电流例化 |
| [sample_pair.vhd](rtl/sample_pair.vhd) | 按 125 μs 采样时隙配对，检测任一路缺样 |
| [window_accumulator.vhd](rtl/window_accumulator.vhd) | 去除 ADC 零点偏置，累加电压平方、电流平方和瞬时功率，记录触顶 |
| [power_calculator.vhd](rtl/power_calculator.vhd) | 计算五项读数并统一更新，应用增益和显示单位 |
| [integer_sqrt.vhd](rtl/integer_sqrt.vhd) | 每个时钟求一位整数平方根 |
| [unsigned_divider.vhd](rtl/unsigned_divider.vhd) | 每个时钟求一位无符号商 |
| [mode_control.vhd](rtl/mode_control.vhd) | 按键同步、20 ms 消抖、五档循环 |
| [binary_to_bcd.vhd](rtl/binary_to_bcd.vhd) | 二进制转四位 BCD |
| [seven_segment.vhd](rtl/seven_segment.vhd) | 一位数码管的低电平段码译码 |
| [meter_display.vhd](rtl/meter_display.vhd) | 选量、标记小数点和负号、显示过量程 |
| [ac_multimeter_top.vhd](rtl/ac_multimeter_top.vhd) | DE1-SoC 顶层，连接采样、运算、按键和显示 |

每个一秒窗口包含 8000 对样本。去偏后的采样码乘以各自的标定增益，得到以 V 和 A 为单位的瞬时值 uₖ、iₖ。

```text
U = √(Σ uₖ² / N)       I = √(Σ iₖ² / N)
P = Σ(uₖ × iₖ) / N     S = U × I
Q = √(max(S² − P², 0)) PF = |P| / S
```

运算先用未舍入的累加值计算，再按显示分辨率取整。正弦波下 Q 表示无功功率的幅值。含谐波时，该读数表示总非有功功率的幅值，其中包含畸变成分。PF 显示 0–1，S = 0 时显示 0.000。反向有功功率显示负号。

## 显示与按键

`KEY0` 复位并回到电压档，`KEY1` 每按一次切到下一档。板载小数点引脚悬空，程序用单独一位数码管的下横段标记小数点。四位有效数字按下表读取。

| 模式指示 | 测量量 | 显示范围 | 分辨率 |
| --- | --- | --- | --- |
| LEDR0 | 电压有效值 | 000.0–499.9 V | 0.1 V |
| LEDR1 | 电流有效值 | 00.00–49.99 A | 0.01 A |
| LEDR2 | 有功功率 | 00.00–25.00 kW，支持负号 | 0.01 kW |
| LEDR3 | 无功功率幅值 | 00.00–25.00 kvar | 0.01 kvar |
| LEDR4 | 功率因数 | 0.000–1.000 | 0.001 |

PPT 给出 500 V、50 A 标称量程，四位显示末码对应 499.9 V、49.99 A。换算后的读数超过显示范围或对应 ADC 码触及 0、255 时，显示 `OL` 并点亮 LEDR5。功率和 PF 档会检查两路 ADC。上电后显示 `----`，完成第一个一秒窗口才显示读数。任一路转换超时会丢弃当前窗口、显示 `----` 并点亮 LEDR6，重新收到完整窗口后自动恢复。

## 外接 ADC0809

接线依据资料中的 DE1-SoC Rev. F 原理图和常用管脚表。电压通道用 GPIO_0（JP1），电流通道用 GPIO_1（JP2）。表中的数字是 40 针排针物理针号。两片 ADC 的 ADDA、ADDB、ADDC 接低电平，选择 IN0。ADC0809 的引脚编号和时序见 [TI ADC0809 数据手册](https://www.ti.com/lit/ds/symlink/adc0809-n.pdf)。

| 信号 | ADC0809 引脚 | JP1 电压 | JP2 电流 |
| --- | --- | --- | --- |
| D0 | 17 | 1 | 1 |
| D1 | 14 | 2 | 2 |
| D2 | 15 | 3 | 3 |
| D3 | 8 | 4 | 4 |
| D4 | 18 | 5 | 5 |
| D5 | 19 | 6 | 6 |
| D6 | 20 | 7 | 7 |
| D7 | 21 | 8 | 8 |
| EOC | 7 | 9 | 9 |
| ALE | 22 | 10 | 10 |
| START | 6 | 13 | 13 |
| OE | 9 | 14 | 14 |
| CLK | 10 | 15，经过电平转换后分接两片 ADC | 共用 JP1 的 CLK |
| 数字地 | 13 | 12 或 30 | 与电压通道共地 |

每片 ADC0809 的 VCC（11 脚）和 REF+（12 脚）接 5 V，REF−（16 脚）接模拟地，偏置后的信号接 IN0（26 脚）。数字地在隔离后的低压侧共地。FPGA GPIO 使用 3.3 V LVTTL。D0–D7 和 EOC 由 ADC 经 5 V 容忍的 3.3 V 缓冲器接入 FPGA。ALE、START、OE 和 CLK 由 FPGA 经 5 V 供电的 TTL 输入缓冲器驱动 ADC。接口可用 TI 的 [SN74LVC245A](https://www.ti.com/product/SN74LVC245A) 和 [SN74AHCT125](https://www.ti.com/product/SN74AHCT125) 做电平转换。

## 校准与硬件验证

1. 用隔离低压信号源或经过隔离和限幅的变换器驱动两路模拟前端。每路使用 2.5 V 偏置和低输出阻抗的驱动，使 IN0 的**瞬时**电压落在 0–5 V 内。量程按变换后的 ADC 采样码标定。默认增益使额定正弦波峰值约为 112 码，即 IN0 约为 2.5 V ± 2.19 V，并为峰值留出余量。
2. 零输入时读取两路 ADC 中心码，填入顶层 `V_ZERO_CODE`、`I_ZERO_CODE`，默认均为 128。用已知有效值的低压信号测出去偏后码值的 RMS，令 `V_GAIN = round(10000 × 标准电压[V] / 电压码 RMS)`，`I_GAIN = round(10000 × 标准电流[A] / 电流码 RMS)`。默认每码相当于 6.3135 V 和 0.6313 A，实际值取决于变换器增益。
3. 用示波器检查两路 START 是否同相，以及每片 ADC 的 EOC 上升沿和 OE 读数是否落在同一个 125 μs 时隙。若加入外部采样保持，用共同触发让两路模拟输入在转换期间保持。
4. 用标准表在 49 Hz、50 Hz、51 Hz 和不同幅值下核对 U、I。用同相、60° 相差和正交信号核对 P、Q、PF，再测试超量程和单路 EOC 缺失。ADC0809 的 8 位量化、模拟前端增益与相位误差都会影响精度。PPT 的精度指标需以校准后的实测结果验收。

## 编译与仿真

用带 Cyclone V 器件支持的 Quartus 打开 [正式测量工程](projects/ac_multimeter/ac_multimeter.qpf)，运行 **Start Compilation**。工程已包含 [管脚分配](projects/ac_multimeter/ac_multimeter.qsf) 和 [50 MHz 时钟约束](projects/ac_multimeter/ac_multimeter.sdc)。板上接好外接 ADC 和电平转换电路后，可用 Programmer 通过 USB-Blaster 下载工程目录的 `output_files/ac_multimeter.sof`。当前工作区已完成 GHDL 仿真及 RTL 综合检查，Quartus 布局布线和实板验证待完成。

在工程目录运行以下命令。若 GHDL 没有加入 PATH，可通过环境变量 `GHDL` 指向其可执行文件。

```sh
./sim/run.sh --synth
```

- [tb_power_calculator.vhd](sim/tb_power_calculator.vhd) 用 8000 对量化样本逐项比对参考计算，覆盖 49–51 Hz、非整数频率、谐波、反向功率、零电流和 ADC 触顶。
- [tb_ac_multimeter.vhd](sim/tb_ac_multimeter.vhd) 模拟双 ADC 的 EOC 延迟与数据总线驱动时序。用缩短的窗口验证 8 kHz 转换、五档显示、按键消抖、过量程和缺样恢复。
- [tb_ac_multimeter_selftest.vhd](sim/tb_ac_multimeter_selftest.vhd) 验证三组内置样本的读数、拨码切换、复位和全亮测试。

| 仿真输入 | U (V) | I (A) | P (kW) | Q (kvar) | PF |
| --- | ---: | ---: | ---: | ---: | ---: |
| 50 Hz，电流滞后 90° | 428.3 | 42.83 | 0.00 | 18.34 | 0.000 |
| 51 Hz，电流滞后 60° | 428.6 | 28.57 | 6.12 | 10.61 | 0.500 |
| 50 Hz，反向电流 | 286.0 | 28.60 | −8.18 | 0.00 | 1.000 |
| 50 Hz，电压含三次谐波 | 436.7 | 28.56 | 6.11 | 10.88 | 0.489 |

## 通过 SSH 上传到 GitHub

在 GitHub 添加 SSH 公钥后，用 `ssh -T git@github.com` 核对返回的账号。当前项目的 `origin` 已使用 SSH。手动推送时可运行 `git push`。

装有全局 Codex 技能 `$github-ssh-push` 时，可以在项目目录运行以下命令。脚本推送当前分支，再通过 SSH 比对 GitHub 上的提交号。一致时会打印提交链接。加上 `--verify-only` 可只做比对。

```sh
"${CODEX_HOME:-$HOME/.codex}/skills/github-ssh-push/scripts/github-push.sh"
```
