# 本地改动说明（KIDult2226/dux-qml-common）

上游：`duxlabs-dev/dux-qml-common`
工作分支：`main`，rebase 在 `upstream/master` `bf6906c`（2026-12-25）
原 PR：<https://github.com/duxlabs-dev/dux-qml-common/pull/81>（`pr/touch-scroll` `2d14b9c`，保持原历史）

## 目标

给共享 FileBrowser 一套触摸与鼠标/键盘一致的选择模型，供 Dux Files 与 Dux Shell 复用。

## 当前 `main` 改动要点

- 触摸单击选中、双击打开、长按菜单并进入多选；再点按 Ctrl 语义 toggle。
- 空白背景长按打开背景菜单，点按清空选择；拖拽只滚动不选中。
- 行点击重新走 `StateLayer` 的 `mouse.modifiers`；背景 band-select MouseArea 保持在 delegate 之上但行内容按压透传。
- `DListView`/`DGridView` 移除 `pressDelay`，修复“点第 N 行选中第 N-1 行”。
- grid 视图补上 `touchSelection`；`StateLayer` 忽略触摸合成的鼠标点击；长按释放吞掉误触。
- 长按拖拽 ghost、双指菜单、Flickable 滚动/选择仲裁，以及设置侧栏旧 ripple 取消。
- `FileSortButton` 排序下拉改为首次打开时才实例化 `DDropdown`，并用 QML 类型转换让 Qt 6.12 `qmllint` 无缺属性告警。

## 验证

- x86_64 主机：`node tests/run.mjs`、`node --test tests/*.test.mjs`（56/56 PASS）；Dux Files 的 `python3 quickshell/tests/run-qml.py` 含 `interactions`、`touch-*` 全 PASS。
- Y900 aarch64 运行相同 QML shell fixture 26/26 PASS（通过安装到板端的 `dfiles qs` 运行）。
- `qmllint`：使用 `/usr/lib/qt6/bin/qmllint`（6.12.1）或 Dux Files 的 `make lint-qml`；`/usr/bin/qmllint` 是 Qt 5 5.15，不能用于 Qt 6 检查。`FileSortButton.qml` 新增代码无诊断（`FileBrowserMetrics.*` 缺失属在 shell 外检查宿主样式单例的既有告警）。

## 构建/发布规则

- Y900 不编译；由 `desktop-env-forks` GitHub-hosted Actions 构建双架构包，平板只安装预编译 `.pkg.tar.zst`。
- 不修改/强推 `pr/touch-scroll`。
