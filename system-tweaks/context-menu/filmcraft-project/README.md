# 右键「新建」→ FilmCraft Project（.fcproj）

> 在资源管理器 / 桌面的「新建」子菜单里加一项 **FilmCraft Project**，
> 点一下生成一个 735 字节的合法空项目，双击即可用 FilmCraft 打开。

## 来源

- 归档日期：2026-11-15
- 环境：Windows 11 26100.9949 + FilmCraft 0.20.1（ArtCraft 安装器版，
  `%LOCALAPPDATA%\Programs\ArtCraft\FilmCraft\`）
- 实现：全部写在 `HKCU\Software\Classes`，**不需要管理员权限**，脚本幂等可重跑

## 最终效果

```
新建(N)
├─ 文件夹
├─ 快捷方式
├─ C 源文件
├─ C++ 源文件
├─ Microsoft Word 文档
├─ FilmCraft Project     ← 新增（位置由系统排序决定，本机落在 Word 之后）
├─ Markdown 源文件
├─ Python 文件
└─ 文本文档
```

生成的文件名是 `新建 FilmCraft Project.fcproj`，内容 = `empty.fcproj`（字节完全一致），
打开后项目名显示 `Untitled`。

## 文件说明

| 文件 | 说明 |
|---|---|
| `add-filmcraft-project.ps1` | **一键应用**：建 ProgID + 关联 `.fcproj` + 内嵌模板。幂等 |
| `remove-filmcraft-project.ps1` | 撤销上面全部改动（只删本脚本建的东西） |
| `empty.fcproj` | 空项目模板（735 字节），脚本读它写进注册表 |

> 所有 `.ps1` 均为 **UTF-8 with BOM**（PowerShell 5.1 会把无 BOM 的 UTF-8 按 GBK 解析）。
> `empty.fcproj` 必须**无 BOM**——FilmCraft 的 JSON 解析按字节读，BOM 会让它认不出项目档。

## 为什么不用 `NullFile`（和 `new-file-items/` 的区别）

`new-file-items/` 里 `.md/.c/.cpp/.py` 用的是 `ShellNew\NullFile`（创建 0 字节文件）——
对文本源文件是对的，空文件本身就是合法内容。但 `.fcproj` 是 JSON 项目档，实测：

```
filmcraft-cli: zero.fcproj: project file is damaged: EOF while parsing a value at line 1 column 0
```

文件不存在时也不会自动新建（`系统找不到指定的文件。 (os error 2)`）。所以这里改用
`ShellNew\Data`（REG_BINARY）把模板内容**内嵌进注册表**。

选 `Data` 而不是 `FileName` 的理由：`FileName` 要写死模板文件的绝对路径，
本项目仓库已经搬过一次家（`~/.pi/my-plugins` → `~/Projects`），当时 `Run-Pi-Here` 的
图标就因为路径写死全部失效。`Data` 让注册表自己带着内容，搬仓库不受影响。

## 模板是怎么来的

```powershell
$exe = "$env:LOCALAPPDATA\Programs\ArtCraft\FilmCraft\filmcraft-cli.exe"
& $exe --save-as empty.fcproj exec file.newProject name=Untitled
# 输出 {"name":"Untitled","revision":2}，得到 735 字节的合法空项目
```

`--save-as` 会用文件名当项目名，所以再把 JSON 里的 `project.name` / `project.root.name`
改成 `Untitled`。FilmCraft 升 `schema_version` 后：重跑上面命令 → 覆盖 `empty.fcproj` →
再跑一次 `add-filmcraft-project.ps1` 即可（老模板一般也能被 FilmCraft 自动迁移）。

## 注册表改动一览

| 位置 | 值 | 作用 |
|---|---|---|
| `HKCU\Software\Classes\FilmCraft.Project` 的 `(默认)` | `FilmCraft Project` | **新建菜单里显示的名字** |
| `HKCU\Software\Classes\FilmCraft.Project\DefaultIcon` 的 `(默认)` | `"…\filmcraft.exe",0` | 菜单项图标 |
| `HKCU\Software\Classes\FilmCraft.Project\shell\open\command` 的 `(默认)` | `"…\filmcraft.exe" "%1"` | 双击打开 |
| `HKCU\Software\Classes\.fcproj` 的 `(默认)` | `FilmCraft.Project` | 让 ShellNew 生效的前提 |
| `HKCU\Software\Classes\.fcproj\ShellNew` 的 `Data` | REG_BINARY，735 字节 | 新建出来的文件内容 |

> ⚠️ **副作用**：双击 `.fcproj` 会直接用 FilmCraft 打开（本机原先完全没有 `.fcproj`
> 关联，ArtCraft 安装器不注册 = 双击弹「选择打开方式」）。这是「新建」项能出现的
> 硬性前提，不想要就运行 `remove-filmcraft-project.ps1`。

## 安装 / 重建

```powershell
cd ~\Projects\system-tweaks\context-menu\filmcraft-project
pwsh -File .\add-filmcraft-project.ps1

# FilmCraft 换安装位置时：
pwsh -File .\add-filmcraft-project.ps1 -ExePath 'D:\Softwares\FilmCraft\filmcraft.exe'
```

脚本末尾会调 `SHChangeNotify(SHCNE_ASSOCCHANGED)`，菜单通常立即刷新；
个别情况下仍需重启一次 explorer。

## 验证

**1) 不开界面直接读菜单**（和 `new-file-items` 共用诊断脚本）：

```powershell
powershell -NoProfile -STA -File ..\new-file-items\dump-new-menu.ps1
# 结果在 %TEMP%\newmenu-dump.txt
```

看「新建(&W) >」段里有没有 `FilmCraft Project`。

**2) 真实点一次**（2026-11-15 实测通过）：

在空目录里右键 → 新建 → FilmCraft Project，得到 `新建 FilmCraft Project.fcproj`（735 字节）：

```powershell
filmcraft-cli.exe --project '新建 FilmCraft Project.fcproj' inspect project
# → "name": "Untitled"，"revision": 2
```

**3) 双击**：应先起 FilmCraft，然后打开这个空项目（`Untitled`，无序列）。

## 卸载

```powershell
pwsh -File .\remove-filmcraft-project.ps1
```

只删本脚本建的东西：`.fcproj\ShellNew`、`.fcproj` 的默认 ProgID（**仅当它等于
`FilmCraft.Project`**，被别人改过就不动）、ProgID `FilmCraft.Project`、以及空掉的
`.fcproj` 键本身。

## 踩坑速查

| 症状 | 原因 |
|---|---|
| 新建出来的文件打不开，报 `project file is damaged` | 用了 `NullFile` 建出 0 字节 `.fcproj`；必须用 `Data` / `FileName` 带内容 |
| 「新建」菜单里没有这一项 | `.fcproj` 没有默认 ProgID；或 `ShellNew` 挂在 ProgID 外面那一层 |
| 菜单项名字不是想要的 | 名字只来自 ProgID 的默认值，改扩展名没用 |
| 双击 `.fcproj` 没反应 / 还弹「选择打开方式」 | `shell\open\command` 没写对，或 exe 路径变了 → `-ExePath` 重跑 |
| 改完菜单不刷新 | 脚本已发 `SHCNE_ASSOCCHANGED`；还不行重启 explorer |
| FilmCraft 升级后新建项目报 schema 错 | 重生成 `empty.fcproj` 再跑 add 脚本 |
