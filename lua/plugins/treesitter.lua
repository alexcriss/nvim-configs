local ts = require 'nvim-treesitter'

ts.setup {}

local languages = {
  'bash',
  'c',
  'css',
  'diff',
  'dockerfile',
  'git_config',
  'git_rebase',
  'gitcommit',
  'gitignore',
  'go',
  'gomod',
  'gotmpl',
  'gosum',
  'gowork',
  'hcl',
  'html',
  'javascript',
  'json',
  'lua',
  'luadoc',
  'make',
  'markdown',
  'markdown_inline',
  'nginx',
  'perl',
  'php',
  'python',
  'query',
  'regex',
  'sql',
  'terraform',
  'toml',
  'tsx',
  'typescript',
  'vim',
  'vimdoc',
  'yaml',
}

ts.install(languages)

-- Go templates wrapping another language: foo.yaml.tmpl, foo.conf.tmpl, ...
-- The buffer is parsed as gotmpl and the text between actions is injected as
-- the host language (after/queries/gotmpl/injections.scm).
local tmpl_hosts = { yaml = 'yaml', yml = 'yaml', conf = 'nginx', json = 'json', toml = 'toml', sh = 'bash' }

vim.filetype.add {
  pattern = {
    ['.*%.(%w+)%.tmpl'] = function(_, _, ext)
      return tmpl_hosts[ext] and 'gotmpl' or nil
    end,
  },
}

vim.treesitter.query.add_directive('inject-tmpl-host!', function(_, _, source, _, metadata)
  if type(source) ~= 'number' then
    return
  end
  local ext = vim.api.nvim_buf_get_name(source):match '%.(%w+)%.tmpl$'
  metadata['injection.language'] = tmpl_hosts[ext]
end, { force = true })

local no_indent = { ruby = true, php = true, perl = true, rust = true }

vim.api.nvim_create_autocmd('FileType', {
  group = vim.api.nvim_create_augroup('treesitter-start', { clear = true }),
  callback = function(ev)
    local ft = ev.match
    local lang = vim.treesitter.language.get_lang(ft) or ft
    if not vim.treesitter.language.add(lang) then
      if vim.tbl_contains(ts.get_available(), lang) then
        ts.install { lang }
      end
      return
    end
    pcall(vim.treesitter.start, ev.buf, lang)
    if no_indent[ft] then
      -- The stock indent scripts read legacy syntax groups (php's falls back to
      -- column 0 without them), so keep regex syntax running under treesitter.
      vim.bo[ev.buf].syntax = 'ON'
    else
      vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
    end
  end,
})

require('treesitter-context').setup { max_lines = 4 }
