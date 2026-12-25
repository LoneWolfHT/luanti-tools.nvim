local M = {}

local function lazy(module, name)
  return function(...) return require('luanti-tools.' .. module)[name](...) end
end

local function staged(command)
  return function(args) require('luanti-tools.staged').run({ command }, { whole = args[1] == 'project' }) end
end

local function files(lead) return vim.fn.getcompletion(lead, 'file') end
local function versions()
  local out = { 'default', 'latest', 'master', 'local' }
  return vim.list_extend(out, require('luanti-tools.docs').releases())
end
local function scopes() return { 'project' } end

---@type table<string, {run: fun(args: string[]), complete?: fun(lead: string, args: string[]): string[], desc: string}>
M.commands = {
  docs = {
    desc = 'search the Lua API docs',
    run = function(args) require('luanti-tools.docs').search(args[1] and table.concat(args, ' ')) end,
  },
  lookup = {
    desc = 'docs of the name under the cursor, or of [name]',
    run = function(args) require('luanti-tools.docs').lookup(args[1]) end,
  },
  ['docs-version'] = {
    desc = 'choose the version of docs and types for this project',
    run = function(args) require('luanti-tools.docs').select_version(args[1]) end,
    complete = versions,
  },
  ['docs-update'] = { desc = 'download the docs again', run = function() require('luanti-tools.docs').update() end },
  items = {
    desc = 'jump to a registered item',
    run = function()
      local project = require('luanti-tools.project').current()
      if not project then return require('luanti-tools.util').warn 'not in a Luanti project' end
      require('luanti-tools.picker').pick({ title = 'Items of ' .. project.name, items = require('luanti-tools.index').items_for_picker(project) }, function(item)
        vim.cmd("normal! m'")
        vim.cmd('edit ' .. vim.fn.fnameescape(item.path))
        vim.api.nvim_win_set_cursor(0, { math.min(item.line, vim.api.nvim_buf_line_count(0)), 0 })
      end)
    end,
  },
  preview = { desc = 'show the texture under the cursor', run = function() require('luanti-tools.preview').show() end },
  lint = { desc = 'lint the project into the quickfix list', run = function() require('luanti-tools.flint').lint_project() end },
  format = {
    desc = 'format this file, or the whole [project] after a preview',
    run = function(args)
      if args[1] == 'project' then return require('luanti-tools.staged').run({ 'format' }, { whole = true }) end
      require('luanti-tools.flint').format_buffer()
    end,
    complete = scopes,
  },
  modernize = { desc = 'replace outdated code in this mod or the [project]', run = staged 'modernize', complete = scopes },
  generate = { desc = 'update translation templates, versions and so on', run = staged 'generate', complete = scopes },
  convert = {
    desc = 'convert models, schematics and translations',
    run = function(args) require('luanti-tools.flint').convert_command(args) end,
    complete = files,
  },
  ['install-flint'] = { desc = 'download or update flint', run = function() require('luanti-tools.flint').install() end },
  run = { desc = 'start the project in Luanti', run = function() require('luanti-tools.run').start() end },
  server = { desc = 'start the project in a server without a window', run = function() require('luanti-tools.run').start { server = true } end },
  stop = { desc = 'stop Luanti', run = function() require('luanti-tools.run').stop() end },
  restart = { desc = 'start Luanti again', run = lazy('run', 'restart') },
  errors = { desc = 'Lua errors of the last run as a quickfix list', run = lazy('run', 'errors') },
  log = { desc = 'show the log', run = function() require('luanti-tools.log').show() end },
  new = {
    desc = 'create a mod, modpack, game or texture_pack',
    run = function(args) require('luanti-tools.scaffold').new(args[1], args[2]) end,
    complete = function(lead, args)
      if #args > 1 then return files(lead) end
      return require('luanti-tools.scaffold').kinds
    end,
  },
}

function M.command(args)
  local name = table.remove(args, 1)
  if not name then
    local list = vim.tbl_keys(M.commands)
    table.sort(list)
    return vim.ui.select(list, {
      prompt = 'Luanti',
      format_item = function(item) return ('%s: %s'):format(item, M.commands[item].desc) end,
    }, function(choice)
      if choice then M.commands[choice].run {} end
    end)
  end
  if not M.commands[name] then return require('luanti-tools.util').err('there is no `:Luanti ' .. name .. '`') end
  M.commands[name].run(args)
end

---@param lead string
---@param line string
function M.complete(lead, line, position)
  local words = vim.split(line:sub(1, position):gsub('^.-Luanti%s+', ''), '%s+')
  local list
  if #words <= 1 then
    list = vim.tbl_keys(M.commands)
    table.sort(list)
  else
    local command = M.commands[words[1]]
    list = command and command.complete and command.complete(lead, vim.list_slice(words, 2)) or {}
  end
  return vim.tbl_filter(function(item) return vim.startswith(item, lead) end, list)
end

---@param opts? luanti-tools.Config
function M.setup(opts)
  require('luanti-tools.config').setup(opts)
  for _, module in ipairs { 'flint', 'formspec', 'lua_ls', 'preview', 'run', 'schematic', 'server' } do
    require('luanti-tools.' .. module).setup()
  end
  vim.api.nvim_create_user_command('Luanti', function(args) M.command(args.fargs) end, { nargs = '*', complete = M.complete, desc = 'Tools for Luanti projects' })
end

return M
