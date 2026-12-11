# ѕлата Digilent Arty A7-35T и плата расширени€. –аспиновка VGA2 и листинги 15Ц17.
set_property -dict {PACKAGE_PIN E3 IOSTANDARD LVCMOS33} [get_ports clk]
create_clock -name sys_clk_pin -period 10.000 -waveform {0.000 5.000} [get_ports clk]

# ƒелитель начинает с нул€. —охран€ем относительную фазу тактов игры и VGA при анализе таймингов.
create_generated_clock -name pixel_clk -source [get_ports clk] -edges {3 7 11} [get_pins {divider_reg[1]/Q}]
create_generated_clock -name game_clk -source [get_ports clk] -edges {15 31 47} [get_pins {divider_reg[3]/Q}]

#  нопки Arty BTN0ЦBTN3, активный уровень 1.
set_property -dict {PACKAGE_PIN D9 IOSTANDARD LVCMOS33} [get_ports btn_reset]
set_property -dict {PACKAGE_PIN C9 IOSTANDARD LVCMOS33} [get_ports btn_left]
set_property -dict {PACKAGE_PIN B9 IOSTANDARD LVCMOS33} [get_ports btn_right]
set_property -dict {PACKAGE_PIN B8 IOSTANDARD LVCMOS33} [get_ports btn_down]

# —игналы PS/2 проход€т через синхронизаторы в тактовом домене игры 6,25 ћ√ц.
set_property -dict {PACKAGE_PIN P17 IOSTANDARD LVCMOS33 PULLUP TRUE} [get_ports ps2_clk]
set_property -dict {PACKAGE_PIN R17 IOSTANDARD LVCMOS33 PULLUP TRUE} [get_ports ps2_data]
set_false_path -from [get_ports {btn_reset btn_left btn_right btn_down ps2_clk ps2_data}]

# ÷ветовые сигналы VGA R3G3B2 идут на внутренний разъЄм, синхросигналы Ч на внешний.
set_property -dict {PACKAGE_PIN R16 IOSTANDARD LVCMOS33} [get_ports {vga_r[0]}]
set_property -dict {PACKAGE_PIN N16 IOSTANDARD LVCMOS33} [get_ports {vga_r[1]}]
set_property -dict {PACKAGE_PIN N14 IOSTANDARD LVCMOS33} [get_ports {vga_r[2]}]
set_property -dict {PACKAGE_PIN U17 IOSTANDARD LVCMOS33} [get_ports {vga_g[0]}]
set_property -dict {PACKAGE_PIN T18 IOSTANDARD LVCMOS33} [get_ports {vga_g[1]}]
set_property -dict {PACKAGE_PIN R18 IOSTANDARD LVCMOS33} [get_ports {vga_g[2]}]
set_property -dict {PACKAGE_PIN P18 IOSTANDARD LVCMOS33} [get_ports {vga_b[0]}]
set_property -dict {PACKAGE_PIN N17 IOSTANDARD LVCMOS33} [get_ports {vga_b[1]}]
set_property -dict {PACKAGE_PIN T11 IOSTANDARD LVCMOS33} [get_ports hsync]
set_property -dict {PACKAGE_PIN P14 IOSTANDARD LVCMOS33} [get_ports vsync]

# Ћевый канал звукового разъЄма платы расширени€ и светодиод LED0 платы Arty.
set_property -dict {PACKAGE_PIN V15 IOSTANDARD LVCMOS33} [get_ports audio_out]
set_property -dict {PACKAGE_PIN H5 IOSTANDARD LVCMOS33} [get_ports game_over]
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
