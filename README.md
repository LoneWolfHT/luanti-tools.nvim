# luanti-tools.nvim

> **AI-written**, like the code it describes.

Tools for [Luanti](https://www.luanti.org) mods, games, modpacks, texture packs and their configuration files.

- **Types for the Lua API** in lua_ls, made from the docs of the Luanti version you choose (5.0 and newer), with the code of the mods you depend on
- **Docs**: search them, or jump to the name under the cursor
- **Names**: completion, hover and go to definition for items, textures, sounds, models, groups, settings and mods
- **Formspecs**: highlighted in Lua strings, with completion of elements and their docs
- **[Flint](https://docs.luanti.org/for-creators/flint/)**: lints on save, formats, and modernizes and generates files after showing you a diff
- **Schematics**: edit `.mts` files as text
- **Textures**: previews in any terminal, including `^` overlays
- **Running**: start the project in a world of its own, get Lua errors in the quickfix list and follow the log
- **Configuration**: highlighting and completion for `mod.conf` and the like, `settingtypes.txt` and `minetest.conf`

## Setup

Needs Neovim 0.12, `curl`, and the treesitter parser for Lua (comes with Neovim).

```lua
vim.pack.add { 'https://github.com/LoneWolfHT/luanti-tools.nvim' }
require('luanti-tools').setup {}
```

`:Luanti install-flint` downloads Flint unless it is on your `PATH`. See `:help luanti-tools` for the options and commands, and `:checkhealth luanti-tools` when something is missing.

To format with Flint through conform.nvim:

```lua
require('conform').setup {
  formatters = { flint = require('luanti-tools.flint').conform },
  formatters_by_ft = {
    lua = function(buf) return require('luanti-tools.flint').can_format(buf) and { 'flint' } or { 'stylua' } end,
  },
}
```

## Development

`sh tests/run.sh` runs the specs, `sh tests/run.sh server` one of them.
`scripts/since.lua` updates the list of versions in which functions were added.
