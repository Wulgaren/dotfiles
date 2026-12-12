vim.o.termguicolors = true
vim.o.number = true
vim.o.relativenumber = true
vim.o.cursorline = true
vim.o.mouse = "a"
vim.o.clipboard = "unnamedplus"
-- Inside Rex, yanks go to the clipboard of the machine showing the terminal (OSC 52).
-- Rex doesn't answer OSC 52 reads, so paste reads the local clipboard tool instead.
if vim.env.REX_BLOCK then
	local osc52 = require("vim.ui.clipboard.osc52")

	local function last_yank()
		return { vim.fn.split(vim.fn.getreg('"'), "\n"), vim.fn.getregtype('"') }
	end

	local function paste_cmd()
		if vim.fn.has("mac") == 1 then
			return { "pbpaste" }
		elseif vim.fn.has("win32") == 1 then
			return { "powershell", "-NoProfile", "-NoLogo", "-Command", "Get-Clipboard" }
		elseif vim.fn.executable("wl-paste") == 1 then
			return { "wl-paste", "--no-newline" }
		elseif vim.fn.executable("xclip") == 1 then
			return { "xclip", "-o", "-selection", "clipboard" }
		end
	end

	local function paste()
		local cmd = paste_cmd()
		if not cmd then
			return last_yank()
		end
		-- keepempty keeps the trailing empty line, which makes nvim paste linewise.
		local lines = vim.fn.systemlist(cmd, "", 1)
		return vim.v.shell_error == 0 and lines or last_yank()
	end

	vim.g.clipboard = {
		name = "rex-osc52",
		copy = { ["+"] = osc52.copy("+"), ["*"] = osc52.copy("*") },
		paste = { ["+"] = paste, ["*"] = paste },
	}
end
vim.o.ignorecase = true
vim.o.smartcase = true
vim.o.splitright = true
vim.o.splitbelow = true
vim.o.signcolumn = "yes"
vim.opt.completeopt = { "menu", "menuone", "noselect", "popup" }
vim.o.pumheight = 12
vim.o.wildmode = "noselect:lastused,full"
vim.o.swapfile = false
vim.o.backup = false
vim.o.tabstop = 4
vim.o.softtabstop = 4
vim.o.shiftwidth = 4
vim.o.expandtab = true
vim.o.smartindent = true
vim.o.wrap = true
vim.o.linebreak = true
vim.o.winborder = "rounded"
vim.o.pumborder = "rounded"
vim.o.incsearch = true
vim.o.undofile = true
vim.o.autoread = true
vim.o.laststatus = 3
vim.o.cmdheight = 0

vim.diagnostic.config({ virtual_text = true })
vim.keymap.set("n", "<leader>d", function()
	vim.diagnostic.setloclist()
end, { silent = true, desc = "Diagnostics → loclist" })

local options_augroup = vim.api.nvim_create_augroup("config-options-autocmds", { clear = true })

vim.api.nvim_create_autocmd("FileType", {
	group = options_augroup,
	pattern = "qf",
	callback = function()
		vim.opt_local.wrap = true
		vim.opt_local.linebreak = true
	end,
})

--- Auto-show wildmenu popup while typing in :, /, and ?
vim.api.nvim_create_autocmd("CmdlineChanged", {
	group = options_augroup,
	pattern = { ":", "/", "?" },
	callback = function()
		vim.fn.wildtrigger()
	end,
})

--------------
--- MACROS ---
--------------
local esc = vim.api.nvim_replace_termcodes("<Esc>", true, true, true)
vim.fn.setreg("l", "yoconsole.log('" .. esc .. "pa: '" .. esc .. "a, " .. esc .. "pa)" .. esc .. "l")
