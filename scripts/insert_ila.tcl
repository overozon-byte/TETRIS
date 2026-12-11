proc add_ila {core clock probes} {
    create_debug_core $core ila
    set_property C_DATA_DEPTH 4096 [get_debug_cores $core]
    connect_debug_port $core/clk [get_nets $clock]

    set port_index 0
    foreach probe $probes {
        set nets {}
        foreach name $probe {
            set net [get_nets -quiet $name]
            if {[llength $net] != 1} { error "Missing or ambiguous ILA net: $name" }
            lappend nets $net
        }
        if {$port_index > 0} { create_debug_port $core probe }
        set port $core/probe$port_index
        set_property port_width [llength $nets] [get_debug_ports $port]
        connect_debug_port $port $nets
        incr port_index
    }
}

proc net_bus {name width} {
    set bits {}
    for {set i 0} {$i < $width} {incr i} {
        lappend bits [format {%s[%d]} $name $i]
    }
    return $bits
}

add_ila ila_game game_clk [list \
    [net_bus game/sound_ctrl 2] \
    [net_bus game/u_field/ila_piece_row 6] \
    [net_bus game/u_field/ila_piece_col 5] \
    {game/u_field/ila_piece_active} {game/u_field/ila_field_write} {game/gen_req} \
    [net_bus game/ctrl 2] {game/sys_reset} {game_over_OBUF}]

add_ila ila_vga pixel_clk [list \
    {scan/ila_piece_pixel} {hsync_OBUF} {vsync_OBUF} \
    {{vga_r_OBUF[0]}} {{vga_g_OBUF[0]}} {{vga_g_OBUF[2]}} {{vga_b_OBUF[0]}} \
    [net_bus scan/u_sync/ila_scan_x 10] [net_bus scan/u_sync/ila_scan_y 10]]

if {[llength [get_debug_cores -quiet dbg_hub]]} {
    connect_debug_port dbg_hub/clk [get_nets clk_IBUF_BUFG]
    set_property C_CLK_INPUT_FREQ_HZ 100000000 [get_debug_cores dbg_hub]
}
