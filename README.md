# codeaction-lightbulb.nvim

Display the light bulb at the end of the line when code actions are available.

This plugin is inspired by and incorporates code from [`lspsaga.nvim`](https://github.com/nvimdev/lspsaga.nvim),
but removes all the features other than displaying the light bulb.

## Requirements

- Neovim 0.10+
- `libuv`

## Installation

- lazy.nvim

```lua
return {
  "C163q/codeaction-lightbulb.nvim",
  opts = {},
}
```

## Configuration

`codeaction-lightbulb` comes with the following defaults:

```lua
{
  -- Enable this plugin
  enable = true,
  -- Display or hide the light bulb by default
  display_by_default = true,
  -- Text to display when code actions are available
  text = "💡",
  -- Color of the text
  color = "#FFFFAD",
  -- If the time between two cursor moves is shorter than `update_minimal_interval`,
  -- requests will not be sent to LSP and text will not display.
  -- Set to `0` means to update whenever the cursor moves.
  update_minimal_interval = 150,
}
```

## Usage

- `:CodeActionLightBulbToggle`: Toggle display of the light bulb.
