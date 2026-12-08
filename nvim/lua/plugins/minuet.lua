-- AI completion source for the menu (inline suggestions only, nothing agentic).
-- Keys come from the environment, or from the `use justincampbell` profile
-- when Neovim was started in a shell that hasn't loaded it.
local key_cache = {}

local function api_key(name)
    return function()
        if key_cache[name] == nil then
            local value = vim.env[name]
            if not value or value == "" then
                local f = io.open(vim.fn.expand("~/.use/justincampbell/.profile"))
                if f then
                    for line in f:lines() do
                        value = line:match("^export%s+" .. name .. "=[\"']?([^\"'%s]+)")
                        if value then
                            break
                        end
                    end
                    f:close()
                end
            end
            key_cache[name] = value or false
        end
        return key_cache[name] or ""
    end
end

return {
    {
        "milanglacier/minuet-ai.nvim",

        -- Load eagerly: the auto-trigger attaches on buffer/filetype events,
        -- which an InsertEnter-lazy load would miss for the first buffer.
        lazy = false,

        config = function()
            require("minuet").setup({
                provider = "claude",
                n_completions = 1,
                context_window = 8000,
                -- Debounce alone limits requests to one per typing pause. A
                -- throttle would drop the request for the last keystroke, and
                -- blink doesn't re-ask the source until the text changes.
                throttle = 0,
                debounce = 500,
                notify = "error",

                provider_options = {
                    claude = {
                        model = "claude-haiku-5-5",
                        max_tokens = 256,
                        api_key = api_key("ANTHROPIC_API_KEY"),
                        -- Keep thinking on at low effort: with thinking disabled the
                        -- model leaks its reasoning ("Wait, that's not right") into
                        -- the completion text.
                        optional = {
                            output_config = { effort = "low" },
                        },
                    },
                    openai = {
                        model = "gpt-5.6-luna",
                        api_key = api_key("OPENAI_API_KEY"),
                        optional = {
                            max_completion_tokens = 128,
                            reasoning_effort = "none",
                        },
                    },
                },

                -- Suggestions go through the blink.cmp menu (see completion.lua),
                -- not ghost text.
                request_timeout = 3,
            })
        end,
    },
}
