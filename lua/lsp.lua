local remote = vim.env.SSH_CONNECTION ~= nil

local servers = {
  bashls = {
    -- bashls reparses the whole file on every edit and its memory grows with file size
    -- (~200MB at 90KB, 500MB+ at 300KB), so on remote hosts skip it for scripts over 50KB.
    -- Shellcheck only runs through bashls, so this turns it off for those files too.
    root_dir = remote and function(bufnr, on_dir)
      local stat = vim.uv.fs_stat(vim.api.nvim_buf_get_name(bufnr))
      if not stat or stat.size <= 10 * 1024 then
        on_dir(vim.fs.root(bufnr, '.git'))
      end
    end or nil,
    settings = {
      bashIde = {
        includeAllWorkspaceSymbols = true,
        -- On remote hosts don't parse sibling scripts in the background: they may be the big ones.
        backgroundAnalysisMaxFiles = remote and 0 or nil,
      },
    },
  },
  clangd = {},
  gopls = {},
  intelephense = {
    init_options = { licenceKey = '~/.config/intelephense' },
    settings = { intelephense = { format = { enable = false } } },
    root_markers = { 'composer.json', '.git', '.svn' },
  },
  jsonls = {},
  lua_ls = {
    settings = {
      Lua = {
        runtime = { version = 'LuaJIT' },
        completion = { callSnippet = 'Replace' },
        workspace = { library = { vim.env.VIMRUNTIME .. '/lua', '${3rd}/luv/library' }, checkThirdParty = false },
      },
    },
  },
  perlnavigator = {},
  ruff = {},
  rust_analyzer = {},
  ty = {},
  ts_ls = {},
  yamlls = {
    settings = {
      yaml = {
        validate = true,
        format = { enable = false },
        hover = true,
        schemaStore = { enable = true, url = 'https://www.schemastore.org/api/json/catalog.json' },
      },
    },
  },
}

local mason_packages = {
  'bash-language-server',
  'clangd',
  'gopls',
  'intelephense',
  'json-lsp',
  'lua-language-server',
  'perlnavigator',
  'ruff',
  'ty',
  'typescript-language-server',
  'yaml-language-server',
  'stylua',
  'goimports',
  'delve',
  'debugpy',
}

require('mason').setup()
require('mason-registry').refresh(function()
  local registry = require 'mason-registry'
  for _, name in ipairs(mason_packages) do
    local ok, pkg = pcall(registry.get_package, name)
    if ok and not pkg:is_installed() then
      vim.notify('Mason: installing ' .. name)
      pkg:install()
    end
  end
end)

for name, config in pairs(servers) do
  vim.lsp.config(name, config)
end
vim.lsp.enable(vim.tbl_keys(servers))
vim.lsp.enable 'sourcekit'

vim.api.nvim_create_user_command('LspInfo', 'checkhealth vim.lsp', {})
vim.api.nvim_create_user_command('LspLog', function()
  vim.cmd.edit(vim.lsp.log.get_filename())
end, {})

vim.api.nvim_create_autocmd('LspAttach', {
  group = vim.api.nvim_create_augroup('lsp-attach', { clear = true }),
  callback = function(ev)
    local client = assert(vim.lsp.get_client_by_id(ev.data.client_id))
    local function map(keys, func, desc, mode)
      vim.keymap.set(mode or 'n', keys, func, { buffer = ev.buf, desc = 'LSP: ' .. desc })
    end

    local picker = Snacks.picker
    map('gd', picker.lsp_definitions, 'Goto definition')
    map('gD', picker.lsp_declarations, 'Goto declaration')
    map('gR', picker.lsp_references, 'References (picker)')
    map('gI', picker.lsp_implementations, 'Goto implementation')
    map('gT', picker.lsp_type_definitions, 'Goto type definition')
    map('<leader>ss', picker.lsp_symbols, 'Document symbols')
    map('<leader>sS', picker.lsp_workspace_symbols, 'Workspace symbols')
    map('<leader>rn', vim.lsp.buf.rename, 'Rename')
    map('<leader>ca', vim.lsp.buf.code_action, 'Code action', { 'n', 'x' })

    if client:supports_method 'textDocument/completion' then
      -- Servers only advertise a few trigger characters (gopls: just '.'), so also
      -- trigger on identifier characters to get as-you-type completion like nvim-cmp.
      -- Only fires when the menu is closed; native fuzzy filtering handles the rest.
      local provider = client.server_capabilities.completionProvider
      local triggers = provider.triggerCharacters or {}
      if not vim.list_contains(triggers, 'a') then
        for c in ('abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_'):gmatch '.' do
          table.insert(triggers, c)
        end
        provider.triggerCharacters = triggers
      end
      vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
    end
  end,
})

vim.keymap.set('i', '<CR>', function()
  if vim.fn.pumvisible() == 1 and vim.fn.complete_info({ 'selected' }).selected ~= -1 then
    return vim.keycode '<C-y>'
  end
  return MiniPairs.cr()
end, { expr = true, replace_keycodes = false })
