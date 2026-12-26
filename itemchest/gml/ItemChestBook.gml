// The window, in the game's own book: categories on the left, items on the right.

#macro ITEMCHEST_COLUMNS 6
#macro ITEMCHEST_PER_PAGE 60

function itemchest_cat_name(_cat) { return _cat.name == undefined ? "Seeds" : local_get(_cat.name); }

function itemchest_page() constructor {
    self.journal = undefined;                                        // filled in by the game's own spawn function
    self.left = undefined;
    self.grid = undefined;
    self.bar = undefined;
    self.title = undefined;
    self.tooltip = undefined;
    self.name = "";
    self.ids = [];
    self.at = 0;                                                     // page of the grid
    self.icons = [];

    static close = function() { self.drop_tooltip(); itemchest_rt().book = undefined; };

    static setup = function() {
        self.left_pilot = self.journal.new_pilot().allow_vertical_wrapping();
        self.right_pilot = self.journal.new_pilot();
        self.journal.left_page.set_sprite(spr_ui_journal_book_page_layout_quests_left);
        self.journal.right_page.set_sprite(spr_ui_journal_book_page_layout_quests_right);
        title_for_journal(ANCHOR.wrap_for_local("Item chest"), self.journal.left_header, string_to_asset("spr_ui_item_wooden_chest"));
        var _cats = itemchest_index().cats, _first = undefined;
        for (var _i = 0; _i < array_length(_cats); _i++) {
            if (array_length(itemchest_open_ids(_cats[_i])) == 0) { continue; }
            if (_first == undefined || _cats[_i].key == itemchest_rt().page) { _first = _cats[_i]; }
        }
        if (_first == undefined) { itemchest_rt().page = ""; self.name = ANCHOR.wrap_for_local("Items"); } else { self.pick(_first); }
        self.list();
        self.show();
        ANCHOR.set_active_pilot(self.left_pilot);
    };

    // ---- left ----
    static list = function() {
        if (self.left != undefined) { self.left.free(); }
        self.left_pilot.reset();
        self.left = create_scroller(self.journal.left_body).subscribe_to_pilot(self.left_pilot);
        self.row("Put back", "Items from this chest", string_to_asset("spr_ui_item_wooden_chest"), undefined, function(_me) { itemchest_put_back(); _me.show(); }, [self]);
        self.row("Search", "Find an item by name", string_to_asset("spr_ui_generic_renown_magnify_icon_enabled"), undefined, function(_me) { _me.ask(); }, [self]);
        var _cats = itemchest_index().cats;
        for (var _i = 0; _i < array_length(_cats); _i++) {
            var _n = array_length(itemchest_open_ids(_cats[_i]));
            if (_n > 0) { self.row(itemchest_cat_name(_cats[_i]), string(int64(_n)) + (_n == 1 ? " item" : " items"), _cats[_i].icon, _cats[_i].key, function(_me, _cat) { _me.pick(_cat); _me.show(); ANCHOR.set_active_pilot(_me.right_pilot); }, [self, _cats[_i]]); }
        }
    };
    static row = function(_text, _small, _spr, _key, _fn, _args) {
        var _w = self.left.canvas.get_width() - 30, _h = ANCHOR.text_height(_text, _w, undefined, undefined, true);
        var _el = self.left.new_element(max(26, _h + ANCHOR.text_height(_small, _w, undefined, undefined, true) + 9)).add_to_pilot(self.left_pilot, true);
        ANCHOR.sprite(_el).set_align(Align.LeftIn, Align.Middle).set_x(5 + floor((18 - sprite_get_width(_spr)) / 2)).set_sprite(_spr);
        self.put(_el, _text, 27, 4, _w, CommonLutIndex.Standard);
        self.put(_el, _small, 27, 4 + _h, _w, CommonLutIndex.Gray);
        if (_key != undefined) { _el.set_selected_getter(function(_k) { return itemchest_rt().page == _k; }, [_key]); }
        _el.set_tap_callback(_fn, _args);
    };
    static put = function(_parent, _t, _x, _y, _w, _lut) {
        ANCHOR.text(_parent).set_align(Align.LeftIn, Align.TopIn).set_xy(_x, _y).set_text(ANCHOR.reflow(_t, _w, ANCHOR.get_text_font(), true)).set_lut(COMMON_LUT, _lut);
    };

    // ---- what to show ----
    static pick = function(_cat) {
        itemchest_rt().page = _cat.key;
        self.name = _cat.name ?? ANCHOR.wrap_for_local(itemchest_cat_name(_cat));
        self.ids = itemchest_sorted(itemchest_open_ids(_cat));
        self.at = 0;
    };
    static ask = function() {
        var _box = popup_creator(ANCHOR.wrap_for_local("Search")).use_pilot(false);
        _box.manual_exit_listening = false;
        _box.create_button("misc_local/cancel", function(_p) { _p.name_input.set_text(""); }, [_box]);      // closing it empty searches for nothing
        text_input_popup_configuration(_box, "", 120, function(_text, _me) {
            if (itemchest_rt().book != _me.journal || _me.journal.close_requested) { return; }
            itemchest_rt().page = "";
            _me.name = ANCHOR.wrap_for_local("\"" + _text + "\"");
            _me.ids = itemchest_sorted(itemchest_find(_text));
            _me.at = 0;
            _me.show();
        }, [self]);
    };

    // ---- right ----
    static heading = function(_key, _lut) {
        if (self.title != undefined) { ANCHOR.free_node(self.title); }
        self.title = title_for_journal(_key, self.journal.right_header, undefined);
        self.title.set_lut(COMMON_LUT, _lut);
    };
    static drop_tooltip = function() {
        if (self.tooltip != undefined) { self.tooltip.close(); self.tooltip = undefined; }
    };
    static show = function() {
        self.drop_tooltip();
        self.heading(self.name, CommonLutIndex.Header);
        if (self.grid != undefined) { self.grid.free(); }
        if (self.bar != undefined) { ANCHOR.free_node(self.bar); }
        self.right_pilot.reset();
        self.icons = [];
        var _body = self.journal.right_body, _n = array_length(self.ids), _pages = max(1, ceil(_n / ITEMCHEST_PER_PAGE)), _top = 23;
        self.at = clamp(self.at, 0, _pages - 1);
        self.bar = ANCHOR.positional(_body).set_size(_body.get_width(), 46);
        // how many to take with one click
        var _amounts = [1, 10, 100, 999];
        for (var _i = 0; _i < 4; _i++) {
            var _b = common_slice(self.bar, 44, 20).set_xy(44 * _i, 0).add_to_pilot(self.right_pilot);
            ANCHOR.text(_b).set_align(Align.Center, Align.Middle).set_text("x" + string(int64(_amounts[_i]))).set_lut(COMMON_LUT, CommonLutIndex.Standard);
            _b.set_selected_getter(function(_a) { return itemchest_rt().amount == _a; }, [_amounts[_i]]);
            _b.set_tap_callback(function(_a) { itemchest_rt().amount = _a; }, [_amounts[_i]]);
        }
        self.right_pilot.request_newline();
        if (_pages > 1) {
            _top = 45;
            self.turn(0, "misc_local/back", -1, _pages);
            ANCHOR.text(self.bar).set_align(Align.Center, Align.TopIn).set_y(26).set_text(string(int64(self.at + 1)) + "/" + string(int64(_pages))).set_lut(COMMON_LUT, CommonLutIndex.Standard);
            self.turn(_body.get_width() - 60, "misc_local/next", 1, _pages);
            self.right_pilot.request_newline();
        }
        self.grid = create_scroller(_body, Vec2(-1, _top), Vec2(_body.get_width() + 3 - SCROLLBAR_WIDTH, _body.get_height() - _top)).subscribe_to_pilot(self.right_pilot);
        var _w = self.grid.canvas.get_width();
        if (_n == 0) {
            var _t = array_length(itemchest_index().cats) > 0 && self.name != ANCHOR.wrap_for_local("Items") ? "Nothing in here has that in its name." : "Pick something up once, and you can take more of it here.";
            self.put(self.grid.new_element(ANCHOR.text_height(_t, _w - 10, undefined, undefined, true) + 9), _t, 5, 4, _w - 10, CommonLutIndex.Standard);
            return;
        }
        var _from = self.at * ITEMCHEST_PER_PAGE, _to = min(_n, _from + ITEMCHEST_PER_PAGE), _pad = floor((_w - ITEMCHEST_COLUMNS * 26 + 2) / 2);
        var _el = self.grid.new_element(ceil((_to - _from) / ITEMCHEST_COLUMNS) * 26 + 6);
        for (var _i = _from; _i < _to; _i++) {
            var _k = _i - _from, _id = self.ids[_i];
            if (_k > 0 && _k % ITEMCHEST_COLUMNS == 0) { self.right_pilot.request_newline(); }
            var _sq = common_slice(_el, 24, 24).set_xy(_pad + 26 * (_k % ITEMCHEST_COLUMNS), 4 + 26 * (_k div ITEMCHEST_COLUMNS)).listen_for_hovers().set_tap_sound(undefined).add_to_pilot(self.right_pilot);
            var _item = itemchest_make(_id);
            array_push(self.icons, { node: item_node(_sq, _item, itemchest_held(_id)), item: _item, id: _id });
            _sq.set_think_callback(function(_me, _s, _it) { _me.hover(_s, _it); }, [self, _sq, _item]);
            _sq.set_tap_callback(function(_me, _it) { _me.take(_it); }, [self, _id]);
        }
    };
    static turn = function(_x, _key, _step, _pages) {
        var _b = common_slice(self.bar, 60, 20).set_xy(_x, 22).add_to_pilot(self.right_pilot);
        ANCHOR.text(_b).set_align(Align.Center, Align.Middle).set_key(_key).set_lut(COMMON_LUT, CommonLutIndex.Standard);
        _b.set_tap_callback(function(_me, _s, _n) { _me.at = (_me.at + _s + _n) % _n; _me.show(); ANCHOR.set_active_pilot(_me.right_pilot); }, [self, _step, _pages]);
    };
    static hover = function(_sq, _item) {
        if (_sq.hover_duration() >= 30) {
            if (self.tooltip == undefined) { self.tooltip = create_tooltip(_item, _sq); }
        } else if (self.tooltip != undefined && self.tooltip.source_node == _sq) { self.drop_tooltip(); }
    };
    static take = function(_id) {
        var _got = itemchest_take(_id, itemchest_rt().amount);
        if (_got == 0) { TANGO.play("SoundEffects/UI/UIUnableToInteract"); self.heading(ANCHOR.wrap_for_local("Your bags are full"), CommonLutIndex.Red); return; }
        if (itemchest_museum_wants(_id)) { self.heading(ANCHOR.wrap_for_local("Not for the museum yet"), CommonLutIndex.Header); }
        else { self.heading(self.name, CommonLutIndex.Header); }
        for (var _i = 0; _i < array_length(self.icons); _i++) { var _x = self.icons[_i]; if (_x.id == _id) { _x.node.set_to_item(_x.item, itemchest_held(_id)); } }
    };
}
// How many of this you have with you, for the little number on the picture.
function itemchest_held(_id) { return min(999, ARI.inventory.item_id_quantity(_id)); }
