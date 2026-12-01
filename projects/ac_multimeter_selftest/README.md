# 没有外接 ADC 时的 DE1-SoC 自检

用 [自检工程](ac_multimeter_selftest.qpf) 可以直接检查 FPGA 的计算、按键、LED 和数码管。FPGA 内部的两个模拟 ADC 收到 START 后分别等约 90 μs 和 112 μs，再发出 EOC，并在 OE 打开时提供数字样本。用板上的 **SW1、SW0** 在三组 50 Hz 样本之间切换。

## 上板怎么测

1. 在 Quartus 打开 `ac_multimeter_selftest.qpf`，点 **Processing → Start Compilation**。
2. 给板子供电，用 USB-Blaster II 连电脑。在 **Tools → Programmer** 里选 USB-Blaster，加入编译生成的 `output_files/ac_multimeter_selftest.sof`，勾选 **Program/Configure**，点 **Start**。[DE1-SoC 用户手册](https://community.altera.com/t5/s/jgyke29768/attachments/jgyke29768/fpga-device/73098/1/DE1-SoC_User_manual_revf.pdf)
3. 先把 **SW1、SW0** 都拨到 0，再按一下 **KEY0** 并松开。数码管应显示 **428.3**，**LEDR0** 和 **LEDR9** 亮。LEDR9 表示当前档的计算结果与预期一致。小数点用单独一位的下横线显示。
4. 按 **KEY1** 依次查看电压、电流、有功、无功和功率因数。换一组时拨动 **SW1、SW0**，系统自动回到电压档，重新收满约 20 ms 的样本后显示新读数。
5. 按住 **KEY2**，六个数码管应显示 **888888**，十个红灯应全亮。松开后恢复原来的读数。若有一个灯或一段横线始终不亮，就能看出是哪一处有问题。

| SW1 SW0 | 模拟输入 | 电压 U | 电流 I | 有功 P | 无功 Q | 功率因数 PF |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| `00` | 电流滞后 60° | 428.3 V | 28.56 A | 6.11 kW | 10.60 kvar | 0.499 |
| `01` | 电压、电流同相 | 357.4 V | 35.74 A | 12.77 kW | 0.00 kvar | 1.000 |
| `10` | 电压、电流反相 | 286.0 V | 28.60 A | −8.18 kW | 0.00 kvar | 1.000 |

拨杆朝板边为 0，朝上为 1。两只都拨到 1 时使用第 0 组，与 `00` 相同。正常显示时，LEDR8 和 LEDR7 以二进制显示正在用哪组数据，LEDR0–4 依次指示五个测量档位。[DE1-SoC 用户手册](https://community.altera.com/t5/s/jgyke29768/attachments/jgyke29768/fpga-device/73098/1/DE1-SoC_User_manual_revf.pdf#page=25)

这个自检覆盖板载时钟、三个按键、显示和 FPGA 内部的测量流程。外接 ADC、GPIO 接线及模拟测量精度需要用外部硬件另行验证。

## 预期读数怎么算

每组有 160 对 8 位 ADC 样本，先各减去零点码 128。第 0 组的电压、电流样本峰值分别为 96 和 64 码，第 1 组均为 80 码，第 2 组均为 64 码。第 2 组的电流码减去 128 后，恰好是同一时刻电压码减去 128 后的相反数。

| SW1 SW0 | 电压平方和 | 电流平方和 | 电压与电流乘积和 |
| --- | ---: | ---: | ---: |
| `00` | 736372 | 327588 | 245096 |
| `01` | 512740 | 512740 | 512740 |
| `10` | 328300 | 328300 | −328300 |

两路平方和各除以 160、开平方，再乘标定增益，得到 U、I。乘积和除以 160，再乘两路增益，得到 P。例如第 2 组的有功功率为 `−328300 ÷ 160 × 6.3135 × 0.6313` W，显示为 **−8.18 kW**。令视在功率 S = U × I，Q 为 √(S² − P²)，PF 为 |P| ÷ S。表中读数采用 FPGA 的定点精度，程序比对当前档的段码后点亮 LEDR9。

## 查看自检波形

打开 [06_board_selftest.vwf](06_board_selftest.vwf)。里面有 50 MHz 时钟、三个按键和 LED、数码管的参考输出。要重新仿真，先打开自检工程并编译，再从波形编辑器选择 **Simulation → Run Functional Simulation**。

| 仿真时间 | 应看到什么 |
| --- | --- |
| 约 20.129 ms | 首次出现 428.3，LEDR9 亮 |
| 21–22 ms | KEY2 按住，`ledr` 全 1，`hex0–hex5` 全 0，画面为 888888 |
| 约 43 ms | KEY1 通过 20 ms 消抖，切到 28.56，档位灯从 LEDR0 换成 LEDR1 |
| 45 ms | SW 切到 `01`，旧结果清空，LEDR7 亮 |
| 约 65.13 ms | 第 1 组显示 357.4，LEDR9 亮 |
| 66 ms | SW 切到 `10`，旧结果清空，LEDR8 亮 |
| 约 86.13 ms | 第 2 组显示 286.0，LEDR9 亮 |
| 87–88 ms | KEY0 按下，显示等待横线，LEDR9 灭 |

[自检顶层](../../rtl/ac_multimeter_selftest_top.vhd) 接板载引脚，[ADC 测试信号源](../../rtl/adc0809_test_source.vhd) 提供样本。板级自检和输出波形使用同样的 160 点窗口、20 ms 按键消抖。
