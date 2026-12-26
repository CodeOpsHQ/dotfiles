return {
	{
		"stevearc/oil.nvim",
		---@module 'oil'
		---@type oil.SetupOpts
		opts = {
			default_file_explorer = true,
			view_options = {
				show_hidden = true,
			},
			win_options = {
				signcolumn = "yes:2",
			},
			keymaps = {
				["<C-h>"] = false,
				["<C-c>"] = false, -- prevent from closing Oil as <C-c> is esc key
				["<M-h>"] = "actions.select_split",
				["q"] = "actions.close",
			},
			skip_confirm_for_simple_edits = true,
		},
		dependencies = {
			{
				"nvim-mini/mini.icons",
				opts = {},
			},
		},
		-- Load oil when a folder is opened (`nvim .`, `:edit folder`), not only with "-".
		init = function()
			-- oil replaces both built-in file browsers
			vim.g.loaded_netrw = 1
			vim.g.loaded_netrwPlugin = 1
			vim.g.loaded_nvim_dir_plugin = 1

			if vim.fn.argc() > 0 and vim.fn.isdirectory(vim.fn.argv(0)) == 1 then
				require("oil")
				return
			end
			vim.api.nvim_create_autocmd("BufNew", {
				group = vim.api.nvim_create_augroup("load-oil-for-folders", { clear = true }),
				callback = function(args)
					if package.loaded["oil"] then
						return true -- oil is loaded: remove this autocmd
					end
					if args.file ~= "" and vim.fn.isdirectory(args.file) == 1 then
						require("oil")
						return true
					end
				end,
			})
		end,
		keys = {
			{
				"-",
				function()
					require("oil").toggle_float()
				end,
				desc = "Open parent directory in float window",
			},
		},
	},
	{
		"refractalize/oil-git-status.nvim",
		ft = "oil",
		dependencies = {
			"stevearc/oil.nvim",
		},
		opts = {},
	},
	{
		"benomahony/oil-git.nvim",
		ft = "oil",
		dependencies = { "stevearc/oil.nvim" },
	},
	{
		"JezerM/oil-lsp-diagnostics.nvim",
		ft = "oil",
		dependencies = { "stevearc/oil.nvim" },
		opts = {},
	},
}
