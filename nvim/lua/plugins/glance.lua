-- Peek at references, implementations and type definitions in a floating list with a preview,
-- without leaving the current spot. It asks whichever language server is attached (gopls,
-- lua_ls, vtsls...), so it needs no setup per language. A single result jumps straight there,
-- except for gD: a definition nearly always has one result, and gd already jumps to it.
return {
    {
        "dnlhc/glance.nvim",

        cmd = "Glance",

        opts = {
            hooks = {
                before_open = function(results, open, jump, method)
                    if #results == 1 and method ~= "definitions" then
                        jump(results[1])
                    else
                        open(results)
                    end
                end,
            },
        },

        keys = {
            { "gr", "<Cmd>Glance references<CR>", desc = "Peek references" },
            { "gi", "<Cmd>Glance implementations<CR>", desc = "Peek implementations" },
            { "gy", "<Cmd>Glance type_definitions<CR>", desc = "Peek type definition" },
            { "gD", "<Cmd>Glance definitions<CR>", desc = "Peek definition" },
        },
    },
}
