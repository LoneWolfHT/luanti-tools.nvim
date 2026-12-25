-- Docs in the layout of Luanti's, for specs that must not need the network.
local api = [=[
Luanti Lua Modding API Reference
================================

Formspec
========

Elements
--------

### `label[<X>,<Y>;<label>]`

* Shows a label.

### `button[<X>,<Y>;<W>,<H>;<name>;<label>]`

* Shows a button.

Texture modifiers
=================

#### `[colorize:<color>:<ratio>`

Colorizes the texture.

`core` namespace reference
==========================

* `core.get_node(pos)`: returns a node
    * Never returns `nil`.
* `core.get_modpath(modname)`: returns a path
* `core.long_one(first,
  second)`: goes over two lines
* `core.old_thing()`: **Deprecated**, use `core.get_node`

`core.get_inventory(location)`: returns an `InvRef`

Class reference
===============

`ObjectRef`
-----------

* `get_pos()`: returns the position
* `set_hp(hp, reason)`: sets the health

`InvRef`
--------

* `get_pos()`: made up, for a name that two classes have

Definition tables
=================

Node definition
---------------

Used by `core.register_node`.

```lua
{
    drawtype = "normal",
    -- See "Node drawtypes"

    visual_scale = 1.0,
    -- Bigger or smaller

    on_rightclick = function(pos, node, clicker, itemstack, pointed_thing),
    -- When it is clicked
}
```
]=]
local settingtypes = [=[
[Client]
#    How fast you walk.
movement_speed (Walking speed (nodes)) [client] float 4.0 0.0 10.0
name (Player name) [client] string
mode (Mode) enum fast fast,slow
fly (Fly) bool false
count (Count) int 3 1 5
]=]

---Pretend that a version was downloaded.
return function(version)
  local dir = vim.fn.stdpath 'data' .. '/luanti-tools/docs'
  local util = require 'luanti-tools.util'
  util.write(dir .. '/releases.json', vim.json.encode { version })
  util.write(('%s/%s/lua_api.md'):format(dir, version), api)
  util.write(('%s/%s/settingtypes.txt'):format(dir, version), settingtypes)
  return api
end
