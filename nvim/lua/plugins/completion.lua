return {
    {
        "saghen/blink.cmp",

        -- 1.x tags ship a prebuilt fuzzy matcher, so no cargo needed
        version = "1.*",

        event = "InsertEnter",

        opts = {
            -- Tab/S-Tab move, Enter accepts only once something is selected
            -- (so Enter is still a newline when you haven't picked an item).
            keymap = {
                preset = "none",
                ["<Tab>"] = { "select_next", "fallback" },
                ["<S-Tab>"] = { "select_prev", "fallback" },
                ["<CR>"] = { "accept", "fallback" },
                ["<C-n>"] = { "select_next", "fallback" },
                ["<C-p>"] = { "select_prev", "fallback" },
                ["<C-e>"] = { "hide", "fallback" },
                ["<C-Space>"] = { "show", "show_documentation", "hide_documentation" },
            },

            completion = {
                list = { selection = { preselect = false, auto_insert = false } },
                documentation = { auto_show = true, auto_show_delay_ms = 300 },
                ghost_text = { enabled = false },
                trigger = { prefetch_on_insert = false },
                menu = {
                    draw = {
                        columns = {
                            { "label", "label_description", gap = 1 },
                            { "kind" },
                            { "source_name" },
                        },
                    },
                },
            },

            fuzzy = { implementation = "prefer_rust_with_warning" },

            signature = { enabled = true },

            sources = {
                default = { "minuet", "lsp", "path", "buffer" },
                providers = {
                    minuet = {
                        name = "minuet",
                        module = "minuet.blink",
                        async = true,
                        -- matches minuet's request_timeout (seconds) * 1000
                        timeout_ms = 3000,
                        score_offset = 50,
                        -- blink fuzzy-filters items against the partial word
                        -- under the cursor and replaces that word on accept.
                        -- An AI continuation often starts after that word
                        -- (`mul` -> `(a, b)`), so prefix it so it both matches
                        -- and inserts correctly.
                        transform_items = function(ctx, items)
                            local kw = ctx.get_keyword()
                            if kw == "" then
                                return items
                            end
                            for _, item in ipairs(items) do
                                local text = item.insertText or item.label
                                if not vim.startswith(text, kw) then
                                    item.insertText = kw .. text
                                    item.label = kw .. item.label
                                end
                            end
                            return items
                        end,
                    },
                },
            },
        },
    },
}
