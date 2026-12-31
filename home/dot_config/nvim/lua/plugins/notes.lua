return {
  {
    "epwalsh/obsidian.nvim",
    version = "*",
    lazy = true,
    ft = "markdown",
    -- It errors on every Markdown file if the workspace isn't there.
    cond = function()
      return vim.fn.isdirectory(vim.fn.expand("~/repos/personal/notes")) == 1
    end,
    dependencies = {
      "nvim-lua/plenary.nvim",
    },
    opts = {
      workspaces = {
        {
          name = "work",
          path = "~/repos/personal/notes",
        },
      },
    },
  },
}
