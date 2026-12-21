-- Lets Claude Code sessions control this Neovim: the plugin opens a socket named after the git
-- worktree, and the nvim-mcp server (installed to ~/.local/bin by the build step, registered
-- in Claude Code by install.sh) connects to the Neovims in its session's worktree.
return {
    {
        "linw1995/nvim-mcp",
        build = "mise exec rust -- cargo install --locked --path . --root ~/.local",
        config = function()
            -- Git opens throwaway Neovims for commit, merge and rebase messages; skip those so
            -- each worktree has only the socket of the Neovim being worked in.
            for _, arg in ipairs(vim.fn.argv()) do
                if arg:match("COMMIT_EDITMSG$") or arg:match("MERGE_MSG$")
                    or arg:match("git%-rebase%-todo$") or arg:match("TAG_EDITMSG$") then
                    return
                end
            end
            require("nvim-mcp").setup({})
        end,
    },
}
