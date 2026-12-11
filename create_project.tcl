# Vivado Tcl Console: source {C:/path/to/create_project.tcl}
# Batch mode: vivado -mode batch -source "C:/path/to/create_project.tcl"

set tetris_root [file normalize [file dirname [info script]]]
set tetris_project_dir [file join $tetris_root vivado_project]
set tetris_project_file [file join $tetris_project_dir Tetris_ILA.xpr]
set tetris_testbench [file join $tetris_root rtl tb_tetris_top.sv]
if {![file isfile $tetris_testbench]} {
    error "Missing simulation source: $tetris_testbench"
}

set tetris_open_project [current_project -quiet]
if {[llength $tetris_open_project]} {
    set tetris_open_file [file normalize [file join \
        [get_property DIRECTORY $tetris_open_project] \
        [get_property NAME $tetris_open_project].xpr]]
    if {$tetris_open_file ne $tetris_project_file} {
        error "Close the current Vivado project before opening $tetris_project_file"
    }
} elseif {[file isfile $tetris_project_file]} {
    open_project $tetris_project_file
} else {
    set tetris_rtl [lsort [lsearch -all -inline -not -exact \
        [glob -nocomplain -types f -directory [file join $tetris_root rtl] *.v *.sv] $tetris_testbench]]
    set tetris_xdc [file join $tetris_root constraints tetris_top.xdc]
    set tetris_ila_setup [file join $tetris_root scripts insert_ila.tcl]
    if {![llength $tetris_rtl] || ![file isfile $tetris_xdc] || ![file isfile $tetris_ila_setup]} {
        error "Expected the rtl, constraints and scripts folders alongside create_project.tcl"
    }

    create_project Tetris_ILA $tetris_project_dir -part xc7a35tcsg324-1
    add_files -fileset sources_1 -norecurse $tetris_rtl
    set_property top tetris_top [get_filesets sources_1]
    set_property verilog_define TETRIS_ILA [get_filesets sources_1]
    update_compile_order -fileset sources_1

    add_files -fileset constrs_1 -norecurse [list $tetris_xdc]
    set_property USED_IN_SYNTHESIS false [get_files [list $tetris_xdc]]
    set_property STEPS.OPT_DESIGN.TCL.PRE $tetris_ila_setup [get_runs impl_1]
}

set tetris_sim [get_filesets sim_1]
set tetris_old_testbench [file join $tetris_root sim tb_tetris_top.sv]
if {$tetris_old_testbench in [get_files -quiet -of_objects $tetris_sim]} {
    remove_files -fileset sim_1 [list $tetris_old_testbench]
}
if {$tetris_testbench ni [get_files -quiet -of_objects $tetris_sim]} {
    add_files -fileset sim_1 -norecurse [list $tetris_testbench]
}
set_property top tb_tetris_top $tetris_sim
set_property xsim.simulate.runtime all $tetris_sim
update_compile_order -fileset sim_1

puts "Tetris ILA project is open: $tetris_project_file"
