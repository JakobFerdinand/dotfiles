return {
  'sindrets/diffview.nvim',
  dependencies = { 'nvim-lua/plenary.nvim' },
  config = function()
    local diffview = require 'diffview'
    local actions = require 'diffview.actions'
    local JobStatus = require('diffview.vcs.utils').JobStatus

    local refresh_watchers = {}
    local refresh_pending = {}

    local function attach_snapshot(buf)
      local uri = vim.api.nvim_buf_get_name(buf)
      if not uri:match '^diffview://.*%.cs$' then
        return
      end

      -- Keep historical documents separate from the working solution.
      vim.lsp.start({
        name = 'roslyn-diffview',
        cmd = vim.lsp.config.roslyn.cmd,
        root_dir = vim.fn.getcwd(),
        on_attach = function(client, snapshot)
          vim.keymap.set('n', 'grd', function()
            local win = vim.api.nvim_get_current_win()
            local params = vim.lsp.util.make_position_params(win, client.offset_encoding)
            client:request('textDocument/definition', params, function(err, result)
              if vim.api.nvim_get_current_win() ~= win or vim.api.nvim_get_current_buf() ~= snapshot then
                return
              end
              local location = result and result[1]
              -- Roslyn lowercases the drive letter in Diffview URIs.
              if not location or location.uri:lower() ~= params.textDocument.uri:lower() then
                vim.notify(err and err.message or 'No definition in this snapshot', vim.log.levels.INFO)
                return
              end
              local pos = location.range.start
              local line = vim.api.nvim_buf_get_lines(snapshot, pos.line, pos.line + 1, false)[1]
              vim.cmd "normal! m'"
              vim.api.nvim_win_set_cursor(win, { pos.line + 1, vim.str_byteindex(line, client.offset_encoding, pos.character) })
              vim.cmd 'normal! zv'
            end, snapshot)
          end, { buffer = snapshot, desc = 'Go to definition in this snapshot' })
        end,
      }, { bufnr = buf })
    end

    local function refresh_file_history(view)
      view.panel:update_entries(function(_, status)
        if status >= JobStatus.ERROR then
          return
        end
        if not view:cur_file() then
          view:next_item()
        end
      end)
    end

    diffview.setup {
      use_icons = true,
      enhanced_diff_hl = true,
      keymaps = {
        file_history_panel = {
          { 'n', 'R', actions.refresh_files, { desc = 'Refresh file history' } },
        },
        view = {
          { 'n', 'R', actions.refresh_files, { desc = 'Refresh file history' } },
        },
      },
      hooks = {
        diff_buf_read = vim.g.dotnet and attach_snapshot or nil,
        diff_buf_win_enter = function(_, win)
          -- Keep corresponding diff lines at the same screen height.
          vim.wo[win].wrap = false
          vim.api.nvim_win_call(win, function()
            vim.opt_local.fillchars:append { diff = ' ' }
          end)
        end,
        view_opened = function(view)
          if view.class:name() ~= 'FileHistoryView' then
            return
          end
          local head_log = view.adapter.ctx.dir .. '/logs/HEAD'
          if not vim.uv.fs_stat(head_log) then
            return
          end
          local watcher = vim.uv.new_fs_poll()
          watcher:start(
            head_log,
            1000,
            vim.schedule_wrap(function(err)
              if err then
                return
              end
              if view:is_cur_tabpage() then
                refresh_file_history(view)
              else
                refresh_pending[view] = true
              end
            end)
          )
          refresh_watchers[view] = watcher
        end,
        view_enter = function(view)
          if refresh_pending[view] then
            refresh_pending[view] = nil
            refresh_file_history(view)
          end
        end,
        view_closed = function(view)
          local watcher = refresh_watchers[view]
          if watcher then
            watcher:stop()
          end
          refresh_watchers[view] = nil
          refresh_pending[view] = nil
        end,
      },
      view = {
        merge_tool = {
          layout = 'diff4_mixed',
          --[[
                ┌────┬────┬────┐
                │ A  │ D  │ C  │
                │    │    │    │
                ├────┴────┴────┤
                │      B       │
                │              │
                └──────────────┘
		]]
          --
          disable_diagnostics = true,
        },
      },
      file_panel = {
        win_config = { position = 'left', width = 35 },
      },
    }

    -- Optional keymaps
    vim.keymap.set('n', '<leader>do', '<cmd>DiffviewOpen<cr>', { desc = 'Open diffview' })
    vim.keymap.set('n', '<leader>dh', '<cmd>DiffviewFileHistory<cr>', { desc = 'Open diffview history' })
    vim.keymap.set('n', '<leader>dc', '<cmd>DiffviewClose<cr>', { desc = 'Close diffview' })
  end,
}
