# 加一项优化

所有改动都在 `WinFPS.ps1` 的 `$script:Actions` 里，一条一个对象：

```powershell
[pscustomobject]@{
    Id='xxx'; Title='中文标题'; Profiles=@('net'); Impact=3; Risk='低'; Laptop=''
    Desc='一句话说清为什么有用'
    Test={ 已经是最优就返回 $true }
    Apply={ 用 Reg-Set 或 PowerCfg-Set 写 }
}
```

几条硬要求：

- `Apply` 里的写操作必须走 `Reg-Set` 或 `PowerCfg-Set`，直接 `Set-ItemProperty` 回滚不到
- `Test` 只读，不能有副作用。电源类子项用 `PowerSetting-Get` 读实际值，不要写 `{ $false }`，否则每次都会报"完成"
- 要重启才生效的加 `Restart=$true`
- 只在某个 build 之后才有的（比如硬件加速 GPU 调度要 19041），加 `MinBuild`
- 不要加设备相关的跳过逻辑。笔记本和台式机必须跑同一套，耗电只在 `Desc` 里说明
- 有真实取舍的加 `Advanced=$true`，别塞进默认项
- `Desc` 写清代价，只写收益的会被拒

提交前跑一遍：

```powershell
.\WinFPS.ps1 -Mode all -DryRun -Yes
.\WinFPS.ps1 -Mode check
```

两个约束容易踩：

文件必须存成 UTF-8 带 BOM。Windows PowerShell 5.1 遇到无 BOM 的 UTF-8 会把中文当 GBK 读，直接语法错误。CI 会查这个。

只用 PowerShell 5.1 的语法。`??`、三元、`-AsHashtable`、`Get-CimInstance -Property` 这些在 5.1 上跑不了。

风格上代码里不写注释，靠命名和结构说清。文档可以多写，代码里不行。

# 打包 exe

```powershell
.\tools\build-exe.ps1
```

用系统自带的 `csc.exe` 把脚本当嵌入资源编译成单文件，带 UAC 清单和图标，产物在 `dist\WinFPS.exe`。不需要装任何 SDK，.NET Framework 4.x 就行。加 `-NoElevate` 可以编一个不申请管理员权限的版本，方便调试。
