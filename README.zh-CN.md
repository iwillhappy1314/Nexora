# Nexora 简体中文版

本分支为 Nexora v1.2.0 添加简体中文界面，保留原作者信息。

## 构建

```sh
python3 build.py
```

构建所需的 `luci-app-nexora/root` 从上游仓库现有的
`packages/luci-app-nexora_1.2.0-1_all.ipk` 恢复，保留文件权限。
原始安装包 blob SHA：`faac075c34a470d6912fc793924139804991a84f`。
修改范围为七个 LuCI 页面，另新增独立中文词典模块。后端服务与配置保持原包内容。

构建后将 `packages/` 中的安装包上传到路由器，按照实际包管理器安装：

```sh
# opkg 系统
opkg install /tmp/luci-app-nexora_1.2.0-1_all.ipk

# apk 系统（沿用上游构建格式，尚未进行设备验证）
apk add --allow-untrusted /tmp/luci-app-nexora-1.2.0-r1.apk
```

已安装同版本时，需要使用包管理器的重新安装选项。
已有安装包不会因修改源码自动获得中文，必须重新构建。
上游 install.sh 在线安装仍下载上游英文包，请勿用它安装此中文分支。

## 语言切换

在 LuCI 的“系统 → 系统 → 语言和界面”选择简体中文，保存后刷新页面。
中文模块读取 LuCI 页面语言，简体中文显示中文，其他语言交给 LuCI 原生翻译函数。
不修改全局翻译函数，不强制改变其他插件的语言。

## 验证

```sh
node tests/i18n.cjs
```

检查翻译覆盖率、格式占位符和所有页面的 JavaScript 语法。
本地构建与静态检查不能代替路由器上的实际安装和页面验证。
