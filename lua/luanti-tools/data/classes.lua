-- Types that lua_api.md only describes in prose: classes, tables and the
-- fields of definition tables whose default does not say enough.
local M = {}

---Global constructors: { class, text }. Written only for versions that have the class.
M.constructors = {
  { 'ItemStack', '---@param x? luanti.ItemStackLike\n---@return ItemStack\nfunction ItemStack(x) end' },
  { 'VoxelManip', '---@param p1? luanti.Pos\n---@param p2? luanti.Pos\n---@return VoxelManip\nfunction VoxelManip(p1, p2) end' },
  { 'PseudoRandom', '---@param seed integer\n---@return PseudoRandom\nfunction PseudoRandom(seed) end' },
  { 'PcgRandom', '---@param seed integer\n---@param seq? integer\n---@return PcgRandom\nfunction PcgRandom(seed, seq) end' },
  { 'SecureRandom', '---@return SecureRandom?\nfunction SecureRandom() end' },
  { 'Settings', '---@param filename string\n---@return Settings\nfunction Settings(filename) end' },
  { 'AreaStore', '---@param type_name? "LibSpatial"|string\n---@return AreaStore\nfunction AreaStore(type_name) end' },
  {
    'Raycast',
    '---@param pos1 luanti.Pos\n---@param pos2 luanti.Pos\n---@param objects? boolean\n---@param liquids? boolean\n---@param pointabilities? luanti.Pointabilities\n---@return Raycast\nfunction Raycast(pos1, pos2, objects, liquids, pointabilities) end',
  },
  { 'ValueNoise', '---@param noiseparams luanti.NoiseParams\n---@return ValueNoise\nfunction ValueNoise(noiseparams) end' },
  {
    'ValueNoiseMap',
    '---@param noiseparams luanti.NoiseParams\n---@param size luanti.Pos|luanti.Pos2\n---@return ValueNoiseMap\nfunction ValueNoiseMap(noiseparams, size) end',
  },
  { 'PerlinNoise', '---@param noiseparams luanti.NoiseParams\n---@return ValueNoise\nfunction PerlinNoise(noiseparams) end' },
  {
    'PerlinNoiseMap',
    '---@param noiseparams luanti.NoiseParams\n---@param size luanti.Pos|luanti.Pos2\n---@return ValueNoiseMap\nfunction PerlinNoiseMap(noiseparams, size) end',
  },
}

---`---@class` line of each engine class, with what methods alone cannot say.
M.engine = {
  ObjectRef = '',
  InvRef = '',
  ItemStack = '',
  MetaDataRef = '',
  NodeMetaRef = ': MetaDataRef',
  ItemStackMetaRef = ': MetaDataRef',
  PlayerMetaRef = ': MetaDataRef',
  StorageRef = ': MetaDataRef',
  NodeTimerRef = '',
  VoxelManip = '',
  AreaStore = '',
  AsyncJob = '',
  ModChannel = '',
  Raycast = '\n---@operator call: luanti.PointedThing?',
  Settings = '',
  PseudoRandom = '',
  PcgRandom = '',
  SecureRandom = '',
  ValueNoise = '',
  ValueNoiseMap = '',
}

M.prelude = [==[
---@alias luanti.Pos vector|{x: number, y: number, z: number}
---@alias luanti.Pos2 {x: number, y: number}
---@alias luanti.ColorSpec string|integer|{r: integer, g: integer, b: integer, a?: integer}
---@alias luanti.ItemStackLike ItemStack|string|{name: string, count?: integer, wear?: integer, meta?: table}
---@alias luanti.LogLevel "none"|"error"|"warning"|"action"|"info"|"verbose"|"trace"
---@alias luanti.CompressMethod "deflate"|"zstd"
---@alias luanti.InventoryAction "move"|"put"|"take"
---@alias luanti.SchematicRotation "0"|"90"|"180"|"270"|"random"
---@alias luanti.HudStat "position"|"name"|"scale"|"text"|"text2"|"number"|"item"|"direction"|"alignment"|"offset"|"world_pos"|"size"|"z_index"|"style"
---@alias luanti.DrawType "normal"|"airlike"|"liquid"|"flowingliquid"|"glasslike"|"glasslike_framed"|"glasslike_framed_optional"|"allfaces"|"allfaces_optional"|"torchlike"|"signlike"|"plantlike"|"firelike"|"fencelike"|"raillike"|"nodebox"|"mesh"|"plantlike_rooted"
---@alias luanti.ParamType "none"|"light"
---@alias luanti.ParamType2 "none"|"flowingliquid"|"wallmounted"|"facedir"|"4dir"|"leveled"|"degrotate"|"meshoptions"|"color"|"colorfacedir"|"color4dir"|"colorwallmounted"|"glasslikeliquidlevel"|"colordegrotate"
---@alias luanti.Pointability boolean|"blocking"
---@alias luanti.SoundSpec string|{name: string, gain?: number, pitch?: number, fade?: number}
---@alias luanti.Tile string|luanti.TileDef
---@alias luanti.SchematicSpec string|integer|luanti.Schematic
---@alias luanti.TouchInteractionMode "long_dig_short_place"|"short_dig_long_place"|"user"

---A node as it is placed. Everything but the name has a default.
---@class luanti.Node
---@field name string
---@field param1? integer
---@field param2? integer

---A node as it is read from the map.
---@class luanti.MapNode: luanti.Node
---@field param1 integer
---@field param2 integer

---What a player points at. Check `type` before using the other fields.
---@class luanti.PointedThing
---@field type "nothing"|"node"|"object"
---@field under vector position of the node (`type = "node"`)
---@field above vector position in front of the pointed face (`type = "node"`)
---@field ref ObjectRef the object (`type = "object"`)
---@field intersection_point? vector only from raycasts
---@field box_id? integer only from raycasts
---@field intersection_normal? vector only from raycasts

---@class luanti.Pointabilities
---@field nodes? table<string, luanti.Pointability>
---@field objects? table<string, luanti.Pointability>

---@class luanti.GroupCap
---@field times? table<integer, number> digging time in seconds by group rating
---@field uses? integer how often the tool can dig at `maxlevel`; 0 is unlimited
---@field maxlevel? integer

---@class luanti.ToolCapabilities
---@field full_punch_interval? number seconds until a punch does full damage again
---@field max_drop_level? integer
---@field groupcaps? table<string, luanti.GroupCap>
---@field damage_groups? table<string, integer>
---@field punch_attack_uses? integer

---@class luanti.WearBarParams
---@field blend? "constant"|"linear"
---@field color_stops table<number, luanti.ColorSpec>

---@class luanti.NodeBox
---@field type "regular"|"fixed"|"leveled"|"wallmounted"|"connected"
---@field fixed? number[]|number[][]
---@field wall_top? number[]
---@field wall_bottom? number[]
---@field wall_side? number[]
---@field connect_top? number[]|number[][]
---@field connect_bottom? number[]|number[][]
---@field connect_front? number[]|number[][]
---@field connect_left? number[]|number[][]
---@field connect_back? number[]|number[][]
---@field connect_right? number[]|number[][]
---@field disconnected? number[]|number[][]
---@field disconnected_sides? number[]|number[][]

---@class luanti.TileAnimation
---@field type "vertical_frames"|"sheet_2d"
---@field aspect_w? integer
---@field aspect_h? integer
---@field length? number seconds for all frames
---@field frames_w? integer
---@field frames_h? integer
---@field frame_length? number

---@class luanti.TileDef
---@field name string
---@field animation? luanti.TileAnimation
---@field backface_culling? boolean
---@field align_style? "node"|"world"|"user"
---@field scale? integer
---@field color? luanti.ColorSpec

---@class luanti.NodeSounds
---@field footstep? luanti.SoundSpec
---@field dig? luanti.SoundSpec|"__group"
---@field dug? luanti.SoundSpec
---@field place? luanti.SoundSpec
---@field place_failed? luanti.SoundSpec
---@field fall? luanti.SoundSpec

---@class luanti.NodeDrop
---@field max_items? integer
---@field items {items: string[], rarity?: integer, tools?: string[], tool_groups?: (string|string[])[], inherit_color?: boolean}[]

---@class luanti.SoundParameters
---@field gain? number
---@field pitch? number
---@field fade? number
---@field start_time? number
---@field loop? boolean
---@field pos? luanti.Pos
---@field object? ObjectRef
---@field to_player? string
---@field exclude_player? string
---@field max_hear_distance? number

---@class luanti.NoiseParams
---@field offset number
---@field scale number
---@field spread luanti.Pos
---@field seed integer
---@field octaves integer
---@field persistence number
---@field lacunarity? number
---@field flags? string

---@class luanti.InventoryLocation
---@field type "player"|"node"|"detached"|"undefined"
---@field name? string
---@field pos? luanti.Pos

---@class luanti.InventoryInfo
---@field from_list string for `move`
---@field to_list string for `move`
---@field from_index integer for `move`
---@field to_index integer for `move`
---@field count integer for `move`
---@field listname string for `put` and `take`
---@field index integer for `put` and `take`
---@field stack ItemStack for `put` and `take`

---@class luanti.MetaTable
---@field fields? table<string, string>
---@field inventory? table<string, luanti.ItemStackLike[]>

---@class luanti.CraftInput
---@field method "normal"|"cooking"|"fuel"
---@field width integer
---@field items luanti.ItemStackLike[]

---@class luanti.CraftOutput
---@field method? "normal"|"cooking"|"fuel"
---@field width integer 0 is a shapeless recipe
---@field items? table<integer, string>
---@field output? string
---@field time? number
---@field replacements? string[][]

---@class luanti.CraftRecipe
---@field type? "shaped"|"shapeless"|"toolrepair"|"cooking"|"fuel" default: shaped
---@field output? string
---@field recipe? string|string[]|string[][]
---@field replacements? string[][] pairs of the item used and the one given back
---@field additional_wear? number for `toolrepair`
---@field cooktime? number seconds, for `cooking`
---@field burntime? number seconds, for `fuel`

---@class luanti.Schematic
---@field size luanti.Pos
---@field data {name: string, prob?: integer, param1?: integer, param2?: integer, force_place?: boolean}[]
---@field yslice_prob? {ypos: integer, prob: integer}[]

---@class luanti.TreeDef
---@field axiom string
---@field rules_a? string
---@field rules_b? string
---@field rules_c? string
---@field rules_d? string
---@field trunk string
---@field leaves? string
---@field leaves2? string
---@field leaves2_chance? integer
---@field angle? number
---@field iterations? integer
---@field random_level? integer
---@field trunk_type? "single"|"double"|"crossed"
---@field thin_branches? boolean
---@field fruit? string
---@field fruit_chance? integer
---@field seed? integer

---@class luanti.MapgenParams
---@field mgname? string
---@field seed? integer
---@field chunksize? integer
---@field water_level? integer
---@field flags? string

---The table behind an entity: what `register_entity` got, plus these fields.
---@class luanti.LuaEntity
---@field object ObjectRef
---@field name string
---@field [string] any

---@class luanti.MoveResult
---@field touching_ground boolean
---@field collides boolean
---@field standing_on_object boolean
---@field collisions {type: "node"|"object", axis: "x"|"y"|"z", node_pos: vector, object: ObjectRef, new_pos: vector, old_velocity: vector, new_velocity: vector}[]

---@class luanti.AttachmentParams
---@field parent ObjectRef
---@field bone? string
---@field position? luanti.Pos
---@field rotation? luanti.Pos
---@field force_visible? boolean
---@field move_camera? boolean

---@class luanti.BoneTransform
---@field vec? luanti.Pos
---@field interpolation? number
---@field absolute? boolean

---@class luanti.BoneOverride
---@field position? luanti.BoneTransform
---@field rotation? luanti.BoneTransform
---@field scale? luanti.BoneTransform

---@class luanti.Animation
---@field min_frame? number
---@field max_frame? number
---@field speed? number
---@field loop? boolean
---@field blend? number
---@field priority? integer
---@field [string] any

---@class luanti.NametagAttributes
---@field text? string
---@field color? luanti.ColorSpec
---@field bgcolor? luanti.ColorSpec|false
---@field [string] any

---@class luanti.PlayerControl
---@field up boolean
---@field down boolean
---@field left boolean
---@field right boolean
---@field jump boolean
---@field aux1 boolean
---@field sneak boolean
---@field dig boolean
---@field place boolean
---@field LMB boolean same as `dig`
---@field RMB boolean same as `place`
---@field zoom boolean
---@field movement_x number from -1 to 1
---@field movement_y number from -1 to 1

---Multipliers; the default is 1.
---@class luanti.PhysicsOverride
---@field speed? number
---@field speed_walk? number
---@field speed_climb? number
---@field speed_crouch? number
---@field speed_fast? number
---@field jump? number
---@field gravity? number
---@field liquid_fluidity? number
---@field liquid_fluidity_smooth? number
---@field liquid_sink? number
---@field acceleration_default? number
---@field acceleration_air? number
---@field acceleration_fast? number
---@field sneak? boolean
---@field sneak_glitch? boolean
---@field new_move? boolean

---@class luanti.HudFlags
---@field hotbar? boolean
---@field healthbar? boolean
---@field crosshair? boolean
---@field wielditem? boolean
---@field breathbar? boolean
---@field minimap? boolean
---@field minimap_radar? boolean
---@field basic_debug? boolean
---@field chat? boolean

---@class luanti.SkyParameters
---@field base_color? luanti.ColorSpec
---@field body_orbit_tilt? number
---@field type? "regular"|"skybox"|"plain"
---@field textures? string[] top, bottom, west, east, north, south
---@field clouds? boolean
---@field sky_color? {day_sky?: luanti.ColorSpec, day_horizon?: luanti.ColorSpec, dawn_sky?: luanti.ColorSpec, dawn_horizon?: luanti.ColorSpec, night_sky?: luanti.ColorSpec, night_horizon?: luanti.ColorSpec, indoors?: luanti.ColorSpec, fog_sun_tint?: luanti.ColorSpec, fog_moon_tint?: luanti.ColorSpec, fog_tint_type?: "default"|"custom"}
---@field fog? {fog_distance?: integer, fog_start?: number, fog_color?: luanti.ColorSpec}
---@field auto_dim_skybox? boolean

---@class luanti.SunParameters
---@field visible? boolean
---@field texture? string
---@field tonemap? string
---@field sunrise? string
---@field sunrise_visible? boolean
---@field scale? number

---@class luanti.MoonParameters
---@field visible? boolean
---@field texture? string
---@field tonemap? string
---@field scale? number

---@class luanti.StarParameters
---@field visible? boolean
---@field day_opacity? number
---@field count? integer
---@field star_color? luanti.ColorSpec
---@field scale? number
---@field star_seed? integer

---@class luanti.CloudParameters
---@field density? number
---@field color? luanti.ColorSpec
---@field ambient? luanti.ColorSpec
---@field height? number
---@field thickness? number
---@field speed? {x: number, z?: number, y?: number}
---@field shadow? luanti.ColorSpec

---@class luanti.Lighting
---@field saturation? number
---@field shadows? {intensity?: number, tint?: luanti.ColorSpec, direction?: luanti.Pos}
---@field exposure? {luminance_min?: number, luminance_max?: number, exposure_correction?: number, speed_dark_bright?: number, speed_bright_dark?: number, center_weight_power?: number}
---@field bloom? {intensity?: number, strength_factor?: number, radius?: number}
---@field volumetric_light? {strength?: number}
---@field [string] any

---@class luanti.StoredArea
---@field min vector
---@field max vector
---@field data string

---@class luanti.DynamicMedia
---@field filename? string
---@field filepath? string
---@field filedata? string
---@field to_player? string
---@field ephemeral? boolean
---@field client_cache? boolean

---@class luanti.PlayerInformation
---@field address string
---@field ip_version 4|6
---@field connection_uptime number
---@field protocol_version integer
---@field formspec_version integer
---@field lang_code string
---@field min_rtt? number
---@field max_rtt? number
---@field avg_rtt? number
---@field min_jitter? number
---@field max_jitter? number
---@field avg_jitter? number
---@field version_string? string

---@class luanti.PlayerWindowInformation
---@field size {x: integer, y: integer}
---@field max_formspec_size {x: number, y: number}
---@field real_gui_scaling number
---@field real_hud_scaling number
---@field touch_controls boolean

---@class luanti.AfterJob
local AfterJob = {}
---Stop the call from `core.after`.
---@return boolean? cancelled
function AfterJob:cancel() end

---Only given to mods in `secure.http_mods` or `secure.trusted_mods`.
---@class luanti.HTTPApiTable
---@field fetch fun(req: luanti.HTTPRequest, callback: fun(res: luanti.HTTPRequestResult))
---@field fetch_async fun(req: luanti.HTTPRequest): integer
---@field fetch_async_get fun(handle: integer): luanti.HTTPRequestResult

---@class VoxelArea
---@field MinEdge vector
---@field MaxEdge vector
---@field ystride integer
---@field zstride integer
---@overload fun(edges: {MinEdge: luanti.Pos, MaxEdge: luanti.Pos}): VoxelArea
VoxelArea = {}
---@param edges {MinEdge: luanti.Pos, MaxEdge: luanti.Pos}
---@return VoxelArea
function VoxelArea:new(edges) end

-- In the engine, but not in its docs.

---Registers an item of the kind in `def.type`. Not in the docs: use
---`core.register_node`, `core.register_craftitem` or `core.register_tool`.
---@param name string
---@param def luanti.NodeDef
function core.register_item(name, def) end

---Same as `core.add_item`. Not in the docs.
---@param pos luanti.Pos
---@param item luanti.ItemStackLike
---@return ObjectRef?
function core.spawn_item(pos, item) end

-- What is in the engine's lists of callbacks. Not in the docs.
---@type function[]
core.registered_globalsteps = nil
---@type function[]
core.registered_playerevents = nil
---@type function[]
core.registered_on_mods_loaded = nil
---@type function[]
core.registered_on_shutdown = nil
---@type function[]
core.registered_on_punchnodes = nil
---@type function[]
core.registered_on_placenodes = nil
---@type function[]
core.registered_on_dignodes = nil
---@type function[]
core.registered_on_generateds = nil
---@type function[]
core.registered_on_newplayers = nil
---@type function[]
core.registered_on_dieplayers = nil
---@type function[]
core.registered_on_respawnplayers = nil
---@type function[]
core.registered_on_prejoinplayers = nil
---@type function[]
core.registered_on_joinplayers = nil
---@type function[]
core.registered_on_leaveplayers = nil
---@type function[]
core.registered_on_player_receive_fields = nil
---@type function[]
core.registered_on_cheats = nil
---@type function[]
core.registered_on_crafts = nil
---@type function[]
core.registered_craft_predicts = nil
---@type function[]
core.registered_on_protection_violation = nil
---@type function[]
core.registered_on_item_eats = nil
---@type function[]
core.registered_on_item_pickups = nil
---@type function[]
core.registered_on_punchplayers = nil
---@type function[]
core.registered_on_priv_grant = nil
---@type function[]
core.registered_on_priv_revoke = nil
---@type function[]
core.registered_on_authplayers = nil
---@type function[]
core.registered_can_bypass_userlimit = nil
---@type function[]
core.registered_on_modchannel_message = nil
---@type function[]
core.registered_on_player_inventory_actions = nil
---@type function[]
core.registered_allow_player_inventory_actions = nil
---@type function[]
core.registered_on_rightclickplayers = nil
---@type function[]
core.registered_on_liquid_transformed = nil
---@type function[]
core.registered_on_mapblocks_changed = nil
---@type function[]
core.registered_on_chat_messages = nil
---@type function[]
core.registered_on_chatcommands = nil

---Corners of the area around a player. Not in the docs.
---@param player_name string
---@param radius? number
---@return vector|false pos1
---@return vector|string pos2 or what went wrong
function core.get_player_radius_area(player_name, radius) end

---@deprecated use `core.settings:get`
---@param name string
---@return string?
function core.setting_get(name) end
---@deprecated use `core.settings:set`
---@param name string
---@param value string
function core.setting_set(name, value) end
---@deprecated use `core.settings:get_bool`
---@param name string
---@return boolean?
function core.setting_getbool(name) end
---@deprecated use `core.settings:set_bool`
---@param name string
---@param value boolean
function core.setting_setbool(name, value) end
---@deprecated use `core.settings:write`
function core.setting_save() end
]==]

M.vectors = {
  vector = [==[
---@class vector
---@field x number
---@field y number
---@field z number
---@field metatable table
---@field [integer] number
---@operator unm: vector
---@operator add(vector): vector
---@operator sub(vector): vector
---@operator mul(number): vector
---@operator div(number): vector
vector = {}]==],
  vector2 = [==[
---@class vector2
---@field x number
---@field y number
---@field metatable table
---@operator unm: vector2
---@operator add(vector2): vector2
---@operator sub(vector2): vector2
---@operator mul(number): vector2
---@operator div(number): vector2
vector2 = {}]==],
  Rotation = [==[
---@class Rotation
Rotation = {}
---@return number x, number y, number z, number w
function Rotation:to_quaternion() end
---@return vector axis, number angle
function Rotation:to_axis_angle() end
---@return number pitch, number yaw, number roll
function Rotation:to_euler_xyz() end
---@return number pitch, number yaw, number roll
function Rotation:to_euler_zxy() end
---@param vec luanti.Pos
---@return vector
function Rotation:apply(vec) end
---@return Rotation
function Rotation:invert() end
---@param to Rotation
---@param time number
---@return Rotation
function Rotation:slerp(to, time) end
---@param other Rotation
---@return number
function Rotation:angle_to(other) end]==],
  Matrix4 = [==[
---@class Matrix4
---@operator unm: Matrix4
---@operator add(Matrix4): Matrix4
---@operator sub(Matrix4): Matrix4
---@operator mul(number): Matrix4
Matrix4 = {}
---@param row integer
---@param col integer
---@return number
function Matrix4:get(row, col) end
---@param row integer
---@param col integer
---@param number number
function Matrix4:set(row, col, number) end
---@param row integer
---@return number x, number y, number z, number w
function Matrix4:get_row(row) end
---@param row integer
---@param x number
---@param y number
---@param z number
---@param w number
function Matrix4:set_row(row, x, y, z, w) end
---@param col integer
---@return number x, number y, number z, number w
function Matrix4:get_col(col) end
---@param col integer
---@param x number
---@param y number
---@param z number
---@param w number
function Matrix4:set_col(col, x, y, z, w) end
---@return Matrix4
function Matrix4:copy() end
---@return number ...
function Matrix4:unpack() end
---@return number
function Matrix4:determinant() end
---@return Matrix4?
function Matrix4:invert() end
---@return Matrix4
function Matrix4:transpose() end
---@param other Matrix4
---@param tolerance? number
---@return boolean
function Matrix4:equals(other, tolerance) end
---@param tolerance? number
---@return boolean
function Matrix4:is_affine_transform(tolerance) end
---@return vector
function Matrix4:get_translation() end
---@param vec luanti.Pos
function Matrix4:set_translation(vec) end
---@return Rotation rotation, vector scale
function Matrix4:get_rotation_scale() end]==],
}

---Values of the `core` table that are not functions.
M.core_values = {
  ['core.settings'] = 'Settings',
  ['core.features'] = 'luanti.Features',
  ['core.protocol_versions'] = 'table<string, integer>',
  ['core.registered_items'] = 'table<string, luanti.NodeDef>',
  ['core.registered_nodes'] = 'table<string, luanti.NodeDef>',
  ['core.registered_craftitems'] = 'table<string, luanti.ItemDef>',
  ['core.registered_tools'] = 'table<string, luanti.ItemDef>',
  ['core.registered_entities'] = 'table<string, luanti.EntityDef>',
  ['core.registered_aliases'] = 'table<string, string>',
  ['core.registered_abms'] = 'luanti.ABMDef[]',
  ['core.registered_lbms'] = 'luanti.LBMDef[]',
  ['core.registered_ores'] = 'table<string|integer, luanti.OreDef>',
  ['core.registered_biomes'] = 'table<string|integer, luanti.BiomeDef>',
  ['core.registered_decorations'] = 'table<string|integer, luanti.DecorationDef>',
  ['core.registered_chatcommands'] = 'table<string, luanti.ChatCommandDef>',
  ['core.registered_privileges'] = 'table<string, luanti.PrivilegeDef>',
  ['core.object_refs'] = 'table<integer, ObjectRef>',
  ['core.objects_by_guid'] = 'table<string, ObjectRef>',
  ['core.luaentities'] = 'table<integer, luanti.LuaEntity>',
  ['core.env'] = 'table',
}

---Constants. The docs mention only some of them.
M.constants = {
  'CONTENT_AIR',
  'CONTENT_IGNORE',
  'CONTENT_UNKNOWN',
  'EMERGE_CANCELLED',
  'EMERGE_ERRORED',
  'EMERGE_FROM_DISK',
  'EMERGE_FROM_MEMORY',
  'EMERGE_GENERATED',
  'LIGHT_MAX',
  'MAP_BLOCKSIZE',
  'PLAYER_MAX_BREATH_DEFAULT',
  'PLAYER_MAX_HP_DEFAULT',
}

---Definition tables: section title in the docs, class name, parent.
M.tables = {
  { 'Object properties', 'ObjectProperties' },
  { 'Entity definition', 'EntityDef', open = true },
  { 'ABM (ActiveBlockModifier) definition', 'ABMDef' },
  { 'LBM (LoadingBlockModifier) definition', 'LBMDef' },
  { 'Item definition', 'ItemDef', open = true },
  { 'Node definition', 'NodeDef', parent = 'ItemDef' },
  { 'Ore definition', 'OreDef' },
  { 'Biome definition', 'BiomeDef' },
  { 'Decoration definition', 'DecorationDef' },
  { 'Chat command definition', 'ChatCommandDef' },
  { 'Privilege definition', 'PrivilegeDef' },
  { 'Detached inventory callbacks', 'DetachedInventoryCallbacks' },
  { 'HUD Definition', 'HudDef' },
  { 'Particle definition', 'ParticleDef' },
  { 'ParticleSpawner definition', 'ParticleSpawnerDef', open = true },
  { 'HTTPRequest definition', 'HTTPRequest' },
  { 'HTTPRequestResult definition', 'HTTPRequestResult', required = true },
  { 'Authentication handler definition', 'AuthHandler' },
  { 'PlayerHPChangeReason table definition', 'PlayerHPChangeReason' },
  { 'core.features', 'Features' },
}

---Field types, where the value in the docs is not enough to tell.
M.fields = {
  ObjectProperties = {
    visual = '"cube"|"sprite"|"upright_sprite"|"mesh"|"wielditem"|"item"|"node"',
    visual_size = '{x: number, y: number, z?: number}',
    collisionbox = 'number[]',
    selectionbox = 'number[]|{rotate?: boolean}',
    pointable = 'luanti.Pointability',
    textures = 'string[]',
    colors = 'luanti.ColorSpec[]',
    node = 'luanti.Node',
    spritediv = 'luanti.Pos2',
    initial_sprite_basepos = 'luanti.Pos2',
    automatic_face_movement_dir = 'number|false',
    nametag_color = 'luanti.ColorSpec',
    nametag_bgcolor = 'luanti.ColorSpec|false',
    zoom_fov = 'number',
    nametag_fontsize = 'integer|false',
    step_up_mode = '"legacy"|string',
    automatic_rotate = 'number',
    stepheight = 'number',
    automatic_face_movement_max_rotation_per_sec = 'number',
    wield_item = 'string',
  },
  EntityDef = {
    initial_properties = 'luanti.ObjectProperties',
    on_activate = 'fun(self: luanti.LuaEntity, staticdata: string, dtime_s: number)',
    on_deactivate = 'fun(self: luanti.LuaEntity, removal: boolean)',
    on_step = 'fun(self: luanti.LuaEntity, dtime: number, moveresult?: luanti.MoveResult)',
    on_punch = 'fun(self: luanti.LuaEntity, puncher?: ObjectRef, time_from_last_punch?: number, tool_capabilities?: luanti.ToolCapabilities, dir: vector, damage: integer): boolean?',
    on_death = 'fun(self: luanti.LuaEntity, killer?: ObjectRef)',
    on_rightclick = 'fun(self: luanti.LuaEntity, clicker: ObjectRef)',
    on_attach_child = 'fun(self: luanti.LuaEntity, child: ObjectRef)',
    on_detach_child = 'fun(self: luanti.LuaEntity, child: ObjectRef)',
    on_detach = 'fun(self: luanti.LuaEntity, parent: ObjectRef)',
    get_staticdata = 'fun(self: luanti.LuaEntity): string?',
  },
  ABMDef = { nodenames = 'string|string[]', neighbors = 'string|string[]', without_neighbors = 'string|string[]', interval = 'number' },
  LBMDef = { nodenames = 'string|string[]' },
  ItemDef = {
    groups = 'table<string, integer>',
    inventory_image = 'string|luanti.TileDef',
    inventory_overlay = 'string|luanti.TileDef',
    wield_image = 'string|luanti.TileDef',
    wield_overlay = 'string|luanti.TileDef',
    wield_scale = 'luanti.Pos',
    color = 'luanti.ColorSpec',
    range = 'number',
    pointabilities = 'luanti.Pointabilities',
    tool_capabilities = 'luanti.ToolCapabilities',
    wear_color = 'luanti.WearBarParams|string',
    node_placement_prediction = 'string',
    touch_interaction = 'luanti.TouchInteractionMode|{pointed_nothing?: luanti.TouchInteractionMode, pointed_node?: luanti.TouchInteractionMode, pointed_object?: luanti.TouchInteractionMode}',
    sound = '{breaks?: luanti.SoundSpec, eat?: luanti.SoundSpec, punch_use?: luanti.SoundSpec, punch_use_air?: luanti.SoundSpec}',
    on_place = 'fun(itemstack: ItemStack, placer?: ObjectRef, pointed_thing: luanti.PointedThing): luanti.ItemStackLike?',
    on_secondary_use = 'fun(itemstack: ItemStack, user?: ObjectRef, pointed_thing: luanti.PointedThing): luanti.ItemStackLike?',
    on_drop = 'fun(itemstack: ItemStack, dropper?: ObjectRef, pos: vector): luanti.ItemStackLike?',
    on_pickup = 'fun(itemstack: ItemStack, picker?: ObjectRef, pointed_thing?: luanti.PointedThing, time_from_last_punch?: number, ...: any): ItemStack?',
    on_use = 'fun(itemstack: ItemStack, user?: ObjectRef, pointed_thing: luanti.PointedThing): luanti.ItemStackLike?',
    after_use = 'fun(itemstack: ItemStack, user?: ObjectRef, node: luanti.MapNode, digparams: {diggable: boolean, time: number, wear: integer}): ItemStack?',
  },
  NodeDef = {
    drawtype = 'luanti.DrawType',
    tiles = 'luanti.Tile[]',
    overlay_tiles = 'luanti.Tile[]',
    special_tiles = 'luanti.Tile[]',
    color = 'luanti.ColorSpec',
    use_texture_alpha = '"opaque"|"clip"|"blend"|boolean',
    post_effect_color = 'luanti.ColorSpec',
    paramtype = 'luanti.ParamType',
    paramtype2 = 'luanti.ParamType2',
    pointable = 'luanti.Pointability',
    liquidtype = '"none"|"source"|"flowing"',
    liquid_move_physics = 'boolean',
    air_equivalent = 'boolean',
    node_box = 'luanti.NodeBox',
    selection_box = 'luanti.NodeBox',
    collision_box = 'luanti.NodeBox',
    connects_to = 'string|string[]',
    connect_sides = '("top"|"bottom"|"front"|"left"|"back"|"right")[]',
    sounds = 'luanti.NodeSounds',
    drop = 'string|luanti.NodeDrop',
    alpha = 'integer',
    on_construct = 'fun(pos: vector)',
    on_destruct = 'fun(pos: vector)',
    after_destruct = 'fun(pos: vector, oldnode: luanti.MapNode)',
    on_flood = 'fun(pos: vector, oldnode: luanti.MapNode, newnode: luanti.MapNode): boolean?',
    preserve_metadata = 'fun(pos: vector, oldnode: luanti.MapNode, oldmeta: table<string, string>, drops: ItemStack[])',
    after_place_node = 'fun(pos: vector, placer?: ObjectRef, itemstack: ItemStack, pointed_thing: luanti.PointedThing): boolean?',
    after_dig_node = 'fun(pos: vector, oldnode: luanti.MapNode, oldmetadata: luanti.MetaTable, digger?: ObjectRef)',
    can_dig = 'fun(pos: vector, player?: ObjectRef): boolean',
    on_punch = 'fun(pos: vector, node: luanti.MapNode, puncher?: ObjectRef, pointed_thing: luanti.PointedThing)',
    on_rightclick = 'fun(pos: vector, node: luanti.MapNode, clicker: ObjectRef, itemstack: ItemStack, pointed_thing?: luanti.PointedThing): luanti.ItemStackLike?',
    on_dig = 'fun(pos: vector, node: luanti.MapNode, digger?: ObjectRef): boolean?',
    on_timer = 'fun(pos: vector, elapsed: number, node: luanti.MapNode, timeout: number): boolean?',
    on_receive_fields = 'fun(pos: vector, formname: string, fields: table<string, string>, sender: ObjectRef)',
    on_blast = 'fun(pos: vector, intensity: number): string[]?',
  },
  OreDef = {
    ore_type = '"scatter"|"sheet"|"puff"|"blob"|"vein"|"stratum"',
    wherein = 'string|string[]',
    flags = 'string|table<string, boolean>',
    biomes = '(string|integer)[]|string|integer',
    noise_threshold = 'number',
    clust_scarcity = 'integer',
  },
  BiomeDef = {
    node_cave_liquid = 'string|string[]',
    max_pos = 'luanti.Pos',
    min_pos = 'luanti.Pos',
    heat_point = 'number',
    humidity_point = 'number',
  },
  DecorationDef = {
    deco_type = '"simple"|"schematic"|"lsystem"',
    place_on = 'string|string[]',
    biomes = '(string|integer)[]|string|integer',
    spawn_by = 'string|string[]',
    flags = 'string|table<string, boolean>',
    decoration = 'string|string[]',
    schematic = 'luanti.SchematicSpec',
    replacements = 'table<string, string>',
    rotation = 'luanti.SchematicRotation',
    treedef = 'luanti.TreeDef',
  },
  ChatCommandDef = {
    privs = 'table<string, boolean>',
    func = 'fun(name: string, param: string): boolean?, string?',
  },
  PrivilegeDef = {
    on_grant = 'fun(name: string, granter_name?: string): boolean?',
    on_revoke = 'fun(name: string, revoker_name?: string): boolean?',
  },
  DetachedInventoryCallbacks = {
    allow_move = 'fun(inv: InvRef, from_list: string, from_index: integer, to_list: string, to_index: integer, count: integer, player: ObjectRef): integer',
    allow_put = 'fun(inv: InvRef, listname: string, index: integer, stack: ItemStack, player: ObjectRef): integer',
    allow_take = 'fun(inv: InvRef, listname: string, index: integer, stack: ItemStack, player: ObjectRef): integer',
    on_move = 'fun(inv: InvRef, from_list: string, from_index: integer, to_list: string, to_index: integer, count: integer, player: ObjectRef)',
    on_put = 'fun(inv: InvRef, listname: string, index: integer, stack: ItemStack, player: ObjectRef)',
    on_take = 'fun(inv: InvRef, listname: string, index: integer, stack: ItemStack, player: ObjectRef)',
  },
  HudDef = {
    type = '"image"|"text"|"statbar"|"inventory"|"hotbar"|"waypoint"|"image_waypoint"|"compass"|"minimap"',
    hud_elem_type = '"image"|"text"|"statbar"|"inventory"|"hotbar"|"waypoint"|"image_waypoint"|"compass"|"minimap"',
    position = 'luanti.Pos2',
    scale = 'luanti.Pos2',
    alignment = 'luanti.Pos2',
    offset = 'luanti.Pos2',
    world_pos = 'luanti.Pos',
    size = 'luanti.Pos2',
  },
  HTTPRequest = {
    url = 'string',
    method = '"GET"|"HEAD"|"POST"|"PUT"|"PATCH"|"DELETE"',
    data = 'string|table<string, string>',
    extra_headers = 'string[]',
    timeout = 'number',
    post_data = 'string|table<string, string>',
  },
  PlayerHPChangeReason = {
    type = '"set_hp"|"punch"|"fall"|"node_damage"|"drown"|"respawn"',
    from = '"mod"|"engine"',
    object = 'ObjectRef',
    node = 'string',
    node_pos = 'vector',
  },
  AuthHandler = {
    get_auth = 'fun(name: string): {password: string, privileges: table<string, boolean>, last_login?: integer}?',
    create_auth = 'fun(name: string, password: string)',
    delete_auth = 'fun(name: string): boolean',
    set_password = 'fun(name: string, password: string)',
    set_privileges = 'fun(name: string, privileges: table<string, boolean>)',
    reload = 'fun(): boolean',
    record_login = 'fun(name: string)',
    iterate = 'fun(): fun(): string?',
  },
}
local particle = {
  pos = 'luanti.Pos|table|number',
  velocity = 'luanti.Pos',
  acceleration = 'luanti.Pos',
  size = 'number|table',
  expirationtime = 'number',
  texture = 'string|table',
  animation = 'luanti.TileAnimation',
  node = 'luanti.Node',
  drag = 'luanti.Pos|table',
  jitter = 'table',
  bounce = 'table',
  time = 'number',
  attached = 'ObjectRef',
}
for _, key in ipairs { 'minpos', 'maxpos', 'minvel', 'maxvel', 'minacc', 'maxacc' } do
  particle[key] = 'luanti.Pos'
end
for _, key in ipairs { 'minexptime', 'maxexptime', 'minsize', 'maxsize' } do
  particle[key] = 'number'
end
M.fields.ParticleDef, M.fields.ParticleSpawnerDef = particle, particle

---Types for parameters by their name, for functions newer than signatures.lua.
M.param_types = {
  pos = 'luanti.Pos',
  pos1 = 'luanti.Pos',
  pos2 = 'luanti.Pos',
  p1 = 'luanti.Pos',
  p2 = 'luanti.Pos',
  minp = 'luanti.Pos',
  maxp = 'luanti.Pos',
  dir = 'luanti.Pos',
  node = 'luanti.Node',
  name = 'string',
  player_name = 'string',
  playername = 'string',
  modname = 'string',
  str = 'string',
  string = 'string',
  text = 'string',
  message = 'string',
  path = 'string',
  key = 'string',
  formspec = 'string',
  player = 'ObjectRef',
  placer = 'ObjectRef',
  digger = 'ObjectRef',
  puncher = 'ObjectRef',
  clicker = 'ObjectRef',
  user = 'ObjectRef',
  itemstack = 'ItemStack',
  stack = 'luanti.ItemStackLike',
  item = 'luanti.ItemStackLike',
  pointed_thing = 'luanti.PointedThing',
  param2 = 'integer',
  count = 'integer',
  id = 'integer',
  func = 'function',
  callback = 'function',
}

return M
