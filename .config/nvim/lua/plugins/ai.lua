return {
	"zbirenbaum/copilot.lua",
	cmd = "Copilot",
	event = "InsertEnter",
	opts = {
		suggestion = {
			enabled = true,
			auto_trigger = true,
			keymap = {
				-- accept = "<Tab>", -- or "<M-l>" if <Tab> conflicts with your completion menu
				accept = false,
			},
		},
		panel = { enabled = false },
	},
}
