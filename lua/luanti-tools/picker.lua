-- A list to choose from: telescope if it is installed, vim.ui.select otherwise.
local M = {}

---@class luanti-tools.PickItem
---@field text string
---@field note? string
---@field path? string
---@field line? integer

---@param opts {title: string, items: luanti-tools.PickItem[], query?: string, filetype?: string}
---@param on_choice fun(item: luanti-tools.PickItem)
function M.pick(opts, on_choice)
  if #opts.items == 0 then return require('luanti-tools.util').notify('nothing found for ' .. opts.title) end
  local ok, pickers = pcall(require, 'telescope.pickers')
  if not ok then
    local items = opts.items
    if opts.query and opts.query ~= '' then
      items = vim.fn.matchfuzzy(items, opts.query, { key = 'text' })
      if #items == 0 then items = opts.items end
    end
    return vim.ui.select(items, {
      prompt = opts.title,
      format_item = function(item) return item.note and ('%s  (%s)'):format(item.text, item.note) or item.text end,
    }, function(item)
      if item then on_choice(item) end
    end)
  end

  local conf = require('telescope.config').values
  local displayer = require('telescope.pickers.entry_display').create { separator = '  ', items = { { width = 0.7 }, { remaining = true } } }
  pickers
    .new({}, {
      prompt_title = opts.title,
      default_text = opts.query,
      finder = require('telescope.finders').new_table {
        results = opts.items,
        entry_maker = function(item)
          return {
            value = item,
            ordinal = item.text .. ' ' .. (item.note or ''),
            display = function() return displayer { item.text, { item.note or '', 'TelescopeResultsComment' } } end,
            filename = item.path,
            path = item.path,
            lnum = item.line,
          }
        end,
      },
      sorter = conf.generic_sorter {},
      previewer = opts.items[1].path and conf.grep_previewer {} or nil,
      attach_mappings = function(bufnr)
        local actions = require 'telescope.actions'
        actions.select_default:replace(function()
          local entry = require('telescope.actions.state').get_selected_entry()
          actions.close(bufnr)
          if entry then on_choice(entry.value) end
        end)
        return true
      end,
    })
    :find()
end

return M
