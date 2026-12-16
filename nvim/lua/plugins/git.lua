return {
    {
        'lewis6991/gitsigns.nvim',
        opts = {
            signs = {
                add = { text = "▎" },
                change = { text = "▎" },
                delete = { text = "" },
                topdelete = { text = "" },
                changedelete = { text = "▎" },
                untracked = { text = "▎" },
            },

            signs_staged = {
                add = { text = "▎" },
                change = { text = "▎" },
                delete = { text = "" },
                topdelete = { text = "" },
                changedelete = { text = "▎" },
            },
        },
    },

    -- Copy a GitHub link to the current line or selection: \gy copies it, \gY opens it.
    -- The link pins the current commit, so it keeps pointing at the same lines.
    -- One line copies as a Markdown link whose text is what you selected (or the whole
    -- line, with no selection). Several lines copy the bare URL, which GitHub shows as a
    -- code snippet when pasted on its own.
    {
        'linrongbin16/gitlinker.nvim',
        cmd = 'GitLink',
        opts = {},
        keys = {
            {
                '<leader>gy',
                function()
                    -- Read the selection now: the link arrives later, after visual mode ends.
                    local mode = vim.fn.mode()
                    local lines
                    if mode == 'v' or mode == 'V' or mode == '\22' then
                        lines = vim.fn.getregion(vim.fn.getpos('v'), vim.fn.getpos('.'), { type = mode })
                    else
                        lines = { vim.api.nvim_get_current_line() }
                    end
                    local text = #lines == 1 and vim.trim(lines[1]) or ''
                    require('gitlinker').link({
                        action = function(url)
                            if text ~= '' and url:match('#L%d+$') then
                                url = ('[%s](%s)'):format(text:gsub('[%[%]]', '\\%0'), url)
                            end
                            vim.fn.setreg('+', url)
                        end,
                    })
                end,
                mode = { 'n', 'v' },
                desc = 'Copy GitHub link',
            },
            { '<leader>gY', '<cmd>GitLink!<cr>', mode = { 'n', 'v' }, desc = 'Open GitHub link' },
        },
    },
}
