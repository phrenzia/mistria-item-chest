// The button on the right of the hotbar, beside the waystone buttons when that mod is there. It's part of
// the hotbar, so it comes and goes with it.

function itemchest_button_spot() {
    var _w = ANCHOR.screen_canvas_size.x, _bar = floor((_w - 218) / 2), _way = global[$ "__waystone"];
    if (_way != undefined && _way[$ "buttons"] != undefined && !_way.buttons.list.freed) {
        var _l = _way.buttons.list;
        // straight to the right of the waystone button; above it when the game's own corner buttons are in the way
        if (_l.get_y() == 1 && _bar + _l.get_x() + 60 > _w - 100) { return { x: _l.get_x(), y: -31 }; }
        return { x: _l.get_x() + 32, y: _l.get_y() };
    }
    if (_w >= 570) { return { x: 218 + 12, y: 1 }; }
    return { x: min(_bar + 218 + 8, global[$ "__mag"] != undefined ? _w - 149 : _w) - 28 - _bar, y: -31 };
}
function itemchest_button_step() {
    var _rt = itemchest_rt(), _bar = ANCHOR.get_menu(Menu.Toolbar), _b = _rt.button;
    if (_b != undefined && (_bar == undefined || _b.bar != _bar || _b.node.freed || _b.node.marked_for_death)) { _b = undefined; _rt.button = undefined; }
    if (_bar == undefined || !itemchest_cfg().show_button) { return; }
    if (_b == undefined) {
        var _spr = try_string_to_asset("spr_itemchest_button");
        if (_spr == undefined) { return; }
        var _node = ANCHOR.sprite(_bar.backplate)
            .set_align(Align.LeftIn, Align.Middle)
            .set_sprite(_spr)
            .set_speed(0)
            .set_tap_sound(undefined)
            .set_label("itemchest_button")
            .listen_for_hovers()
            .set_think_callback(itemchest_button_think);
        ANCHOR.sprite(_node).set_align(Align.Center, Align.Middle).set_sprite(string_to_asset("spr_ui_item_wooden_chest"));
        _b = { bar: _bar, node: _node };
        _rt.button = _b;
    }
    var _s = itemchest_button_spot();
    _b.node.set_xy(_s.x, _s.y);
}
// Mouse only, like the hotbar slots: the talk key must keep working while the pointer happens to rest here.
function itemchest_button_think() {
    var _rt = itemchest_rt(), _b = _rt.button;
    if (_b == undefined) { return; }
    var _over = _b.node.is_hovered();
    _b.node.set_index(_over ? 1 : 0);
    if (!_over) { _rt.pressed = false; return; }
    if (INPUT.take_press(InputId.LeftMouse)) { _rt.pressed = true; }
    if (_rt.pressed && mouse_check_button_released(mb_left)) {
        _rt.pressed = false;
        TANGO.play("SoundEffects/UI/UIClick");
        itemchest_open();
    }
}
