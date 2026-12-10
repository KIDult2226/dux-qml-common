# 本地改动说明（KIDult2226/dux-qml-common）

上游：`duxlabs-dev/dux-qml-common`  
工作分支：`pr/touch-scroll`（`2d14b9c`）  
PR：<https://github.com/duxlabs-dev/dux-qml-common/pull/81>  
完整汇总：<https://github.com/KIDult2226/desktop-env-forks>

## 目标

给共享 FileBrowser 一套触摸与鼠标/键盘一致的选择模型。

## 已实现

PR #81（6 个提交）：

- 触摸单击选中、双击打开、长按菜单并进入多选；再点按 Ctrl 语义 toggle。
- 空白背景长按打开背景菜单，点按清空选择；拖拽只滚动不选中。
- 行点击重新走 `StateLayer` 的 `mouse.modifiers`；`Qt.keyboardModifiers()` 在 QML 中不存在，之前每次点击都会抛错。
- 背景 band-select MouseArea 保持在 delegate 之上，但行内容按压透传；触摸合成按压被拒绝。
- `DListView`/`DGridView` 移除 `pressDelay`，修复“点第 N 行选中第 N-1 行”。
- review 修复（`2d14b9c`）：
  - grid 视图补上 `touchSelection`，长按多选在网格模式生效。
  - `StateLayer` 忽略触摸合成的鼠标点击，触摸只由 `TapHandler` 处理，消除一次点击 toggle 两次。
  - 长按后的释放用 `longPressConsumed` 吞掉；`onLongPressed` 改用 handler 的 `point`。

## 验证

- `node tests/run.mjs`：4/4。
- `node --test tests/*.test.mjs`：60/60。
- dux-files QML fixture 套件：`python3 quickshell/tests/run-qml.py`，logic + 18 个 shell fixture 全 PASS（含 `interactions`）。
- `qmllint` 6.12.1 检查两个改动文件：无新增诊断；`qs.DCommon.*` 在 shell dist 外无法解析属既有告警。

## TODO

- 合并后把 dux-files/dux-shell 的 submodule 升到上游提交。
- 为 grid 长按多选和长按释放补 fixture。
- 检查触摸双指/三指手势与 Flickable 的交互是否有回归。

## 复现

```bash
git clone -b pr/touch-scroll https://github.com/KIDult2226/dux-qml-common.git
```
