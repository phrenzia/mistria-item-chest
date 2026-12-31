// A chest with an endless supply of every item in the game.
//
// What a copy is not: a find. The game notes every item the first time you get it (that fills the almanac),
// and the museum achievements are about finding things yourself. So taking something you haven't found yet
// leaves that note empty, and the museum only accepts copies of things you've found.
//
// What a copy is worth: nothing. Each copy carries a mark in a field the game keeps for coins and leaves
// empty on every other item. The game saves that field and never stacks items that differ in it, so copies
// stay apart from what you found, and at the end of the day they sell for 0. The gold you've earned and
// your town rank therefore only grow from your own things.

function itemchest_rt() {
    if (global[$ "__itemchest"] == undefined) {
        global.__itemchest = {
            registered: false,
            hotkeys: false,
            cfg: undefined,
            index: undefined,      // every item sorted into categories, worked out once
            dishes: undefined,     // item -> cooking challenge that asks for it
            watch: undefined,
            watched: undefined,    // the inventories being watched; loading a save makes new ones
            found: undefined,      // item -> found by yourself, never because of a copy
            unfound: [],           // items you carry copies of without having found them
            museum: undefined,     // the donation window that's been looked at
            amount: 1,
            page: "",              // last open category
            book: undefined,
            button: undefined,
            pressed: false,
            has: itemchest_has,    // for other mods: can this item be taken right now?
            is_found: itemchest_is_found,      // and: have you found it yourself?
        };
    }
    return global.__itemchest;
}
function itemchest_reset(_ctx) {
    var _rt = itemchest_rt();
    _rt.watch = undefined;
    _rt.watched = undefined;
    _rt.found = undefined;
    _rt.unfound = [];
    _rt.museum = undefined;
    _rt.page = "";
    _rt.book = undefined;
    _rt.button = undefined;
    _rt.pressed = false;
}

// Settings live in mod_data/itemchest/itemchest.json
// only_found_items: the chest only holds what you've found yourself
function itemchest_cfg() {
    var _rt = itemchest_rt();
    if (_rt.cfg != undefined) { return _rt.cfg; }
    var _src = mmapi_config_read_valid(ITEMCHEST_NAME, 1), _k = _src[$ "chest_key"];
    _rt.cfg = {
        chest_key: (is_string(_k) && mmapi_hotkey_binding_from_name(_k) != undefined) ? _k : "I",
        show_button: mmapi_config_bool(_src, "show_button", true),
        only_found_items: mmapi_config_bool(_src, "only_found_items", false),
    };
    mmapi_config_write(ITEMCHEST_NAME, 1, _rt.cfg);
    return _rt.cfg;
}

// ---- what's in the chest ----
// Things that only make sense once: everything the game itself won't let you sell or give away (keys, story
// and festival items, songs, keepsakes), what turns into gold or surprises, and a few stand-ins.
function itemchest_never(_id) {
    static _names = ["perpetual_soup_pot", "mist_held_item", "unknown_item", "fake_essence", "world_fountain", "dungeon_fountain_health", "dungeon_fountain_stamina",
        "balors_crate", "clay_key", "dragonsworn_helmet", "dragonsworn_greaves", "dragonsworn_chest_and_pants", "ruins_tablet_rubbing", "ryis_lumber", "unusual_seed", "lurid_colored_drink", "confiscated_coffee",
        "stinky_stamina_potion", "soup_of_the_day", "soup_of_the_day_gold", "harvest_day_pie", "horse_potion"];
    var _p = ITEM_PROTOTYPES[_id];
    if (_p == undefined || _p.icon_sprite == undefined || _p.soulbind != undefined || _p.set_unlock != undefined) { return true; }
    switch (_p.use) {
        case ItemUse.IdentifyItem: case ItemUse.OpenChest: case ItemUse.CrackEgg: case ItemUse.UnpackBundle:
        case ItemUse.GainGold: case ItemUse.GainGoldInstant: case ItemUse.ExpandInventory: case ItemUse.LearnRecipe:
        case ItemUse.UnlockCosmetic: case ItemUse.UnlockAnimalCosmetic: case ItemUse.UnlockPetCosmetic: case ItemUse.UnlockPetSkin:
        case ItemUse.UnlockDate: case ItemUse.UnlockSong: return true;
    }
    return array_contains(_names, item_id_to_string(_id));
}
// The almanac's own categories, plus seeds, equipment and the rest. Every item is in exactly one.
function itemchest_index() {
    var _rt = itemchest_rt();
    if (_rt.index != undefined) { return _rt.index; }
    var _cats = [], _by = {}, _of = array_create(ItemId.LEN, undefined), _kin = {}, _src = fiddle_get("ui/menus/sub_menus/almanac/categories");
    var _add = function(_cats, _by, _key, _name, _icon) { _by[$ _key] = { key: _key, name: _name, icon: _icon, ids: [] }; array_push(_cats, _by[$ _key]); };
    _add(_cats, _by, "materials", "misc_local/materials", string_to_asset("spr_ui_journal_almanac_icon_materials"));
    _add(_cats, _by, "seeds", undefined, string_to_asset("spr_ui_item_bagseed_turnip_icon"));
    for (var _i = 0; _i < array_length(_src); _i++) {
        var _c = _src[_i];
        if (_c.key == "materials") { continue; }
        _add(_cats, _by, _c.key, _c[$ "local_key"] ?? "misc_local/" + _c.key, string_to_asset(_c[$ "icon_sprite"] ?? "spr_ui_journal_almanac_icon_" + _c.key));
    }
    _add(_cats, _by, "equipment", "misc_local/equipment", string_to_asset("spr_ui_item_equipment_copper_helmet"));
    _add(_cats, _by, "other", "misc_local/other", string_to_asset("spr_ui_item_wooden_chest"));
    for (var _id = 0; _id < ItemId.LEN; _id++) {
        var _p = ITEM_PROTOTYPES[_id], _k = undefined;
        if (_p == undefined) { continue; }
        if (_kin[$ _p.recipe_key] == undefined) { _kin[$ _p.recipe_key] = []; }
        array_push(_kin[$ _p.recipe_key], _id);
        if (itemchest_never(_id)) { continue; }
        if (_p.tags.contains("material")) { _k = "materials"; }
        else if (matches(_p.use, ItemUse.PlantSeed, ItemUse.PlantSapling, ItemUse.PlantGrass)) { _k = "seeds"; }
        else if (matches(_p.use, ItemUse.UseTool, ItemUse.Attack) || _p.tags.contains("armor")) { _k = "equipment"; }
        for (var _i = 0; _i < array_length(_src) && _k == undefined; _i++) {
            for (var _j = 0; _j < array_length(_src[_i].tags); _j++) { if (_p.tags.contains(_src[_i].tags[_j])) { _k = _src[_i].key; break; } }
        }
        if (_k == undefined) {
            if (_p.use == ItemUse.Consume) { _k = "cooked_dishes"; }
            else if (matches(_p.use, ItemUse.PlaceObject, ItemUse.Blueprint, ItemUse.Wallpaper, ItemUse.Flooring, ItemUse.PlaceTile)) { _k = "furniture"; }
            else { _k = "other"; }
        }
        _of[_id] = _k;
        array_push(_by[$ _k].ids, _id);
    }
    _rt.index = { cats: _cats, of: _of, kin: _kin };
    return _rt.index;
}
// Taliferro's cooking challenges ask for one dish each. You cook that one yourself: it joins the chest
// once the challenge is done.
function itemchest_challenge_open(_id) {
    var _rt = itemchest_rt();
    if (_rt.dishes == undefined) {
        _rt.dishes = {};
        for (var _i = 0; _i < array_length(TALI_CHALLENGES); _i++) {
            var _t = QUESTS.get(TALI_CHALLENGES[_i]).tasks;
            for (var _j = 0, _n = _t.count(); _j < _n; _j++) {
                var _r = _t.get(_j).requirements[Requirement.HasItem];
                if (is_array(_r)) { for (var _k = 0; _k < array_length(_r); _k++) { _rt.dishes[$ string(_r[_k][0])] = TALI_CHALLENGES[_i]; } }
            }
        }
    }
    var _q = _rt.dishes[$ string(_id)];
    return _q != undefined && !QUEST_LOG.completed.contains(_q);
}
function itemchest_has(_id) {
    return itemchest_index().of[_id] != undefined && !itemchest_challenge_open(_id) && (!itemchest_cfg().only_found_items || itemchest_is_found(_id));
}

// ---- found or not ----
// The game notes an item, and all its colours with it, as soon as one is in your bag. The mod keeps its own
// list, fed only by items without the mark, and takes the note back when it came from a copy.
function itemchest_found_list() {
    var _rt = itemchest_rt();
    if (_rt.found == undefined) {
        _rt.found = array_create(ItemId.LEN, false);
        for (var _i = 0; _i < ItemId.LEN; _i++) { _rt.found[_i] = ARI.items_acquired[_i] == true; }
    }
    return _rt.found;
}
function itemchest_is_found(_id) { return itemchest_found_list()[_id]; }
function itemchest_seen(_item) {
    var _rt = itemchest_rt(), _id = _item.item_id, _f = itemchest_found_list();
    if (_f[_id]) { return; }
    if (itemchest_is_copy(_item)) {
        if (!array_contains(_rt.unfound, _id)) { array_push(_rt.unfound, _id); }
        return;
    }
    var _kin = itemchest_index().kin[$ _item.prototype.recipe_key];
    for (var _i = 0; _i < array_length(_kin); _i++) { _f[_kin[_i]] = true; }
}
function itemchest_unnote() {
    var _l = itemchest_rt().unfound, _f = itemchest_found_list();
    for (var _i = array_length(_l) - 1; _i >= 0; _i--) {
        var _id = _l[_i];
        if (_f[_id]) { array_delete(_l, _i, 1); continue; }
        if (!ARI.items_acquired[_id]) { continue; }
        var _kin = itemchest_index().kin[$ ITEM_PROTOTYPES[_id].recipe_key];
        for (var _j = 0; _j < array_length(_kin); _j++) {
            ARI.items_acquired[_kin[_j]] = false;
            if (itemchest_in_almanac(_kin[_j])) { ARI.almanac_items_remaining.insert(string(_kin[_j])); }
        }
    }
}
function itemchest_in_almanac(_id) {
    static _tags = undefined;
    if (_tags == undefined) {
        var _t = [], _src = fiddle_get("ui/menus/sub_menus/almanac/categories");
        for (var _i = 0; _i < array_length(_src); _i++) { _t = array_concat(_t, _src[_i].tags); }
        _tags = _t;
    }
    for (var _i = 0; _i < array_length(_tags); _i++) { if (ITEM_PROTOTYPES[_id].tags.contains(_tags[_i])) { return true; } }
    return false;
}
// A save must never hold a note that came from a copy.
function itemchest_on_saving(_ctx) {
    if (ARI == undefined || ARI.inventory == undefined || STORAGE_NODES == undefined) { return; }
    itemchest_look();
    itemchest_unnote();
}
// The museum's donation window allows one of everything it's missing. Things you haven't found stay in your bag.
function itemchest_museum() {
    var _rt = itemchest_rt(), _m = ANCHOR.get_menu(Menu.Storage);
    if (_m == undefined) { _rt.museum = undefined; return; }
    if (_rt.museum == _m || _m[$ "left"] == undefined) { return; }
    _rt.museum = _m;
    var _max = _m.left.maximum_item_counts, _f = itemchest_found_list();
    for (var _i = 0; _i < ItemId.LEN; _i++) { if (_max[_i] != (MUSEUM_DATA.museum_items[_i] && !MUSEUM_PROGRESS[_i] ? 1 : 0)) { return; } }
    for (var _i = 0; _i < ItemId.LEN; _i++) { if (!_f[_i]) { _max[_i] = 0; } }
}
function itemchest_museum_wants(_id) { return MUSEUM_DATA.museum_items[_id] && !MUSEUM_PROGRESS[_id] && !itemchest_is_found(_id); }
// What you can take from a category, by name.
function itemchest_open_ids(_cat) {
    var _o = [];
    for (var _i = 0; _i < array_length(_cat.ids); _i++) { if (itemchest_has(_cat.ids[_i])) { array_push(_o, _cat.ids[_i]); } }
    return _o;
}
function itemchest_sorted(_ids) {
    var _l = [];
    for (var _i = 0; _i < array_length(_ids); _i++) { array_push(_l, { id: _ids[_i], name: local_get(ITEM_PROTOTYPES[_ids[_i]].name_key) }); }
    array_sort(_l, function(_a, _b) { var _c = string_alphanumeric_comparison(_a.name, _b.name); return _c != 0 ? _c : _a.id - _b.id; });
    var _o = [];
    for (var _i = 0; _i < array_length(_l); _i++) { array_push(_o, _l[_i].id); }
    return _o;
}
function itemchest_find(_text) {
    var _o = [], _cats = itemchest_index().cats, _t = string_lower(_text);
    for (var _i = 0; _i < array_length(_cats); _i++) {
        var _l = itemchest_open_ids(_cats[_i]);
        for (var _j = 0; _j < array_length(_l); _j++) { if (string_pos(_t, string_lower(local_get(ITEM_PROTOTYPES[_l[_j]].name_key))) > 0) { array_push(_o, _l[_j]); } }
    }
    return _o;
}

// ---- copies ----
function itemchest_worth_nothing() { return 0; }
function itemchest_is_copy(_item) { return _item != undefined && _item.gold_to_gain == ITEMCHEST_MARK; }
// The mark is saved, this isn't: no price.
function itemchest_dress(_item) {
    _item.bin_value = itemchest_worth_nothing;
    return _item;
}
// An essence stone from the chest gives its essence, but that isn't essence you've earned: the total for the
// achievement stays where it was. The game asks here right before it adds the amount to both.
function itemchest_essence(_n, _ctx) {
    if (!(_n > 0) || !instance_exists(obj_ari) || obj_ari.fsm.current_state_id() != PlayerState.HoldToUse) { return undefined; }
    var _s = obj_ari.fsm.state, _item = _s[$ "live_item"];
    if (_item == undefined || _item.prototype.use != ItemUse.CrackEssenceStone || !itemchest_is_copy(_item)) { return undefined; }
    // not the essence you happen to pick up while you hold the stone
    if (_s[$ "did_action"] != false || _s[$ "internal_state"] != HoldToUseStatus.Animate || _n != itemchest_stone_worth(_item)) { return undefined; }
    TALLIES.gross_essence -= _n;
    GAME_STATS.gross_essence -= _n;
    return undefined;
}
function itemchest_stone_worth(_item) {
    var _l = _item.prototype.recipe.components;
    for (var _i = 0, _n = _l.count(); _i < _n; _i++) { if (_l.get(_i).type == RecipeComponentType.Essence) { return _l.get(_i).count; } }
    return 0;
}
function itemchest_make(_id) {
    var _item = new LiveItem(_id);
    _item.gold_to_gain = ITEMCHEST_MARK;
    return itemchest_dress(_item);
}
// Hands over up to _n, never more than one stack and never more than fits. Returns how many.
function itemchest_take(_id, _n) {
    if (!itemchest_has(_id)) { return 0; }
    itemchest_look();                                                // your own finds come first
    var _item = itemchest_make(_id), _left = min(_n, _item.prototype.max_stack, ARI.inventory.room_for_item(_item)), _got = 0;
    while (_left > 0) {
        // slot by slot, so two slots never share one item
        var _slot = ARI.inventory.slot_for_item(_item), _part = _slot == undefined ? _left : min(_left, max(1, _slot.room_for_item(_item)));
        ARI.give_item(_item, _part, true, false, false);
        _left -= _part;
        _got += _part;
        _item = itemchest_make(_id);
    }
    if (_got > 0) { TANGO.play("SoundEffects/Inventory/ItemPickup"); }
    return _got;
}
// Your bag, and the Extra Bag mod's when it's there.
function itemchest_bags() {
    var _o = [ARI.inventory], _x = global[$ "__extrabag"];
    if (_x != undefined && _x[$ "bag"] != undefined) { array_push(_o, _x.bag); }
    return _o;
}
function itemchest_put_back() {
    var _b = itemchest_bags();
    for (var _i = 0; _i < array_length(_b); _i++) {
        for (var _j = 0, _c = _b[_i].size(); _j < _c; _j++) { var _s = _b[_i].slot(_j); if (_s.count > 0 && itemchest_is_copy(_s.item)) { _s.remove(_s.count); } }
    }
    TANGO.play("SoundEffects/Inventory/ItemPickup");
}
function itemchest_dress_all(_inv) {
    for (var _i = 0, _n = _inv.size(); _i < _n; _i++) { var _s = _inv.slot(_i); if (itemchest_is_copy(_s.item)) { itemchest_dress(_s.item); } }
}

// What changed in your bags: finds are noted, copies get their rules back.
function itemchest_look() {
    var _rt = itemchest_rt(), _b = itemchest_bags(), _same = _rt.watched != undefined && array_length(_rt.watched) == array_length(_b);
    for (var _i = 0; _i < array_length(_b) && _same; _i++) { _same = _rt.watched[_i] == _b[_i]; }
    if (!_same) {
        _rt.watched = _b;
        _rt.watch = [];
        for (var _i = 0; _i < array_length(_b); _i++) {
            array_push(_rt.watch, new InventorySubscriber(_b[_i]));
            for (var _j = 0, _n = _b[_i].size(); _j < _n; _j++) { itemchest_look_at(_b[_i].slot(_j)); }
        }
    }
    for (var _i = 0; _i < array_length(_rt.watch); _i++) {
        var _up = _rt.watch[_i].pull();
        for (var _j = 0, _n = _up.count(); _j < _n; _j++) { itemchest_look_at(_up.get(_j)); }
    }
}
function itemchest_look_at(_slot) {
    if (_slot.item == undefined || _slot.count <= 0) { return; }
    itemchest_seen(_slot.item);
    if (itemchest_is_copy(_slot.item)) { itemchest_dress(_slot.item); }
}

// ---- every frame ----
function itemchest_tick() {
    var _rt = itemchest_rt();
    if (!_rt.hotkeys) {
        _rt.hotkeys = true;
        var _b = mmapi_hotkey_binding_from_name(itemchest_cfg().chest_key);
        if (_b != undefined) { mmapi_hotkey_register_binding(_b, itemchest_key); }
    }
    if (!instance_exists(Game) || ARI == undefined || ARI.inventory == undefined) { return; }
    itemchest_look();
    itemchest_unnote();
    itemchest_museum();
    // Bedtime: the game empties the shipping bins a few seconds after this is set.
    if ((ARI.end_of_day_status != undefined || ANCHOR.get_menu(Menu.Eod) != undefined) && STORAGE_NODES != undefined) {
        var _bins = shipping_bins();
        for (var _i = 0, _n = _bins.count(); _i < _n; _i++) { itemchest_dress_all(_bins.get(_i).inventory); }
    }
    if (itemchest_in_world()) { itemchest_button_step(); }
}

// ---- opening and closing ----
function itemchest_in_world() { return instance_exists(Game) && instance_exists(obj_ari) && is_world_room(room()) && ARI != undefined; }
function itemchest_key() {
    if (!itemchest_in_world()) { return; }
    var _b = itemchest_rt().book;
    if (_b != undefined && !_b.close_requested && ANCHOR.open_menus.contains(_b)) { if (!ANCHOR.popup_is_open()) { _b.close(); } return; }
    itemchest_open();
}
function itemchest_open() {
    if (!itemchest_in_world() || game_paused() || MIST.is_running() || ANCHOR.text_input_node != undefined || ARI.end_of_day_status != undefined
        || TAXI.is_traveling() || obj_ari.fsm.current_state_id() == PlayerState.Dummy || !obj_ari.is_in_normal_state()) { return; }
    obj_ari.set_idle_simple();
    var _page = new itemchest_page();
    itemchest_rt().book = spawn_baby_journal(_page);
    _page.setup();
}
