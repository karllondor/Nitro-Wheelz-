extends RefCounted
const Selector = preload("res://scripts/ui/lighting_selector.gd")
const Season = preload("season.gd")
const UI = preload("res://scripts/ui/v2/nw_ui.gd")

static func add_to(parent: Node, unit: float, selected: int, choose: Callable) -> void:
    parent.add_child(UI.label("SEASON","NWCaps"))
    var row := Selector.new()
    row.name = "Season"
    parent.add_child(row)
    row.configure(Season.LABELS,selected,choose,unit)
    var icons := [preload("res://assets/ui/v2/icons/day.svg"),preload("res://assets/ui/winter/snowflake.svg")]
    for i in row.get_child_count():
        var button := row.get_child(i) as Button
        button.icon = icons[i]
        button.add_theme_constant_override("icon_max_width",roundi(21*unit))
        button.expand_icon = true

static func local(parent: Node, unit: float, include_time: bool, narrow := false) -> void:
    add_to(parent,unit,Season.selected(),Season.select)
    if include_time:
        parent.add_child(UI.label("TIME OF DAY","NWCaps"))
        var row := Selector.new()
        row.name = "Time of day"
        parent.add_child(row)
        row.configure(Selector.TIME.LABELS,Selector.TIME.selected(),Selector.TIME.select,unit,true)
        if narrow:
            var grid := GridContainer.new()
            grid.columns = 2
            grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            var choices := row.get_children()
            row.add_child(grid)
            for choice in choices:
                choice.reparent(grid)
    if OS.has_feature("winter3_lab"):
        var options = preload("snow_lab_options.gd")
        parent.add_child(UI.label("WINTER LAB · RECONSTRUCTION","NWCaps"))
        var mode_row := Selector.new()
        parent.add_child(mode_row)
        mode_row.configure(options.MODES, options.mode(), func(index): options.Dev.set_value("winter3","mode",index),unit)
        parent.add_child(UI.label("VISUAL SNOW DEPTH · MM","NWCaps"))
        var depth_row := Selector.new()
        parent.add_child(depth_row)
        depth_row.configure(["55","80","95","120"],options.DEPTHS.find(options.depth_mm()),func(index): options.Dev.set_value("winter3","depth",index),unit)
