local projects = {
  '~/Repos/*',
  '~/Personal/home/*',
  '~/Personal/money/*',
  '~/Personal/alerts/*',
  '~/Personal/*',
  '~/.config/*',
  '~/roles/*',
  '~/svn/tags/*',
  '~/svn/migrations/*',
}

require('neovim-project').setup {
  projects = projects,
  picker = { type = 'snacks' },
  last_session_on_startup = false,
  dashboard_mode = false,
}

vim.keymap.set({ 'n', 'x' }, '<leader>op', '<cmd>NeovimProjectDiscover<CR>', { desc = 'Open project' })
vim.keymap.set('n', '<leader>oh', '<cmd>NeovimProjectHistory<CR>', { desc = 'Open recent project' })

local function project_root(dir)
  local root = nil
  for _, pattern in ipairs(projects) do
    for _, candidate in ipairs(vim.fn.glob(pattern, false, true)) do
      if vim.fs.relpath(candidate, dir) and vim.fn.isdirectory(candidate) == 1 then
        if not root or #candidate > #root then
          root = candidate
        end
      end
    end
  end
  return root
end

local function shadafile(dir)
  local root = project_root(dir)
  if not root then
    return ''
  end
  local base = vim.fn.stdpath 'state' .. '/shada/projects'
  vim.fn.mkdir(base, 'p')
  return base .. '/' .. root:gsub('/', '%%') .. '.shada'
end

vim.o.shadafile = shadafile(vim.fn.getcwd())

local group = vim.api.nvim_create_augroup('project-shada', { clear = true })

vim.api.nvim_create_autocmd('DirChangedPre', {
  group = group,
  pattern = 'global',
  callback = function()
    vim.cmd 'wshada'
  end,
})

vim.api.nvim_create_autocmd('DirChanged', {
  group = group,
  pattern = 'global',
  callback = function()
    local file = shadafile(vim.v.event.cwd)
    if file == vim.o.shadafile then
      return
    end
    vim.o.shadafile = file

    for _, win in ipairs(vim.api.nvim_list_wins()) do
      vim.api.nvim_win_call(win, function()
        vim.cmd.clearjumps()
      end)
    end
    for _, hist in ipairs { 'cmd', 'search', 'expr', 'input', 'debug' } do
      vim.fn.histdel(hist)
    end
    for c in ('abcdefghijklmnopqrstuvwxyz0123456789-'):gmatch '.' do
      vim.fn.setreg(c, {})
    end
    vim.cmd 'delmarks A-Z0-9'
    vim.v.oldfiles = {}

    pcall(vim.cmd, 'rshada!')
  end,
})

-- Project server: every nvim started inside a project listens on a socket
-- named after the project root, so tools started outside of nvim (lazygit via
-- bin/nvim-project-edit) can hand files back to the instance that owns the
-- project.
local function server_path(dir)
  dir = vim.uv.fs_realpath(dir) or dir
  local key = vim.fs.root(dir, '.git') or project_root(dir) or dir
  key = vim.uv.fs_realpath(key) or key
  local base = vim.fn.stdpath 'state' .. '/servers'
  vim.fn.mkdir(base, 'p')
  return base .. '/' .. vim.fn.sha256(key):sub(1, 16) .. '.sock'
end

local project_server -- socket this instance currently serves, if any

local function serve_project(dir)
  local sock = server_path(dir)
  if sock == project_server then
    return
  end
  if project_server then
    pcall(vim.fn.serverstop, project_server)
    project_server = nil
  end
  local ok, chan = pcall(vim.fn.sockconnect, 'pipe', sock, { rpc = true })
  if ok and chan > 0 then
    vim.fn.chanclose(chan)
    return
  end
  vim.fn.delete(sock)
  if pcall(vim.fn.serverstart, sock) then
    project_server = sock
  end
end

vim.api.nvim_create_autocmd('VimEnter', {
  group = group,
  callback = function()
    if vim.env.NVIM or #vim.api.nvim_list_uis() == 0 then
      return
    end
    serve_project(vim.fn.getcwd())
    vim.api.nvim_create_autocmd('DirChanged', {
      group = group,
      pattern = 'global',
      callback = function()
        serve_project(vim.v.event.cwd)
      end,
    })
  end,
})
