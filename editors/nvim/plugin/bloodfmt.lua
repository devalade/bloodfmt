-- bloodfmt for Neovim: formats .blood files when you save them.
-- Copy this file to ~/.config/nvim/plugin/bloodfmt.lua (install.sh does it).
--
--   :BloodFmt                    format the current buffer now
--   vim.g.bloodfmt_on_save = false   turn off formatting on save

if vim.g.loaded_bloodfmt then
  return
end
vim.g.loaded_bloodfmt = true

local function format(buf)
  if vim.fn.executable("bloodfmt") ~= 1 then
    return
  end
  local before = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local out = vim.fn.systemlist("bloodfmt", before)
  -- On failure, leave the buffer as it is.
  if vim.v.shell_error ~= 0 or #out == 0 then
    return
  end
  if table.concat(before, "\n") == table.concat(out, "\n") then
    return
  end
  local view = vim.fn.winsaveview()
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, out)
  vim.fn.winrestview(view)
end

vim.api.nvim_create_user_command("BloodFmt", function()
  format(vim.api.nvim_get_current_buf())
end, { desc = "Format this buffer with bloodfmt" })

vim.api.nvim_create_autocmd("BufWritePre", {
  group = vim.api.nvim_create_augroup("bloodfmt", { clear = true }),
  pattern = "*.blood",
  callback = function(args)
    if vim.g.bloodfmt_on_save ~= false then
      format(args.buf)
    end
  end,
})
