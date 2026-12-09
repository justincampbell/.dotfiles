return {
    {
        'neovim/nvim-lspconfig',

        lazy = false,

        config = function()
            vim.lsp.enable('gopls')

            -- Shell scripts; lints with shellcheck when it's on PATH.
            vim.lsp.enable('bashls')

            vim.lsp.enable('yamlls')

            vim.lsp.config('lua_ls', {
                settings = {
                    Lua = {
                        diagnostics = {
                            globals = { 'vim' },
                        },
                    },
                },
            })
            vim.lsp.enable('lua_ls')

            -- ruby-lsp is a gem, not a Mason package: `gem install ruby-lsp` per Ruby.
            -- Run through mise so the project's Ruby (and its gems) is used. Root is
            -- found from lspconfig's markers (Gemfile, .git); with neither it runs
            -- in single-file mode, so scratch files still get an LSP.
            vim.lsp.config('ruby_lsp', {
                cmd = { 'mise', 'exec', '--', 'ruby-lsp' },
            })
            vim.lsp.enable('ruby_lsp')

            -- Python: ty for types (hover, go-to-definition, completion), ruff for
            -- lint and format. Both are Astral tools the work repos already use.
            -- ruff's hover only explains noqa codes, so leave hover to ty.
            vim.lsp.config('ruff', {
                on_attach = function(client)
                    client.server_capabilities.hoverProvider = false
                end,
            })
            vim.lsp.enable('ruff')
            vim.lsp.enable('ty')

            vim.lsp.enable('vtsls')

            -- Only attaches in projects with a Biome config; prefers the project's biome.
            vim.lsp.enable('biome')

            -- Only attaches in projects with an ESLint config; uses the project's eslint.
            vim.lsp.enable('eslint')

            -- Pipe the buffer through cmd (run from the file's directory) and swap
            -- in its stdout. Exit codes above max_code mean the formatter failed.
            local function pipe_buffer(bufnr, cmd, max_code)
                local name = vim.api.nvim_buf_get_name(bufnr)
                local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
                local res = vim.system(
                    cmd,
                    { cwd = vim.fs.dirname(name), stdin = table.concat(lines, '\n') .. '\n', text = true }
                ):wait(10000)
                if res.code > max_code or not res.stdout or res.stdout == '' then
                    return
                end
                local new = vim.split(res.stdout, '\n', { plain = true })
                if new[#new] == '' then
                    table.remove(new)
                end
                if not vim.deep_equal(lines, new) then
                    local view = vim.fn.winsaveview()
                    vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, new)
                    vim.fn.winrestview(view)
                end
            end

            -- Ruby formatting: ruby-lsp formats via rubocop when rubocop is in the
            -- project's bundle. Otherwise fall back to the global rubocop with only
            -- the Layout cops, so scratch files still get whitespace/indent fixes
            -- without any style rewrites.
            local function format_ruby(bufnr)
                if #vim.lsp.get_clients({ bufnr = bufnr, method = 'textDocument/formatting' }) > 0 then
                    vim.lsp.buf.format({ bufnr = bufnr, timeout_ms = 5000 })
                    return
                end
                local name = vim.api.nvim_buf_get_name(bufnr)
                -- exit 1 = offenses left (or syntax error, in which case stdout echoes the input)
                pipe_buffer(bufnr,
                    { 'mise', 'exec', '--', 'rubocop', '-a', '--only', 'Layout', '--stdin', name, '--stderr', '--format', 'quiet' },
                    1)
            end

            -- JS/TS formatting: the project's own prettier, but only when the project
            -- uses prettier (a config file, or prettier in a package.json), not just
            -- when some dependency pulled it into node_modules. Without it, nothing
            -- runs on save and <Leader>= falls back to the LSP formatter.
            local prettier_configs = {
                '.prettierrc', '.prettierrc.cjs', '.prettierrc.js', '.prettierrc.json', '.prettierrc.json5',
                '.prettierrc.mjs', '.prettierrc.toml', '.prettierrc.ts', '.prettierrc.yaml', '.prettierrc.yml',
                'prettier.config.cjs', 'prettier.config.js', 'prettier.config.mjs', 'prettier.config.ts',
            }

            local function find_prettier(path)
                local configured = vim.fs.root(path, prettier_configs) ~= nil
                local bin
                for dir in vim.fs.parents(path) do
                    if not bin and vim.fn.executable(dir .. '/node_modules/.bin/prettier') == 1 then
                        bin = dir .. '/node_modules/.bin/prettier'
                    end
                    local pkg = dir .. '/package.json'
                    if not configured and vim.fn.filereadable(pkg) == 1 then
                        local ok, json = pcall(vim.json.decode, table.concat(vim.fn.readfile(pkg), '\n'))
                        if ok and type(json) == 'table' then
                            configured = json.prettier ~= nil
                                or (type(json.dependencies) == 'table' and json.dependencies.prettier ~= nil)
                                or (type(json.devDependencies) == 'table' and json.devDependencies.prettier ~= nil)
                        end
                    end
                    if bin and configured then
                        return bin
                    end
                end
            end

            local function format_js(bufnr, on_save)
                local name = vim.api.nvim_buf_get_name(bufnr)
                local prettier = find_prettier(name)
                if prettier then
                    -- Run through mise so the project's Node is used. Files in
                    -- .prettierignore come back unchanged.
                    pipe_buffer(bufnr, { 'mise', 'exec', '--', prettier, '--stdin-filepath', name }, 0)
                elseif #vim.lsp.get_clients({ bufnr = bufnr, name = 'biome' }) > 0 then
                    -- biome only attaches in projects with a Biome config
                    vim.lsp.buf.format({ bufnr = bufnr, name = 'biome', timeout_ms = 5000 })
                elseif not on_save then
                    vim.lsp.buf.format({ bufnr = bufnr, timeout_ms = 5000 })
                end
            end

            -- Go: organize imports, then gofmt, both through gopls.
            local function format_go(bufnr)
                local client = vim.lsp.get_clients({ bufnr = bufnr, name = 'gopls' })[1]
                if not client then
                    return
                end
                local params = vim.lsp.util.make_range_params(0, client.offset_encoding)
                params.context = { only = { 'source.organizeImports' }, diagnostics = {} }
                local res = client:request_sync('textDocument/codeAction', params, 3000, bufnr)
                for _, action in ipairs((res and res.result) or {}) do
                    if action.edit then
                        vim.lsp.util.apply_workspace_edit(action.edit, client.offset_encoding)
                    end
                end
                vim.lsp.buf.format({ bufnr = bufnr, name = 'gopls', timeout_ms = 3000 })
            end

            -- Python: ruff (through its language server), but only in projects
            -- that use ruff: a ruff.toml, or ruff mentioned in pyproject.toml.
            local function uses_ruff(path)
                if vim.fs.root(path, { 'ruff.toml', '.ruff.toml' }) then
                    return true
                end
                local root = vim.fs.root(path, 'pyproject.toml')
                if not root then
                    return false
                end
                local text = table.concat(vim.fn.readfile(root .. '/pyproject.toml'), '\n')
                return text:find('ruff', 1, true) ~= nil
            end

            local function format_python(bufnr, on_save)
                local has_ruff = #vim.lsp.get_clients({ bufnr = bufnr, name = 'ruff' }) > 0
                if has_ruff and (not on_save or uses_ruff(vim.api.nvim_buf_get_name(bufnr))) then
                    vim.lsp.buf.format({ bufnr = bufnr, name = 'ruff', timeout_ms = 3000 })
                end
            end

            -- FileType re-fires on :e, so clear the buffer's hook before re-adding it
            local fmt_group = vim.api.nvim_create_augroup('FormatOnSave', { clear = true })

            local formatters = {
                go = format_go,
                javascript = format_js,
                javascriptreact = format_js,
                json = format_js,
                jsonc = format_js,
                python = format_python,
                ruby = format_ruby,
                typescript = format_js,
                typescriptreact = format_js,
            }

            vim.api.nvim_create_autocmd('FileType', {
                pattern = vim.tbl_keys(formatters),
                callback = function(args)
                    local format = formatters[args.match]
                    vim.keymap.set('n', '<Leader>=', function() format(args.buf, false) end,
                        { buffer = args.buf, desc = 'Format buffer' })
                    vim.api.nvim_clear_autocmds({ group = fmt_group, buffer = args.buf })
                    vim.api.nvim_create_autocmd('BufWritePre', {
                        group = fmt_group,
                        buffer = args.buf,
                        callback = function() format(args.buf, true) end,
                    })
                end,
            })
        end,

        keys = {
            {
                "gd",
                function()
                    if #vim.lsp.get_clients({ bufnr = 0 }) > 0 then
                        vim.lsp.buf.definition()
                    else
                        require("fzf-lua").grep_cword()
                    end
                end,
                desc = "Go to definition"
            },
            { "gr", function() require("fzf-lua").lsp_references() end, desc = "Find references" },
            { "gi", vim.lsp.buf.implementation, desc = "Go to implementation" },
            { "gy", vim.lsp.buf.type_definition, desc = "Go to type definition" },
            { "K", vim.lsp.buf.hover, desc = "Show documentation" },
            { "<Leader>=", function() vim.lsp.buf.format({ async = true }) end, desc = "Format buffer" },
        },

        dependencies = {
            {
                'williamboman/mason.nvim',
                -- Tools already on PATH (e.g. gopls from a project's Nix shell)
                -- win over Mason's copies, which are only a fallback.
                opts = { PATH = "append" }
            },

            'williamboman/mason-lspconfig.nvim',

            {
                'WhoIsSethDaniel/mason-tool-installer.nvim',
                opts = {
                    ensure_installed = {
                        "bashls",
                        "biome",
                        "eslint",
                        "gopls",
                        "lua_ls",
                        "ruff",
                        "ty",
                        "vtsls",
                        "yamlls",
                    },
                },
            },

            {
                'j-hui/fidget.nvim',
                opts = {}
            },
        },
    }
}
