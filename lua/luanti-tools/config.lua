local M = {}

---@class luanti-tools.Config
M.defaults = {
  docs = {
    -- Version of the docs and type definitions: 'latest', a release such as
    -- '5.12.0', 'master', or 'local' for those next to `run.bin`.
    -- `:Luanti docs-version` picks another one for a single project.
    version = 'latest',
    auto_download = true, -- fetch them from GitHub when they are first needed
  },
  lua_ls = {
    enable = true, -- give lua_ls the type definitions in Luanti projects
    -- Settings for lua_ls in Luanti projects, merged over the defaults.
    settings = {},
  },
  flint = {
    bin = nil, -- path; default: `flint` on PATH, or the one from `:Luanti install-flint`
    lint = true, -- lint a mod when one of its files is opened or saved
    -- Severity of single lints: a vim.diagnostic.severity, or false to hide them.
    severity = { luanti_minetest_global = vim.diagnostic.severity.HINT },
  },
  formspec = { highlight = true },
  preview = {
    images = true, -- show image files as pictures when opened in a Luanti project
    max_width = 64, -- in pixels; bigger pictures are scaled down
  },
  schematics = true, -- edit .mts files as text (needs flint)
  run = {
    bin = nil, -- path; default: `luanti` or `minetest` on PATH
    game = nil, -- game to test mods and texture packs in; default: devtest or minetest_game
    args = {}, -- extra arguments for every start
    open_quickfix = true, -- when a run has Lua errors
  },
  -- Folders with more mods, to find dependencies in.
  mod_paths = {},
}

M.options = vim.deepcopy(M.defaults)

function M.setup(opts) M.options = vim.tbl_deep_extend('force', vim.deepcopy(M.defaults), opts or {}) end

return M
