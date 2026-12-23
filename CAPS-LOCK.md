# Caps Lock

MagHue 的第四个标签提供状态指示、灯效设置和 5 秒试灯。关闭联动后，Caps Lock 恢复显示实际的大写锁定状态。修改指示灯不发送按键，也不修改键盘映射。

此版本内置 Agent Beacon 的事件监听和键盘灯工具，保留 MIT 许可。需要 Apple Silicon 和系统 Ruby。Luma 和 MagHue 共用 ~/Library/Application Support/MagHue/Beacon 下的状态。灯效配置保存在 maghue-caps.json。

全新安装时，将 MagHue.app 放在 /Applications 后运行 bash scripts/caps-service.sh 来注册当前用户的 local.maghue.beacon 服务并接入 Codex。已有此服务时无需重复安装。旧会话若仍使用旧路径，请重新打开 Codex。测试灯效规则可运行 /usr/bin/ruby scripts/test-caps.rb。
