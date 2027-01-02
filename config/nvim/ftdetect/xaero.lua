vim.filetype.add({
  pattern = {
    [".*/xaero/minimap/.*/mw%$.*%.txt"] = { "xaerowaypoints", { priority = 10 } },
    [".*/xaero/minimap/backup%.txt"] = { "xaerowaypoints", { priority = 10 } },
    [".*/xaero/.*/.*config%.txt"] = { "dosini", { priority = 10 } },
    [".*/minecraft/config/xaero/.*%.cfg"] = { "dosini", { priority = 10 } },
    [".*/minecraft/config/xaerohud%.txt"] = { "dosini", { priority = 10 } },
    [".*/PrismLauncher/.*%.cfg"] = { "dosini", { priority = 10 } },
    [".*%.txt"] = {
      function(_, bufnr)
        if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
          return
        end
        for _, line in ipairs(vim.api.nvim_buf_get_lines(bufnr, 0, 12, false)) do
          if line:match("^#?waypoint:") or line:match("^sets:") then
            return "xaerowaypoints"
          end
        end
      end,
      { priority = 5 },
    },
  },
})
