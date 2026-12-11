# nvim 侧项目配置（custom-neovide）

本目录只保留**实现 custom-neovide 项目定制逻辑**的 nvim 侧配置，属于项目自定义内容，会登记 `registry.md` 并按正常规则维护。

个人 nvim 配置（keymaps、options、插件配置等）只保留在本机 `%LOCALAPPDATA%\nvim\`，**不放入本目录、不登记、不随项目同步**。

本机安装到 `%LOCALAPPDATA%\nvim\lua\config\`（`bufferline.lua` 除外，安装到 `lua\plugins\`），并由本机 `init.lua` require：

```lua
require("config.neovide_menu")
require("config.neovide_welcome")
```

| 文件 | 作用 |
| ---- | ---- |
| `neovide_menu.lua` | 用 `:amenu` 定义原生菜单栏内容；菜单路径即菜单项 id，点击后由 `:emenu` 执行 |
| `neovide_welcome.lua` | 关闭最后一个文件缓冲区或在最后一个窗口 `:q` 时保留窗口并显示 snacks dashboard |
| `neovide_buffer_tabs.lua` | Neovide 顶部多行文件栏：按宽度换行、自动增高、选中高亮、修改标记、点击切换/关闭 |
| `bufferline.lua` | bufferline 插件 spec：保留 BufferLine 命令但隐藏单行外观，仅在 Neovide 启用自定义多行文件栏 |
| `neovide_shell_menu.lua` | 注册/注销 Windows 文件右键菜单「使用 neovim 打开」；图标和命令使用当前运行的 `neovide.exe` |

依赖：

- 菜单栏需要 `g:neovide_menubar = true`（默认关闭，本机写在 `lua/config/options.lua`）
- 系统托盘需要 `g:neovide_tray = true`（默认关闭，本机写在 `lua/config/options.lua`）；开启后托盘图标常驻（窗口打开时也显示），窗口 X / Alt+F4 隐藏到托盘，托盘左键或「显示窗口」恢复/聚焦，nvim 内 `:qa` 仍正常退出
- 「帮助.关于」的文本在 `neovide_menu.lua::M.about_text()` 组装，点击后经 `rpcnotify("neovide.about", text)` 由 Rust 侧弹出原生对话框
- 欢迎界面依赖 `snacks.nvim` 的 dashboard；缺失时只保留空窗口并输出 WARN
- 多行文件栏依赖 bufferline.nvim 的配色与命令
- 菜单里的快捷键提示要求对应键位真实存在（`<Space>ff`、`<Space>/` 等来自 LazyVim；这些属于本机 keymaps，不在本目录）

注意：

- 菜单名不能包含未转义的 `.`（`:amenu` 的层级分隔符）
- 分隔线用 `-sepN-` 占位，Neovide 侧会渲染成真正的分隔线
- 修改 `:amenu` 后执行 `:NeovideRefreshMenu`（或重启）让窗口菜单刷新
- 「常用.注册系统菜单」只写 `HKCU\Software\Classes\*\shell\Neovide`，无需管理员权限；打开命令带 `--reuse-instance`，「注销系统菜单」删除同一项，不影响文件关联和「打开方式」列表
- Neovim 原生 tabline 与 bufferline.nvim 都只支持单行；自定义多行文件栏使用顶部普通窗口实现，普通终端 Neovim 仍使用原 bufferline。原 bufferline 最右侧的 `1、2、3` 是原生 tabpage（工作区）编号，不是文件缓冲区序号；新文件栏不再显示这些编号
- 多行文件栏中单击文件名切换缓冲区，单击 `×`、右键或中键关闭；`:NeovideRefreshBufferTabs` 可手动刷新。文件过多时为编辑区保留空间，文件栏高度最多为 `vim.o.lines - 8`
- `neovide_welcome.lua` 判断“最后一个窗口”时只统计非浮动窗口：noice/which-key/notify 的浮窗会让 `nvim_list_wins()` 失真
