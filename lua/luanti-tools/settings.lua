-- Reads settingtypes.txt files.
local util = require 'luanti-tools.util'

local M = {}

---@class luanti-tools.Setting
---@field name string
---@field title string
---@field type string
---@field default string
---@field args string what follows the default: limits or possible values
---@field text string the comment above it
---@field path string
---@field line integer

---@param text string
---@param path string
---@return luanti-tools.Setting[]
function M.parse(text, path)
  local out, comment, number = {}, {}, 0
  for line in (text .. '\n'):gmatch '(.-)\r?\n' do
    number = number + 1
    if line:match '^#' then
      comment[#comment + 1] = line:gsub('^#%s?', '')
    else
      local name, rest = line:match '^([%w_.%-]+)%s+(%(.+)$'
      if name then
        -- Titles may contain brackets, so the type is found by its name.
        local title, kind, args = rest:match '^(%b())%s+(%l[%w_]*)%s*(.*)$'
        if not title then
          title, kind, args = rest:match '^(%b())%s+%[[%w_]+%]%s+(%l[%w_]*)%s*(.*)$'
        end
        if title then
          local default, more = args, ''
          if kind == 'int' or kind == 'float' or kind == 'enum' or kind == 'flags' then
            default, more = args:match '^(%S*)%s*(.*)$'
            -- An enum's default may be empty: `enum  a,b`.
            if kind == 'enum' and more == '' and default:find(',', 1, true) then
              default, more = '', default
            end
          end
          out[#out + 1] = { name = name, title = title:sub(2, -2), type = kind, default = default, args = more, text = table.concat(comment, '\n'), path = path, line = number }
        end
      end
      comment = {}
    end
  end
  return out
end

---@param path string
function M.read(path)
  local text = util.read(path)
  return text and M.parse(text, path) or {}
end

---Values that can be typed for a setting.
---@param setting luanti-tools.Setting
---@return string[]
function M.values(setting)
  if setting.type == 'bool' then return { 'true', 'false' } end
  if setting.type == 'enum' or setting.type == 'flags' then return vim.split(setting.args, ',', { plain = true, trimempty = true }) end
  return setting.default ~= '' and { setting.default } or {}
end

---What is wrong with a value, or nil.
---@param setting luanti-tools.Setting
---@param value string
---@return string?
function M.check(setting, value)
  if value == '' then return nil end
  if setting.type == 'int' or setting.type == 'float' then
    local number = tonumber(value)
    if not number then return ('should be %s'):format(setting.type == 'int' and 'a whole number' or 'a number') end
    if setting.type == 'int' and number % 1 ~= 0 then return 'should be a whole number' end
    local low, high = setting.args:match '^(%S+)%s*(%S*)'
    if tonumber(low) and number < tonumber(low) then return 'should be at least ' .. low end
    if tonumber(high) and number > tonumber(high) then return 'should be at most ' .. high end
  elseif setting.type == 'bool' then
    if not vim.list_contains({ 'true', 'false', 'yes', 'no', 'on', 'off', '1', '0' }, value:lower()) then return 'should be true or false' end
  elseif setting.type == 'enum' then
    local values = M.values(setting)
    if #values > 0 and not vim.list_contains(values, value) then return 'should be one of: ' .. table.concat(values, ', ') end
  end
end

---@param setting luanti-tools.Setting
function M.describe(setting)
  local lines = { ('**%s** `%s`'):format(setting.title, setting.name), '' }
  if setting.text ~= '' then vim.list_extend(lines, { setting.text, '' }) end
  lines[#lines + 1] = ('%s, default `%s`%s'):format(setting.type, setting.default, setting.args ~= '' and ' (' .. setting.args .. ')' or '')
  return table.concat(lines, '\n')
end

return M
