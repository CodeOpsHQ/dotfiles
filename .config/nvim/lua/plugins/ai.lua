return {
	-- "Exafunction/windsurf.nvim",
	-- event = "VeryLazy",
	-- dependencies = {
	-- 	"nvim-lua/plenary.nvim",
	-- 	"saghen/blink.cmp",
	-- },
	-- config = function()
	-- 	require("codeium").setup({
	-- 		enable_cmp_source = false,
	-- 		virtual_text = {
	-- 			enabled = true,
	-- 		},
	-- 		workspace_root = {
	-- 			use_lsp = true,
	-- 		},
	-- 	})
	-- end,
	"zbirenbaum/copilot.lua",
	cmd = "Copilot",
	event = "InsertEnter",
	opts = {
		suggestion = {
			enabled = true,
			auto_trigger = true,
			keymap = {
				accept = "<Tab>", -- or "<M-l>" if <Tab> conflicts with your completion menu
			},
		},
		panel = { enabled = false },
	},
}
