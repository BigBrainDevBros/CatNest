# 把编译好的 CatNest.exe 和它需要的 Swift 运行库放进一个文件夹，再打成 zip。
# 朋友解压以后双击 CatNest.exe 就能用，不用装 Swift。
$ErrorActionPreference = "Stop"
$out = "build/CatNest"
New-Item -ItemType Directory -Force -Path $out | Out-Null
Copy-Item ".build/release/CatNest.exe" $out

# Swift 运行库（swiftCore.dll、Foundation.dll……）：在 PATH 里找包含 swiftCore.dll 的那个文件夹
$runtime = $env:Path -split ";" | Where-Object { $_ -and (Test-Path (Join-Path $_ "swiftCore.dll")) } | Select-Object -First 1
if (-not $runtime) { throw "找不到 Swift 运行库（swiftCore.dll）" }
Write-Host "Swift 运行库：$runtime"
Copy-Item (Join-Path $runtime "*.dll") $out

# 微软 C++ 运行库：大部分电脑都有，带上以防万一
foreach ($dll in "vcruntime140.dll", "vcruntime140_1.dll", "msvcp140.dll") {
    $p = Join-Path $env:SystemRoot "System32/$dll"
    if (Test-Path $p) { Copy-Item $p $out }
}

Copy-Item "license" $out -ErrorAction SilentlyContinue
@"
CatNest for Windows

双击 CatNest.exe 打开。猫会出现在任务栏上面；右下角托盘里的猫爪图标是菜单。
第一次打开时 Windows 可能提示"Windows 已保护你的电脑"：点"更多信息" → "仍要运行"。
存档在 %APPDATA%\CatNest 里。

Double-click CatNest.exe. The cat lives on top of your taskbar; the paw icon in the tray is the menu.
If Windows SmartScreen warns you, click "More info" -> "Run anyway".
"@ | Out-File -Encoding utf8 (Join-Path $out "README.txt")

Compress-Archive -Path "$out/*" -DestinationPath "build/CatNest-windows.zip" -Force
Get-ChildItem $out | Format-Table Name, Length
