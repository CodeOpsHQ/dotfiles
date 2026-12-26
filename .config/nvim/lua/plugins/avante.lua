return {
    "yetone/avante.nvim",
    -- Latest release. ":AvanteBuild" downloads its ready-made files (needs curl and tar).
    -- "make" would compile everything with Rust. Keep both lines together: the files only fit the release.
    tag = "v0.5.0",
    build = ":AvanteBuild",
    -- Load only when a command or shortcut below is used.
    cmd = {
        "Avante",
        "AvanteACPModels",
        "AvanteACPModes",
        "AvanteAsk",
        "AvanteChat",
        "AvanteChatNew",
        "AvanteClear",
        "AvanteFocus",
        "AvanteHistory",
        "AvanteRefresh",
        "AvanteShowRepoMap",
        "AvanteStop",
        "AvanteToggle",
    },
    -- Each key needs its <Plug> target: avante skips default keys that lazy.nvim already handles.
    keys = {
        { "<leader>aa", "<Plug>(AvanteAsk)", desc = "avante: ask", mode = { "n", "v" } },
        { "<leader>an", "<Plug>(AvanteAskNew)", desc = "avante: create new ask", mode = { "n", "v" } },
        { "<leader>az", "<Plug>(AvanteZenMode)", desc = "avante: toggle Zen Mode", mode = { "n", "v" } },
        { "<leader>ae", "<Plug>(AvanteEdit)", desc = "avante: edit", mode = "v" },
        { "<leader>aS", "<Plug>(AvanteStop)", desc = "avante: stop" },
        { "<leader>ar", "<Plug>(AvanteRefresh)", desc = "avante: refresh" },
        { "<leader>af", "<Plug>(AvanteFocus)", desc = "avante: focus" },
        { "<leader>at", "<Plug>(AvanteToggle)", desc = "avante: toggle" },
        { "<leader>ad", "<Plug>(AvanteToggleDebug)", desc = "avante: toggle debug" },
        { "<leader>aC", "<Plug>(AvanteToggleSelection)", desc = "avante: toggle selection" },
        { "<leader>as", "<Plug>(AvanteToggleSuggestion)", desc = "avante: toggle suggestion" },
        { "<leader>aR", "<Plug>(AvanteShowRepoMap)", desc = "avante: display repo map" },
        { "<leader>a?", "<Plug>(AvanteSelectModel)", desc = "avante: select model" },
        { "<leader>ah", "<Plug>(AvanteSelectHistory)", desc = "avante: select history" },
        { "<leader>aM", "<Plug>(AvanteSelectACPModel)", desc = "avante: select ACP model" },
        { "<leader>am", "<Plug>(AvanteSelectACPMode)", desc = "avante: select ACP mode" },
        { "<leader>aB", "<Plug>(AvanteAddAllBuffers)", desc = "avante: add all open buffers" },
    },
    ---@module 'avante'
    ---@type avante.Config
    opts = {
        -- add any opts here
        -- for example
        provider = "openrouter",
        providers = {
            claude = {
                endpoint = "https://api.anthropic.com",
                model = "claude-sonnet-4-20250514",
                timeout = 30000, -- Timeout in milliseconds
                extra_request_body = {
                    temperature = 0.75,
                    max_tokens = 20480,
                },
            },
            gemini = {
                model = "gemini-3.8-flash",
                -- api_key_name = "GEMINI_API_KEY",
                -- extra_request_body = {
                --     generationConfig = {
                --         maxOutputTokens = 4096,
                --     },
                -- },
            },
            deepseek = {
                __inherited_from = "openai",
                endpoint = "https://api.deepseek.com",
                model = "deepseek-reasoner",
                -- model = "deepseek-chat",
                api_key_name = "DEEPSEEK_API_KEY",
                -- timeout = 30000, -- Timeout in milliseconds
                -- extra_request_body = {
                --     temperature = 0.75,
                --     max_tokens = 32768,
                -- },
            },
            moonshot = {
                endpoint = "https://api.moonshot.ai/v1",
                model = "kimi-k2-0711-preview",
                timeout = 30000, -- Timeout in milliseconds
                extra_request_body = {
                    temperature = 0.75,
                    max_tokens = 32768,
                },
            },
            openrouter = {
                __inherited_from = "openai",
                endpoint = "https://openrouter.ai/api/v1",
                model = "nvidia/nemotron-3.5-super-vl:free",
                -- model = "nvidia/nemotron-3-ultra-550b-a55b:free",
                -- model = "z-ai/glm-5.2:free",
                -- model = "qwen/qwen3-coder:free",
                -- model = "deepseek/deepseek-chat-v3-0324:free",
                -- model = "deepseek/deepseek-r1-0528:free",
                api_key_name = "OPEN_ROUTER_API_KEY",
                -- timeout = 30000, -- Timeout in milliseconds
                extra_request_body = {
                    temperature = 0.75,
                    max_tokens = 32768,
                },
            },
            groq = {
                __inherited_from = "openai",
                endpoint = "https://api.groq.com/openai/v1",
                model = "openai/gpt-oss-120b",
                api_key_name = "GROQ_API_KEY",

                -- context_window = 7000,
                context_window = 2048,

                extra_request_body = {
                    include_reasoning = false,
                    reasoning_effort = "low",
                    -- max_tokens = 4096,
                    max_tokens = 1024,
                },

            },
        },
    },
    dependencies = {
        "nvim-lua/plenary.nvim",
        "MunifTanjim/nui.nvim",
        { "ColinKennedy/mega.cmdparse", dependencies = { "ColinKennedy/mega.logging" } },
        {
            -- support for image pasting
            "HakonHarnes/img-clip.nvim",
            event = "VeryLazy",
            opts = {
                -- recommended settings
                default = {
                    embed_image_as_base64 = false,
                    prompt_for_file_name = false,
                    drag_and_drop = {
                        insert_mode = true,
                    },
                    -- required for Windows users
                    use_absolute_path = true,
                },
            },
        },
        {
            -- Make sure to set this up properly if you have lazy=true
            'MeanderingProgrammer/render-markdown.nvim',
            opts = {
                file_types = { "markdown", "Avante" },
            },
            ft = { "markdown", "Avante" },
        },
    },
}
