# PK-WITH-U 开发者文档

> 最近一次更新：由yxc更新于 2026 年 5 月 23 日
## 待办

1.完成游戏结束相关系统（目前计划是分别为各个玩家展示他们的1-16周的满足度变化曲线，展示满足度排行...）

2.添加更多游戏和事件

3.提供玩家查看卡牌详细效果的功能

4.增加从随机卡牌中3选1的效果

5. can_play 要返回不能打牌的原因

6. 把设施、游戏、教程、状态的面板弄到 HUD 里面，而且还要加事件发生的面板

7. 添加每回合开始和卡牌生效的过场动画

## 依赖插件

- [Simple-Cards](https://github.com/twdoor/simple-cards-v-2)
- [YARD](https://github.com/elliotfontaine/yard-godot)

根据上述插件仓库中 README 的说明，将对应文件安装到 addons/ 下，并进行配置

## 多实例调试

- 在 Debug > Customize Run Instances.. 中启用多实例调试
- 设置实例数目，比如 1+2，1 服务端，2 客户端
- 点击运行当前项目会启动多个实例，点击创建服务端会进入服务端模式

## 代码风格

1. **节点引用**：用 `@export` 后在编辑器绑定，少用 `$` 或 `%`。
```gdscript
@export var anim: AnimationPlayer  # ✓
# onready var anim = $Anim         # ✗
```
2. **信号连接**：UI 信号在编辑器连接，少用 `connect()`/`disconnect()`
3. **RPC 声明**：`mode`、`sync`、`reliable` 必须写全。
```gdscript
@rpc("authority", "call_local", "reliable")
func do_something():
	pass
```
4. **命名规范**：
- 信号处理：`_on_<对象>_<信号>`
- 公开方法：无前缀，snake_case
- 私有方法：下划线开头，snake_case
5. **代码结构**：
- `@export` 导出变量、内部变量
- `_ready`
- 信号处理函数
- 公开方法、RPC 方法、私有方法
- 特殊方法（使用 region 标识）
7. **注释**：减少冗余，尽量靠命名自说明

## 分支约定

1. 以 `dev` 为主开发分支，原来的 `main` 分支用于存放文档和编译后的代码
2. 不允许对其他人的分支进行改动
3. 所有人的分支命名需要包含自身的姓名，让人清楚这是谁拥有
