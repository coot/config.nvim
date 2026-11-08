-- :tselect via Telescope, with the highlights of the old print_tag_list().
local default_select = vim.ui.select
vim.ui.select = function(items, opts, on_choice)
  if opts.kind ~= 'tag' then
    return default_select(items, opts, on_choice)
  end
  local actions = require('telescope.actions')
  local state = require('telescope.actions.state')

  local function pad(s, width)
    return s .. (' '):rep(width - vim.api.nvim_strwidth(s))
  end
  -- "#{lnum}" from a numeric cmd or a "line:" field, else "#/{pattern}/" from a search cmd.
  local function location(m)
    local lnum = m.cmd:match('^%d+$') or (m.extra and m.extra:match('%f[%w]line:(%d+)'))
    if lnum then
      return '#' .. lnum
    elseif m.cmd:match('^[/?]') then
      return '#' .. m.cmd
    end
    return ''
  end
  -- Column widths: just wide enough for the widest value, plus one space.
  local prilen, kindlen, taglen = 0, 0, 0
  local cur -- index of the current tag match, if any
  for i, m in ipairs(items) do
    prilen = math.max(prilen, vim.api.nvim_strwidth(m.pri) + 1)
    kindlen = math.max(kindlen, m.kind and vim.api.nvim_strwidth(m.kind) + 1 or 0)
    taglen = math.max(taglen, vim.api.nvim_strwidth(m.tag) + 1)
    if m.cur then
      cur = i
    end
  end

  local done = false
  require('telescope.pickers')
    -- No current tag: the top row, i.e. the last match (results are listed bottom-up).
    .new({ default_selection_index = cur or #items }, {
      prompt_title = opts.prompt,
      finder = require('telescope.finders').new_table({
        results = items,
        entry_maker = function(m)
          return {
            value = m,
            -- Match on everything shown: kind, tag, file and the extra fields.
            ordinal = table.concat({ m.kind or '', m.tag, m.file, m.extra or '' }, ' '),
            display = function()
              local head = pad(m.pri, prilen) .. pad(m.kind or '', kindlen)
              local tag = pad(m.tag, taglen)
              local s = head .. tag .. m.file
              local hl = {
                { { #head, #head + #m.tag }, 'Title' },
                { { #head + #tag, #s }, 'Directory' },
              } 
              local loc = location(m)
              hl[#hl + 1] = { { #s, #s + #loc }, 'Number' }
              s = s .. loc
              if m.extra then
                hl[#hl + 1] = { { #s + 1, #s + 1 + #m.extra }, 'ModeMsg' }
                s = s .. ' ' .. m.extra
              end 
              return s, hl
            end,
          } 
        end,
      }),
      sorter = require('telescope.config').values.generic_sorter({}),
      -- Results are one line each, so show the full (uncropped) entry here.
      previewer = require('telescope.previewers').new_buffer_previewer({
        title = 'Tag',
        define_preview = function(self, entry)
          local m = entry.value
          local lines = { 'tag:  ' .. m.tag, 'file: ' .. m.file, 'cmd:  ' .. m.cmd }
          if m.extra then
            -- One field per line; split before each "name:" so values may contain spaces.
            local fields = m.extra:gsub(' (%w+:)', '\n%1')
            vim.list_extend(lines, vim.split(fields, '\n'))
          end
          vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, lines)
          vim.wo[self.state.winid].wrap = true
        end,
      }),
      attach_mappings = function(bufnr)
        actions.select_default:replace(function()
          local entry = state.get_selected_entry()
          done = true -- before close(), so the cancel hook below does not fire
          actions.close(bufnr)
          if entry then
            on_choice(entry.value, entry.index)
          else
            on_choice(nil, nil)
          end
        end)
        actions.close:enhance({
          post = function()
            if not done then
              done = true
              on_choice(nil, nil)
            end
          end,
        })
        return true
      end,
    })
    :find()
end
