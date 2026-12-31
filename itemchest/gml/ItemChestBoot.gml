// Mistria Item Chest - boot. Only declarations and registrations run here; the game is still loading.

#macro ITEMCHEST_VERSION "0.2.1"
#macro ITEMCHEST_NAME "itemchest"
// How a copy from the chest is recognised, see ItemChestCore.
#macro ITEMCHEST_MARK -1

function itemchest_register_callbacks() {
    var _rt = itemchest_rt();
    if (_rt.registered) { return; }
    _rt.registered = true;
    mmapi_on("save.game_saving", itemchest_on_saving);
    mmapi_on("save.game_loaded", itemchest_reset);
    mmapi_on("game.title_entered", itemchest_reset);
    mmapi_filter("player.essence_delta", itemchest_essence);
    mmapi_register(itemchest_tick);
}

mmapi_mod_declare(ITEMCHEST_NAME, ITEMCHEST_VERSION);
itemchest_register_callbacks();
