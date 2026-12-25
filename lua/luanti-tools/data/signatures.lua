-- Types of the Lua API. Names, docs and which version has what come from
-- lua_api.md; the types in here are what it does not say in a readable way.
--
-- One function per line: `name(param: type, optional?: type): returns`. Several
-- lines with one name are overloads. Capitalised types that are not classes of
-- the engine get the prefix `luanti.` (see types.lua).
return [==[
core.get_color_escape_sequence(color: string): string
core.colorize(color: string, message: string|number): string
core.get_background_escape_sequence(color: string): string
core.strip_foreground_colors(str: string): string
core.strip_background_colors(str: string): string
core.strip_colors(str: string): string
core.strip_escapes(str: string): string
core.wrap_text(str: string, limit: integer, as_table?: false): string
core.wrap_text(str: string, limit: integer, as_table: true): string[]
core.pos_to_string(pos: Pos, decimal_places?: integer): string
core.string_to_pos(string: string): vector?
core.string_to_area(string: string, relative_to?: Pos): vector?, vector?
core.is_yes(arg: any): boolean
core.is_nan(arg: number): boolean
core.get_us_time(): integer
core.pointed_thing_to_face_pos(placer: ObjectRef, pointed_thing: PointedThing): vector
core.get_tool_wear_after_use(uses: integer, initial_wear?: integer): integer
core.get_dig_params(groups: table<string, integer>, tool_capabilities: ToolCapabilities, wear?: integer): {diggable: boolean, time: number, wear: integer}
core.get_hit_params(groups: table<string, integer>, tool_capabilities: ToolCapabilities, time_from_last_punch?: number, wear?: integer): {hp: integer, wear: integer}
core.get_translator(textdomain?: string): (fun(str: string, ...: string|number): string), (fun(str: string, str_plural: string, n: integer, ...: string|number): string)
core.translate(textdomain: string, str: string, ...: string|number): string
core.translate_n(textdomain: string, str: string, str_plural: string, n: integer, ...: string|number): string
core.get_translated_string(lang_code: string, string: string): string
core.get_current_modname(): string
core.get_modpath(modname: string): string?
core.get_modnames(load_order?: boolean): string[]
core.get_game_info(): {id: string, title: string, author: string, path: string}
core.get_worldpath(): string
core.get_mod_data_path(): string
core.is_singleplayer(): boolean
core.has_feature(arg: string|table<string, boolean>): boolean, table<string, boolean>
core.get_player_information(player_name: string): PlayerInformation?
core.get_player_window_information(player_name: string): PlayerWindowInformation?
core.path_exists(path: string): boolean
core.mkdir(path: string): boolean
core.rmdir(path: string, recursive?: boolean): boolean
core.cpdir(source: string, destination: string): boolean
core.mvdir(source: string, destination: string): boolean
core.get_dir_list(path: string, is_dir?: boolean): string[]
core.safe_file_write(path: string, content: string): boolean
core.get_version(): {project: string, string: string, proto_min: integer, proto_max: integer, hash?: string, is_dev: boolean}
core.sha1(data: string, raw?: boolean): string
core.sha256(data: string, raw?: boolean): string
core.colorspec_to_colorstring(colorspec: ColorSpec): string?
core.colorspec_to_bytes(colorspec: ColorSpec): string?
core.colorspec_to_table(colorspec: ColorSpec): {r: integer, g: integer, b: integer, a: integer}?
core.time_to_day_night_ratio(time_of_day: number): number
core.encode_png(width: integer, height: integer, data: ColorSpec[]|string, compression?: integer): string
core.urlencode(str: string): string
core.debug(...: any)
core.log(level: LogLevel, text: string)
core.log(text: string)
core.register_node(name: string, nodedef: NodeDef)
core.register_craftitem(name: string, itemdef: ItemDef)
core.register_tool(name: string, tooldef: ItemDef)
core.override_item(name: string, redefinition: NodeDef, del_fields?: string[])
core.unregister_item(name: string)
core.register_entity(name: string, entity_definition: EntityDef)
core.register_abm(abm_definition: ABMDef)
core.register_lbm(lbm_definition: LBMDef)
core.register_alias(alias: string, original_name: string)
core.register_alias_force(alias: string, original_name: string)
core.register_ore(ore_definition: OreDef): integer?
core.register_biome(biome_definition: BiomeDef): integer?
core.unregister_biome(name: string)
core.register_decoration(decoration_definition: DecorationDef): integer?
core.register_schematic(schematic_definition: Schematic): integer?
core.clear_registered_biomes()
core.clear_registered_decorations()
core.clear_registered_ores()
core.clear_registered_schematics()
core.register_craft(recipe: CraftRecipe)
core.clear_craft(recipe: CraftRecipe): boolean
core.register_chatcommand(cmd: string, chatcommand_definition: ChatCommandDef)
core.override_chatcommand(name: string, redefinition: ChatCommandDef)
core.unregister_chatcommand(name: string)
core.register_privilege(name: string, definition: PrivilegeDef|string)
core.register_authentication_handler(handler: AuthHandler)
core.register_globalstep(func: fun(dtime: number))
core.register_on_mods_loaded(func: fun())
core.register_on_shutdown(func: fun())
core.register_on_placenode(func: fun(pos: vector, newnode: Node, placer?: ObjectRef, oldnode: Node, itemstack: ItemStack, pointed_thing: PointedThing): boolean?)
core.register_on_dignode(func: fun(pos: vector, oldnode: Node, digger?: ObjectRef))
core.register_on_punchnode(func: fun(pos: vector, node: Node, puncher?: ObjectRef, pointed_thing: PointedThing))
core.register_on_generated(func: fun(minp: vector, maxp: vector, blockseed: integer))
core.register_on_newplayer(func: fun(player: ObjectRef))
core.register_on_punchplayer(func: fun(player: ObjectRef, hitter?: ObjectRef, time_from_last_punch?: number, tool_capabilities?: ToolCapabilities, dir?: vector, damage: number): boolean?)
core.register_on_rightclickplayer(func: fun(player: ObjectRef, clicker: ObjectRef))
core.register_on_player_hpchange(func: (fun(player: ObjectRef, hp_change: integer, reason: PlayerHPChangeReason): integer?, boolean?), modifier?: boolean)
core.register_on_dieplayer(func: fun(player: ObjectRef, reason: PlayerHPChangeReason))
core.register_on_respawnplayer(func: fun(player: ObjectRef): boolean?)
core.register_on_prejoinplayer(func: fun(name: string, ip: string): string?)
core.register_on_joinplayer(func: fun(player: ObjectRef, last_login?: integer))
core.register_on_leaveplayer(func: fun(player: ObjectRef, timed_out: boolean))
core.register_on_authplayer(func: fun(name: string, ip: string, is_success: boolean))
core.register_on_auth_fail(func: fun(name: string, ip: string))
core.register_on_cheat(func: fun(player: ObjectRef, cheat: {type: string}))
core.register_on_chat_message(func: fun(name: string, message: string): boolean?)
core.register_on_chatcommand(func: fun(name: string, command: string, params: string): boolean?)
core.register_on_player_receive_fields(func: fun(player: ObjectRef, formname: string, fields: table<string, string>): boolean?)
core.register_on_craft(func: fun(itemstack: ItemStack, player: ObjectRef, old_craft_grid: ItemStack[], craft_inv: InvRef): ItemStack?)
core.register_craft_predict(func: fun(itemstack: ItemStack, player: ObjectRef, old_craft_grid: ItemStack[], craft_inv: InvRef): ItemStack?)
core.register_allow_player_inventory_action(func: fun(player: ObjectRef, action: InventoryAction, inventory: InvRef, inventory_info: InventoryInfo): integer?)
core.register_on_player_inventory_action(func: fun(player: ObjectRef, action: InventoryAction, inventory: InvRef, inventory_info: InventoryInfo))
core.register_on_protection_violation(func: fun(pos: vector, name: string))
core.register_on_item_eat(func: fun(hp_change: integer, replace_with_item?: ItemStackLike, itemstack: ItemStack, user: ObjectRef, pointed_thing: PointedThing): ItemStack?)
core.register_on_item_pickup(func: fun(itemstack: ItemStack, picker: ObjectRef, pointed_thing: PointedThing, time_from_last_punch?: number, ...: any): ItemStack?)
core.register_on_priv_grant(func: fun(name: string, granter?: string, priv: string): boolean?)
core.register_on_priv_revoke(func: fun(name: string, revoker?: string, priv: string): boolean?)
core.register_can_bypass_userlimit(func: fun(name: string, ip: string): boolean?)
core.register_on_modchannel_message(func: fun(channel_name: string, sender: string, message: string))
core.register_on_liquid_transformed(func: fun(pos_list: vector[], node_list: Node[]))
core.register_on_mapblocks_changed(func: fun(modified_blocks: table<integer, true>, modified_block_count: integer))
core.setting_get_pos(name: string): vector?
core.string_to_privs(str: string, delim?: string): table<string, true>
core.privs_to_string(privs: table<string, boolean>, delim?: string): string
core.get_player_privs(name: string): table<string, true>
core.check_player_privs(player_or_name: ObjectRef|string, ...: string|table<string, boolean>): boolean, string[]
core.check_password_entry(name: string, entry: string, password: string): boolean
core.get_password_hash(name: string, password: string): string
core.get_player_ip(name: string): string?
core.get_auth_handler(): AuthHandler
core.notify_authentication_modified(name?: string)
core.set_player_password(name: string, password_hash: string)
core.set_player_privs(name: string, privs: table<string, boolean>)
core.change_player_privs(name: string, changes: table<string, boolean>)
core.auth_reload(): boolean
core.chat_send_all(text: string)
core.chat_send_player(name: string, text: string)
core.format_chat_message(name: string, message: string): string
core.set_node(pos: Pos, node: Node)
core.add_node(pos: Pos, node: Node)
core.bulk_set_node(positions: Pos[], node: Node)
core.swap_node(pos: Pos, node: Node)
core.bulk_swap_node(positions: Pos[], node: Node)
core.remove_node(pos: Pos)
core.get_node(pos: Pos): MapNode
core.get_node_or_nil(pos: Pos): MapNode?
core.get_node_raw(x: integer, y: integer, z: integer): integer, integer, integer, boolean
core.get_node_light(pos: Pos, timeofday?: number): integer?
core.get_natural_light(pos: Pos, timeofday?: number): integer?
core.get_artificial_light(param1: integer): integer
core.place_node(pos: Pos, node: Node, placer?: ObjectRef)
core.dig_node(pos: Pos, digger?: ObjectRef): boolean
core.punch_node(pos: Pos, puncher?: ObjectRef)
core.spawn_falling_node(pos: Pos): boolean, ObjectRef?
core.find_nodes_with_meta(pos1: Pos, pos2: Pos): vector[]
core.get_meta(pos: Pos): NodeMetaRef
core.get_node_timer(pos: Pos): NodeTimerRef
core.add_entity(pos: Pos, name: string, staticdata?: string): ObjectRef?
core.add_item(pos: Pos, item: ItemStackLike): ObjectRef?
core.get_player_by_name(name: string): ObjectRef?
core.get_objects_inside_radius(center: Pos, radius: number): ObjectRef[]
core.objects_inside_radius(center: Pos, radius: number): fun(): ObjectRef?
core.get_objects_in_area(min_pos: Pos, max_pos: Pos): ObjectRef[]
core.objects_in_area(min_pos: Pos, max_pos: Pos): fun(): ObjectRef?
core.set_timeofday(val: number)
core.get_timeofday(): number
core.get_gametime(): integer
core.get_day_count(): integer
core.find_node_near(pos: Pos, radius: number, nodenames: string|string[], search_center?: boolean): vector?
core.find_nodes_in_area(pos1: Pos, pos2: Pos, nodenames: string|string[], grouped?: false): vector[], table<string, integer>
core.find_nodes_in_area(pos1: Pos, pos2: Pos, nodenames: string|string[], grouped: true): table<string, vector[]>
core.find_nodes_in_area_under_air(pos1: Pos, pos2: Pos, nodenames: string|string[]): vector[]
core.get_value_noise(noiseparams: NoiseParams): ValueNoise
core.get_perlin(noiseparams: NoiseParams): ValueNoise
core.get_value_noise_map(noiseparams: NoiseParams, size: Pos|{x: integer, y: integer}): ValueNoiseMap
core.get_perlin_map(noiseparams: NoiseParams, size: Pos|{x: integer, y: integer}): ValueNoiseMap
core.get_voxel_manip(pos1?: Pos, pos2?: Pos): VoxelManip
core.set_gen_notify(flags: string|table<string, boolean>, deco_ids?: integer[], custom_ids?: string[])
core.get_gen_notify(): string, integer[], string[]
core.get_decoration_id(decoration_name: string): integer?
core.get_mapgen_object(objectname: "voxelmanip"): VoxelManip, vector, vector
core.get_mapgen_object(objectname: "heightmap"|"biomemap"|"heatmap"|"humiditymap"): number[]
core.get_mapgen_object(objectname: "gennotify"): table<string, any>
core.get_heat(pos: Pos): number?
core.get_humidity(pos: Pos): number?
core.get_biome_data(pos: Pos): {biome: integer, heat: number, humidity: number}?
core.get_biome_id(biome_name: string): integer?
core.get_biome_name(biome_id: integer): string?
core.get_mapgen_params(): MapgenParams
core.set_mapgen_params(params: MapgenParams)
core.get_mapgen_edges(mapgen_limit?: integer, chunksize?: integer): vector, vector
core.get_mapgen_chunksize(): vector
core.get_mapgen_setting(name: string): string?
core.get_mapgen_setting_noiseparams(name: string): NoiseParams?
core.set_mapgen_setting(name: string, value: string, override_meta?: boolean)
core.set_mapgen_setting_noiseparams(name: string, value: NoiseParams, override_meta?: boolean)
core.set_noiseparams(name: string, noiseparams: NoiseParams, set_default?: boolean)
core.get_noiseparams(name: string): NoiseParams?
core.generate_ores(vm: VoxelManip, pos1?: Pos, pos2?: Pos)
core.generate_decorations(vm: VoxelManip, pos1?: Pos, pos2?: Pos, use_mapgen_biomes?: boolean)
core.clear_objects(options?: {mode: "full"|"quick"})
core.load_area(pos1: Pos, pos2?: Pos)
core.emerge_area(pos1: Pos, pos2: Pos, callback?: fun(blockpos: vector, action: integer, calls_remaining: integer, param: any), param?: any)
core.delete_area(pos1: Pos, pos2: Pos)
core.line_of_sight(pos1: Pos, pos2: Pos): boolean, vector?
core.raycast(pos1: Pos, pos2: Pos, objects?: boolean, liquids?: boolean, pointabilities?: Pointabilities): Raycast
core.find_path(pos1: Pos, pos2: Pos, searchdistance: integer, max_jump: integer, max_drop: integer, algorithm?: "A*_noprefetch"|"A*"|"Dijkstra"): vector[]?
core.spawn_tree(pos: Pos, treedef: TreeDef)
core.spawn_tree_on_vmanip(vmanip: VoxelManip, pos: Pos, treedef: TreeDef)
core.transforming_liquid_add(pos: Pos)
core.get_node_max_level(pos: Pos): integer
core.get_node_level(pos: Pos): integer
core.set_node_level(pos: Pos, level?: integer): integer
core.add_node_level(pos: Pos, level?: integer): integer
core.get_node_boxes(box_type: "node_box"|"collision_box"|"selection_box", pos: Pos, node?: Node): number[][]
core.fix_light(pos1: Pos, pos2: Pos): boolean
core.check_single_for_falling(pos: Pos): boolean
core.check_for_falling(pos: Pos)
core.get_spawn_level(x: integer, z: integer): integer?
core.mod_channel_join(channel_name: string): ModChannel
core.get_inventory(location: InventoryLocation): InvRef?
core.create_detached_inventory(name: string, callbacks: DetachedInventoryCallbacks, player_name?: string): InvRef
core.remove_detached_inventory(name: string): boolean
core.do_item_eat(hp_change: integer, replace_with_item: ItemStackLike?, itemstack: ItemStack, user: ObjectRef, pointed_thing: PointedThing): ItemStack?
core.show_formspec(playername: string, formname: string, formspec: string)
core.close_formspec(playername: string, formname: string)
core.formspec_escape(string: string): string
core.hypertext_escape(string: string): string
core.explode_table_event(string: string): {type: "INV"|"CHG"|"DCL", row: integer, column: integer}
core.explode_textlist_event(string: string): {type: "INV"|"CHG"|"DCL", index: integer}
core.explode_scrollbar_event(string: string): {type: "INV"|"CHG"|"VAL", value: integer}
core.show_death_screen(player: ObjectRef, reason?: PlayerHPChangeReason)
core.inventorycube(img1: string, img2?: string, img3?: string): string
core.get_pointed_thing_position(pointed_thing: PointedThing, above?: boolean): vector?
core.dir_to_facedir(dir: Pos, is6d?: boolean): integer
core.facedir_to_dir(facedir: integer): vector
core.dir_to_fourdir(dir: Pos): integer
core.fourdir_to_dir(fourdir: integer): vector
core.dir_to_wallmounted(dir: Pos): integer
core.wallmounted_to_dir(wallmounted: integer): vector
core.dir_to_yaw(dir: Pos): number
core.yaw_to_dir(yaw: number): vector
core.is_colored_paramtype(ptype: ParamType2): boolean
core.strip_param2_color(param2: integer, paramtype2: ParamType2): integer?
core.get_node_drops(node: string|Node, toolname?: string, tool?: ItemStack, digger?: ObjectRef, pos?: Pos): string[]
core.get_craft_result(input: CraftInput): {item: ItemStack, time: number, replacements: ItemStack[]}, CraftInput
core.get_craft_recipe(output: string): CraftOutput
core.get_all_craft_recipes(output: string): CraftOutput[]?
core.handle_node_drops(pos: Pos, drops: ItemStackLike[], digger?: ObjectRef)
core.itemstring_with_palette(item: ItemStackLike, palette_index: integer): string
core.itemstring_with_color(item: ItemStackLike, colorstring: string): string
core.rollback_get_node_actions(pos: Pos, range: integer, seconds: integer, limit: integer): {actor: string, pos: vector, time: integer, oldnode: string, newnode: string}[]
core.rollback_revert_actions_by(actor: string, seconds: integer): boolean, string[]
core.item_place_node(itemstack: ItemStack, placer?: ObjectRef, pointed_thing: PointedThing, param2?: integer, prevent_after_place?: boolean): ItemStack, vector?
core.item_place_object(itemstack: ItemStack, placer?: ObjectRef, pointed_thing: PointedThing): ItemStack
core.item_place(itemstack: ItemStack, placer?: ObjectRef, pointed_thing: PointedThing, param2?: integer): ItemStack, vector?
core.item_pickup(itemstack: ItemStack, picker: ObjectRef, pointed_thing: PointedThing, time_from_last_punch?: number, ...: any): ItemStack
core.item_secondary_use(itemstack: ItemStack, user?: ObjectRef): ItemStack?
core.item_drop(itemstack: ItemStack, dropper?: ObjectRef, pos: Pos): ItemStack, ObjectRef?
core.item_eat(hp_change: integer, replace_with_item?: ItemStackLike): fun(itemstack: ItemStack, user: ObjectRef, pointed_thing: PointedThing): ItemStack?
core.node_punch(pos: Pos, node: Node, puncher?: ObjectRef, pointed_thing?: PointedThing, ...: any)
core.node_dig(pos: Pos, node: Node, digger?: ObjectRef): boolean
core.sound_play(spec: SoundSpec, parameters?: SoundParameters, ephemeral?: boolean): integer?
core.sound_stop(handle: integer)
core.sound_fade(handle: integer, step: number, gain: number)
core.after(time: number, func: fun(...: any), ...: any): AfterJob
core.handle_async(func: fun(...: any): any, callback: fun(...: any), ...: any): AsyncJob
core.register_async_dofile(path: string)
core.register_mapgen_script(path: string)
core.save_gen_notify(id: string, data: any): boolean
core.request_shutdown(message?: string, reconnect?: boolean, delay?: number)
core.cancel_shutdown_requests()
core.get_server_status(name: string, joined: boolean): string?
core.get_server_uptime(): number
core.get_server_max_lag(): number?
core.remove_player(name: string): integer
core.remove_player_auth(name: string): boolean
core.dynamic_add_media(options: DynamicMedia|string, callback?: fun(name: string)): boolean
core.ipc_get(key: string): any
core.ipc_set(key: string, value: any)
core.ipc_cas(key: string, old_value: any, new_value: any): boolean
core.ipc_poll(key: string, timeout: integer): boolean
core.get_ban_list(): string
core.get_ban_description(ip_or_name: string): string
core.ban_player(name: string): boolean
core.unban_player_or_ip(ip_or_name: string)
core.kick_player(name: string, reason?: string, reconnect?: boolean): boolean
core.disconnect_player(name: string, reason?: string, reconnect?: boolean): boolean
core.add_particle(particle_definition: ParticleDef)
core.add_particlespawner(particlespawner_definition: ParticleSpawnerDef): integer
core.delete_particlespawner(id: integer, playername?: string)
core.create_schematic(p1: Pos, p2: Pos, probability_list: {pos: Pos, prob: integer}[]?, filename: string, slice_prob_list?: {ypos: integer, prob: integer}[]): boolean?
core.place_schematic(pos: Pos, schematic: SchematicSpec, rotation?: SchematicRotation, replacements?: table<string, string>, force_placement?: boolean, flags?: string|table<string, boolean>): boolean?
core.place_schematic_on_vmanip(vmanip: VoxelManip, pos: Pos, schematic: SchematicSpec, rotation?: SchematicRotation, replacements?: table<string, string>, force_placement?: boolean, flags?: string|table<string, boolean>): boolean
core.serialize_schematic(schematic: SchematicSpec, format: "mts"|"lua", options?: {lua_use_comments?: boolean, lua_num_indent_spaces?: integer}): string?
core.read_schematic(schematic: SchematicSpec, options?: {write_yslice_prob?: "none"|"low"|"all"}): Schematic?
core.request_http_api(): HTTPApiTable?
core.get_mod_storage(): StorageRef
core.get_connected_players(): ObjectRef[]
core.is_player(obj: any): boolean
core.player_exists(name: string): boolean
core.is_valid_player_name(name: string): boolean
core.hud_replace_builtin(name: "breath"|"health"|"minimap"|"hotbar", hud_definition: HudDef): boolean
core.parse_relative_number(arg: string, relative_to: number): number?
core.send_join_message(player_name: string)
core.send_leave_message(player_name: string, timed_out: boolean)
core.hash_node_position(pos: Pos): integer
core.get_position_from_hash(hash: integer): vector
core.get_item_group(name: string, group: string): integer
core.get_node_group(name: string, group: string): integer
core.raillike_group(name: string): integer
core.get_content_id(name: string): integer
core.get_name_from_content_id(content_id: integer): string
core.parse_json(string: string, nullvalue?: any, return_error?: boolean): any, string?
core.write_json(data: any, styled?: boolean): string?, string?
core.serialize(table: any): string
core.deserialize(string: string, safe?: boolean): any, string?
core.compress(data: string, method?: CompressMethod, ...: integer): string
core.decompress(compressed_data: string, method?: CompressMethod, ...: any): string
core.rgba(red: integer, green: integer, blue: integer, alpha?: integer): string
core.encode_base64(string: string): string
core.decode_base64(string: string): string?
core.is_protected(pos: Pos, name: string): boolean
core.record_protection_violation(pos: Pos, name: string)
core.is_creative_enabled(name: string): boolean
core.is_area_protected(pos1: Pos, pos2: Pos, player_name: string, interval?: integer): vector|false
core.rotate_and_place(itemstack: ItemStack, placer: ObjectRef, pointed_thing: PointedThing, infinitestacks?: boolean, orient_flags?: table<string, boolean>, prevent_after_place?: boolean): ItemStack
core.rotate_node(itemstack: ItemStack, placer: ObjectRef, pointed_thing: PointedThing): ItemStack
core.calculate_knockback(player: ObjectRef, hitter: ObjectRef, time_from_last_punch: number, tool_capabilities: ToolCapabilities, dir: vector, distance: number, damage: number): number
core.forceload_block(pos: Pos, transient?: boolean, limit?: integer): boolean
core.forceload_free_block(pos: Pos, transient?: boolean)
core.get_loaded_blocks(): vector[]
core.get_loadable_blocks(): vector[]
core.get_active_blocks(): vector[]
core.compare_block_status(pos: Pos, condition: "unknown"|"emerging"|"loaded"|"active"): boolean?
core.request_insecure_environment(): table?
core.global_exists(name: string): boolean
core.register_portable_metatable(name: string, mt: table)
dump(value: any, indent?: string): string
dump2(obj: any, name?: string, dumped?: table): string
math.hypot(x: number, y: number): number
math.sign(x: number, tolerance?: number): -1|0|1
math.factorial(x: integer): number
math.round(x: number): integer
math.isfinite(x: number): boolean
string.split(str: string, separator?: string, include_empty?: boolean, max_splits?: integer, sep_is_pattern?: boolean): string[]
string.trim(str: string): string
table.copy<T>(table: T): T
table.copy_with_metatables<T>(table: T): T
table.indexof(list: any[], val: any): integer
table.keyof(table: table, val: any): any
table.insert_all<T>(table: T, other_table: any[]): T
table.key_value_swap(t: table): table
table.shuffle(table: any[], from?: integer, to?: integer, random_func?: fun(m: integer, n: integer): integer)
vector.new(x: number, y: number, z: number): vector
vector.new(v?: Pos): vector
vector.copy(v: Pos): vector
vector.zero(): vector
vector.random_direction(): vector
vector.from_string(s: string, init?: integer): vector?, integer?
vector.to_string(v: Pos): string
vector.direction(p1: Pos, p2: Pos): vector
vector.distance(p1: Pos, p2: Pos): number
vector.length(v: Pos): number
vector.normalize(v: Pos): vector
vector.floor(v: Pos): vector
vector.ceil(v: Pos): vector
vector.round(v: Pos): vector
vector.sign(v: Pos, tolerance?: number): vector
vector.abs(v: Pos): vector
vector.apply(v: Pos, func: (fun(n: number, ...: any): number), ...: any): vector
vector.combine(v: Pos, w: Pos, func: fun(a: number, b: number): number): vector
vector.equals(v1: Pos, v2: Pos): boolean
vector.unpack(v: Pos): number, number, number
vector.sort(v1: Pos, v2: Pos): vector, vector
vector.angle(v1: Pos, v2: Pos): number
vector.dot(v1: Pos, v2: Pos): number
vector.cross(v1: Pos, v2: Pos): vector
vector.offset(v: Pos, x: number, y: number, z: number): vector
vector.check(v: any): boolean
vector.in_area(pos: Pos, min: Pos, max: Pos): boolean
vector.random_in_area(min: Pos, max: Pos): vector
vector.add(v: Pos, x: Pos|number): vector
vector.subtract(v: Pos, x: Pos|number): vector
vector.multiply(v: Pos, s: number|Pos): vector
vector.divide(v: Pos, s: number|Pos): vector
vector.rotate(v: Pos, r: Pos): vector
vector.rotate_around_axis(v1: Pos, v2: Pos, a: number): vector
vector.dir_to_rotation(direction: Pos, up?: Pos): vector
vector2.new(x: number, y: number): vector2
vector2.unpack(v: Pos2): number, number
vector2.from_angle(angle: number): vector2
vector2.to_angle(v: Pos2): number
vector2.sort(v1: Pos2, v2: Pos2): vector2, vector2
vector2.angle(v1: Pos2, v2: Pos2): number
vector2.rotate(v: Pos2, angle: number): vector2
vector2.offset(v: Pos2, x: number, y: number): vector2
Rotation.identity(): Rotation
Rotation.quaternion(x: number, y: number, z: number, w: number): Rotation
Rotation.axis_angle(axis: Pos, angle: number): Rotation
Rotation.euler_xyz(pitch: number, yaw: number, roll: number): Rotation
Rotation.euler_zxy(pitch: number, yaw: number, roll: number): Rotation
Rotation.maps_to(dir_from: Pos, dir_to: Pos): Rotation
Rotation.compose(...: Rotation): Rotation
Matrix4.new(...: number): Matrix4
Matrix4.identity(): Matrix4
Matrix4.full(number: number): Matrix4
Matrix4.translation(vec: Pos): Matrix4
Matrix4.rotation(rot: Rotation): Matrix4
Matrix4.scale(s: number|Pos): Matrix4
Matrix4.trs(t?: Pos, r?: Rotation, s?: number|Pos): Matrix4
Matrix4.reflection(normal: Pos): Matrix4
Matrix4.compose(...: Matrix4): Matrix4
AreaStore:get_area(id: integer, include_corners?: boolean, include_data?: boolean): StoredArea|true|nil
AreaStore:get_areas_for_pos(pos: Pos, include_corners?: boolean, include_data?: boolean): table<integer, StoredArea|true>?
AreaStore:get_areas_in_area(corner1: Pos, corner2: Pos, accept_overlap?: boolean, include_corners?: boolean, include_data?: boolean): table<integer, StoredArea|true>?
AreaStore:insert_area(corner1: Pos, corner2: Pos, data: string, id?: integer): integer?
AreaStore:reserve(count: integer)
AreaStore:remove_area(id: integer): boolean
AreaStore:set_cache_params(params: {enabled?: boolean, block_radius?: integer, limit?: integer})
AreaStore:to_string(): string
AreaStore:to_file(filename: string): boolean, string?
AreaStore:from_string(str: string): boolean, string?
AreaStore:from_file(filename: string): boolean, string?
AsyncJob:cancel(): boolean
InvRef:is_empty(listname: string): boolean
InvRef:get_size(listname: string): integer
InvRef:set_size(listname: string, size: integer): boolean
InvRef:get_width(listname: string): integer
InvRef:set_width(listname: string, width: integer): boolean
InvRef:get_stack(listname: string, i: integer): ItemStack
InvRef:set_stack(listname: string, i: integer, stack: ItemStackLike)
InvRef:get_list(listname: string): ItemStack[]?
InvRef:set_list(listname: string, list: ItemStackLike[])
InvRef:get_lists(): table<string, ItemStack[]>
InvRef:set_lists(lists: table<string, ItemStackLike[]>)
InvRef:add_item(listname: string, stack: ItemStackLike): ItemStack
InvRef:room_for_item(listname: string, stack: ItemStackLike): boolean
InvRef:contains_item(listname: string, stack: ItemStackLike, match_meta?: boolean): boolean
InvRef:remove_item(listname: string, stack: ItemStackLike, match_meta?: boolean): ItemStack
InvRef:get_location(): InventoryLocation
ItemStack:is_empty(): boolean
ItemStack:get_name(): string
ItemStack:set_name(item_name: string): boolean
ItemStack:get_count(): integer
ItemStack:set_count(count: integer): boolean
ItemStack:get_wear(): integer
ItemStack:set_wear(wear: integer): boolean
ItemStack:get_meta(): ItemStackMetaRef
ItemStack:get_metadata(): string
ItemStack:set_metadata(metadata: string): true
ItemStack:get_description(): string
ItemStack:get_short_description(): string?
ItemStack:clear()
ItemStack:replace(item: ItemStackLike)
ItemStack:to_string(): string
ItemStack:to_table(): {name: string, count: integer, wear: integer, meta: table<string, string>}?
ItemStack:get_stack_max(): integer
ItemStack:get_free_space(): integer
ItemStack:is_known(): boolean
ItemStack:get_definition(): NodeDef
ItemStack:get_tool_capabilities(): ToolCapabilities
ItemStack:add_wear(amount: integer)
ItemStack:add_wear_by_uses(max_uses: integer)
ItemStack:get_wear_bar_params(): WearBarParams?
ItemStack:add_item(item: ItemStackLike): ItemStack
ItemStack:item_fits(item: ItemStackLike): boolean
ItemStack:take_item(n?: integer): ItemStack
ItemStack:peek_item(n?: integer): ItemStack
ItemStack:equals(other: ItemStack): boolean
ItemStackMetaRef:set_tool_capabilities(tool_capabilities?: ToolCapabilities)
ItemStackMetaRef:set_wear_bar_params(wear_bar_params?: WearBarParams|string)
MetaDataRef:contains(key: string): boolean?
MetaDataRef:get(key: string): string?
MetaDataRef:set_string(key: string, value: string|number)
MetaDataRef:get_string(key: string): string
MetaDataRef:set_int(key: string, value: integer)
MetaDataRef:get_int(key: string): integer
MetaDataRef:set_float(key: string, value: number)
MetaDataRef:get_float(key: string): number
MetaDataRef:get_keys(): string[]
MetaDataRef:to_table(): MetaTable?
MetaDataRef:from_table(data: MetaTable?): boolean
MetaDataRef:equals(other: MetaDataRef): boolean
ModChannel:leave()
ModChannel:is_writeable(): boolean
ModChannel:send_all(message: string)
NodeMetaRef:get_inventory(): InvRef
NodeMetaRef:mark_as_private(name: string|string[])
NodeTimerRef:set(timeout: number, elapsed: number)
NodeTimerRef:start(timeout: number)
NodeTimerRef:stop()
NodeTimerRef:get_timeout(): number
NodeTimerRef:get_elapsed(): number
NodeTimerRef:is_started(): boolean
ObjectRef:is_valid(): boolean
ObjectRef:get_pos(): vector
ObjectRef:set_pos(pos: Pos)
ObjectRef:add_pos(pos: Pos)
ObjectRef:get_velocity(): vector
ObjectRef:add_velocity(vel: Pos)
ObjectRef:move_to(pos: Pos, continuous?: boolean)
ObjectRef:punch(puncher?: ObjectRef, time_from_last_punch?: number, tool_capabilities?: ToolCapabilities, dir?: Pos): integer
ObjectRef:right_click(clicker: ObjectRef)
ObjectRef:get_hp(): integer
ObjectRef:set_hp(hp: integer, reason?: PlayerHPChangeReason|string)
ObjectRef:get_inventory(): InvRef
ObjectRef:get_wield_list(): string
ObjectRef:get_wield_index(): integer
ObjectRef:get_wielded_item(): ItemStack
ObjectRef:set_wielded_item(item: ItemStackLike, skip_anim?: boolean): boolean
ObjectRef:get_armor_groups(): table<string, integer>
ObjectRef:set_armor_groups(groups: table<string, integer>)
ObjectRef:set_attach(parent: ObjectRef, bone?: string, position?: Pos, rotation?: Pos, force_visible?: boolean)
ObjectRef:set_attach(attachment_params: AttachmentParams)
ObjectRef:get_attach(table_form?: false): ObjectRef?, string, vector, vector, boolean
ObjectRef:get_attach(table_form: true): AttachmentParams?
ObjectRef:get_children(): ObjectRef[]
ObjectRef:set_detach()
ObjectRef:set_bone_position(bone?: string, position?: Pos, rotation?: Pos)
ObjectRef:get_bone_position(bone: string): vector, vector
ObjectRef:set_bone_override(bone: string, override?: BoneOverride)
ObjectRef:get_bone_override(bone: string): BoneOverride
ObjectRef:get_bone_overrides(): table<string, BoneOverride>
ObjectRef:set_properties(properties: ObjectProperties)
ObjectRef:get_properties(): ObjectProperties
ObjectRef:set_observers(observers: table<string, true>?)
ObjectRef:get_observers(): table<string, true>?
ObjectRef:get_effective_observers(): table<string, true>?
ObjectRef:is_player(): boolean
ObjectRef:get_nametag_attributes(): NametagAttributes
ObjectRef:set_nametag_attributes(attributes: NametagAttributes)
ObjectRef:get_guid(): string
ObjectRef:set_animation(frame_range: Pos2, frame_speed?: number, frame_blend?: number, frame_loop?: boolean)
ObjectRef:get_animation(): {x: number, y: number}, number, number, boolean
ObjectRef:set_animation_frame_speed(new_frame_speed: number): boolean
ObjectRef:play_animation(track: string|integer, animation?: Animation)
ObjectRef:update_animation(track: string|integer, update: Animation)
ObjectRef:stop_animation(track?: string|integer)
ObjectRef:get_animations(): table<string|integer, Animation>
ObjectRef:remove()
ObjectRef:set_velocity(vel: Pos)
ObjectRef:set_acceleration(acc: Pos)
ObjectRef:get_acceleration(): vector
ObjectRef:set_rotation(rot: Pos, interpolate?: boolean)
ObjectRef:get_rotation(): vector
ObjectRef:set_yaw(yaw: number)
ObjectRef:get_yaw(): number
ObjectRef:set_texture_mod(mod: string)
ObjectRef:get_texture_mod(): string
ObjectRef:set_sprite(start_frame: Pos2, num_frames?: integer, framelength?: number, select_x_by_camera?: boolean)
ObjectRef:get_luaentity(): LuaEntity?
ObjectRef:get_entity_name(): string
ObjectRef:get_player_name(): string
ObjectRef:get_player_velocity(): vector
ObjectRef:add_player_velocity(vel: Pos)
ObjectRef:get_look_dir(): vector
ObjectRef:get_look_vertical(): number
ObjectRef:get_look_horizontal(): number
ObjectRef:set_look_vertical(radians: number)
ObjectRef:set_look_horizontal(radians: number)
ObjectRef:get_look_pitch(): number
ObjectRef:get_look_yaw(): number
ObjectRef:set_look_pitch(radians: number)
ObjectRef:set_look_yaw(radians: number)
ObjectRef:get_breath(): integer
ObjectRef:set_breath(value: integer)
ObjectRef:set_fov(fov: number, is_multiplier?: boolean, transition_time?: number)
ObjectRef:get_fov(): number, boolean, number
ObjectRef:set_attribute(attribute: string, value: string?)
ObjectRef:get_attribute(attribute: string): string?
ObjectRef:get_meta(): PlayerMetaRef
ObjectRef:set_inventory_formspec(formspec: string)
ObjectRef:get_inventory_formspec(): string
ObjectRef:set_formspec_prepend(formspec: string)
ObjectRef:get_formspec_prepend(): string
ObjectRef:get_player_control(): PlayerControl
ObjectRef:get_player_control_bits(): integer
ObjectRef:set_physics_override(override_table: PhysicsOverride)
ObjectRef:get_physics_override(): PhysicsOverride
ObjectRef:hud_add(hud_definition: HudDef): integer?
ObjectRef:hud_remove(id: integer): boolean?
ObjectRef:hud_change(id: integer, stat: HudStat, value: any): boolean?
ObjectRef:hud_get(id: integer): HudDef?
ObjectRef:hud_get_all(): table<integer, HudDef>
ObjectRef:hud_set_flags(flags: HudFlags): boolean
ObjectRef:hud_get_flags(): HudFlags
ObjectRef:hud_set_hotbar_itemcount(count: integer): boolean
ObjectRef:hud_get_hotbar_itemcount(): integer
ObjectRef:hud_set_hotbar_image(texturename: string)
ObjectRef:hud_get_hotbar_image(): string
ObjectRef:hud_set_hotbar_selected_image(texturename: string)
ObjectRef:hud_get_hotbar_selected_image(): string
ObjectRef:set_minimap_modes(modes: {type: "off"|"surface"|"radar"|"texture", label?: string, size?: integer, texture?: string, scale?: integer}[], selected_mode: integer)
ObjectRef:set_sky(sky_parameters?: SkyParameters)
ObjectRef:get_sky(as_table: true): SkyParameters
ObjectRef:get_sky(as_table?: false): ColorSpec, string, string[], boolean
ObjectRef:get_sky_color(): table<string, any>
ObjectRef:set_sun(sun_parameters?: SunParameters)
ObjectRef:get_sun(): SunParameters
ObjectRef:set_moon(moon_parameters?: MoonParameters)
ObjectRef:get_moon(): MoonParameters
ObjectRef:set_stars(star_parameters?: StarParameters)
ObjectRef:get_stars(): StarParameters
ObjectRef:set_clouds(cloud_parameters?: CloudParameters)
ObjectRef:get_clouds(): CloudParameters
ObjectRef:override_day_night_ratio(ratio: number?)
ObjectRef:get_day_night_ratio(): number?
ObjectRef:set_local_animation(idle: Pos2?, walk: Pos2?, dig: Pos2?, walk_while_dig: Pos2?, frame_speed?: number)
ObjectRef:get_local_animation(): Pos2, Pos2, Pos2, Pos2, number
ObjectRef:set_eye_offset(firstperson?: Pos, thirdperson_back?: Pos, thirdperson_front?: Pos)
ObjectRef:get_eye_offset(): vector, vector, vector
ObjectRef:set_camera(params?: {mode?: "any"|"first"|"third"|"third_front"})
ObjectRef:get_camera(): {mode: "any"|"first"|"third"|"third_front"}
ObjectRef:send_mapblock(blockpos: Pos): boolean
ObjectRef:set_lighting(light_def?: Lighting)
ObjectRef:get_lighting(): Lighting
ObjectRef:respawn(): boolean
ObjectRef:get_flags(): {breathing: boolean, drowning: boolean, node_damage: boolean}
ObjectRef:set_flags(flags: {breathing?: boolean, drowning?: boolean, node_damage?: boolean})
PcgRandom:next(min?: integer, max?: integer): integer
PcgRandom:rand_normal_dist(min: integer, max: integer, num_trials?: integer): integer
PcgRandom:get_state(): string
PcgRandom:set_state(state_string: string)
PseudoRandom:next(min?: integer, max?: integer): integer
PseudoRandom:get_state(): integer
Raycast:next(): PointedThing?
SecureRandom:next_bytes(count?: integer): string
Settings:get(key: string): string?
Settings:get_bool(key: string, default: boolean): boolean
Settings:get_bool(key: string): boolean?
Settings:get_np_group(key: string): NoiseParams?
Settings:get_flags(key: string): table<string, boolean>?
Settings:get_pos(key: string): vector?
Settings:set(key: string, value: string)
Settings:set_bool(key: string, value: boolean)
Settings:set_np_group(key: string, value: NoiseParams)
Settings:set_pos(key: string, value: Pos)
Settings:remove(key: string): boolean
Settings:get_names(): string[]
Settings:has(key: string): boolean
Settings:write(): boolean
Settings:to_table(): table<string, string>
ValueNoise:get_2d(pos: Pos2): number
ValueNoise:get_3d(pos: Pos): number
ValueNoiseMap:get_2d_map(pos: Pos2): number[][]
ValueNoiseMap:get_3d_map(pos: Pos): number[][][]
ValueNoiseMap:get_2d_map_flat(pos: Pos2, buffer?: number[]): number[]
ValueNoiseMap:get_3d_map_flat(pos: Pos, buffer?: number[]): number[]
ValueNoiseMap:calc_2d_map(pos: Pos2)
ValueNoiseMap:calc_3d_map(pos: Pos)
ValueNoiseMap:get_map_slice(slice_offset: Pos, slice_size: Pos, buffer?: number[]): number[]
VoxelManip:read_from_map(p1: Pos, p2: Pos): vector, vector
VoxelManip:initialize(p1: Pos, p2: Pos, node?: Node): vector, vector
VoxelManip:write_to_map(light?: boolean)
VoxelManip:get_node_at(pos: Pos): MapNode
VoxelManip:set_node_at(pos: Pos, node: Node)
VoxelManip:get_data(buffer?: integer[]): integer[]
VoxelManip:set_data(data: integer[])
VoxelManip:update_map()
VoxelManip:set_lighting(light: {day: integer, night: integer}, p1?: Pos, p2?: Pos)
VoxelManip:get_light_data(buffer?: integer[]): integer[]
VoxelManip:set_light_data(light_data: integer[])
VoxelManip:get_param2_data(buffer?: integer[]): integer[]
VoxelManip:set_param2_data(param2_data: integer[])
VoxelManip:calc_lighting(p1?: Pos, p2?: Pos, propagate_shadow?: boolean)
VoxelManip:update_liquids()
VoxelManip:was_modified(): boolean
VoxelManip:get_emerged_area(): vector, vector
VoxelManip:close()
VoxelArea:getExtent(): vector
VoxelArea:getVolume(): integer
VoxelArea:index(x: integer, y: integer, z: integer): integer
VoxelArea:indexp(p: Pos): integer
VoxelArea:position(i: integer): vector
VoxelArea:contains(x: integer, y: integer, z: integer): boolean
VoxelArea:containsp(p: Pos): boolean
VoxelArea:containsi(i: integer): boolean
VoxelArea:iter(minx: integer, miny: integer, minz: integer, maxx: integer, maxy: integer, maxz: integer): fun(): integer?
VoxelArea:iterp(minp: Pos, maxp: Pos): fun(): integer?
]==]
