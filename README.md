# Cleaner for Xcode

本机自用版本，基于 [waylybaye/XcodeCleaner-SwiftUI](https://github.com/waylybaye/XcodeCleaner-SwiftUI/tree/74e0308c4d004959d2c0b001a6075ef345ecc1a3) 的 26.7.0（46）修改。保留原作者版权及下方许可。应用在沙盒内离线工作，使用独立标识符 local.cleaner.XcodeCleaner。

在项目根目录运行 `./build.sh`，自动构建 Release、验证签名、安装到 `~/Applications/Cleaner for Xcode.app` 并打开。更新时会先退出正在运行的本机版本，原版 Cleaner for Xcode 不受影响。

打开 Cleaner4Xcode.xcodeproj，选择 Cleaner for Xcode，按 ⌘R。首次扫描在系统选择器中授权 ~/Library/Developer。⌘1 返回欢迎页，⌘2 至 ⌘7 切换分类。⌘F 在当前分类搜索，空格分隔多个关键词，Esc 清空。每个分类独立保存查询，重新扫描后重置。Archives 按日期分组，每个 .xcarchive 单独列出。鼠标悬停可查看完整路径。点击垃圾桶立即将该项移到废纸篓，无需确认。

勾选多行或点击「全选结果」，核对底栏的数量和大小后点击「移到废纸篓」。批量操作只处理当前搜索结果内勾选的项目，无需再次确认。切换分类或修改搜索词会清空勾选。

运行临时目录测试

```sh
mkdir -p build
swiftc Cleaner4Xcode/Utils/*.swift Tests/main.swift -o build/check && build/check
```

## LICENSE

You are permitted to use this
source code, with or without modification, in source or binary form, on
your devices however you see fit.  You are not permitted to redistribute
binaries of this source code, with or without modification.  In other
words, you cannot put this application or any application derived from
it, on the Apple App Store, Cydia, or any other binary-only distribution
channel.


你可以任意修改、使用该源代码，也可以用于商业目的。但不能将此应用或者修改的应用的二进制文件上传到 App Store 或者通过其它分发渠道（包括但不限于网站、网盘、聊天软件）分享二进制文件。
