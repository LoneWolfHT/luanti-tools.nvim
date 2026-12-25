local M = {}

function M.check()
  local docs = require 'luanti-tools.docs'
  local flint = require 'luanti-tools.flint'
  local projects = require 'luanti-tools.project'
  local run = require 'luanti-tools.run'
  local health = vim.health

  health.start 'luanti-tools.nvim'
  if vim.fn.has 'nvim-0.12' == 1 then
    health.ok 'Neovim >= 0.12'
  else
    health.error 'Neovim 0.12 or newer is needed'
  end
  if vim.fn.executable 'curl' == 1 then
    health.ok 'curl downloads docs and Flint'
  else
    health.warn 'curl is missing: docs and Flint cannot be downloaded'
  end
  local bin = flint.find_bin()
  if bin then
    local res = vim.system({ bin, 'version' }, { text = true }):wait(5000)
    health.ok(('flint %s: %s'):format(vim.trim(res.stdout or '?'), bin))
  else
    health.warn('flint is missing: no linting, formatting, converting and schematics', { ':Luanti install-flint' })
  end
  local luanti = run.find_bin()
  if luanti then
    health.ok('Luanti: ' .. luanti)
  else
    health.warn('Luanti is missing: projects cannot be run', { 'set `run.bin`' })
  end
  if vim.treesitter.language.add 'lua' then
    health.ok 'treesitter parser for Lua, used to highlight formspecs'
  else
    health.warn 'the treesitter parser for Lua is missing: formspecs are not highlighted'
  end

  health.start 'Current project'
  local project = projects.current()
  if not project then return health.info 'none' end
  health.info(('%s `%s` in %s'):format(project.kind, project.name, project.root))
  local version = docs.version(project)
  if version and docs.has(version) then
    health.ok(('docs of %s (wanted: %s)'):format(version, docs.wanted(project)))
  else
    health.warn(('the docs of %s are not downloaded'):format(version or docs.wanted(project)), { ':Luanti docs-update' })
  end
  for root, library in pairs(require('luanti-tools.lua_ls').active()) do
    health.ok(('lua_ls in %s uses %s'):format(root, table.concat(library, ', ')))
  end
end

return M
