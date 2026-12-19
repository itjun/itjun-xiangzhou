# 祥周镇：右江河谷

[游戏说明](godot/README.md)　[地图和室内设计](docs/design/apple-town-v3/index.html)

Godot 4.8 制作的 B 斜俯视 2D 打僵尸游戏。从南坡果园出发，在十二个街区和十八栋房屋间寻找补给。拿到钥匙后，自选顺序点亮三座电站，去乐园合上总开关，再到车站打败首领，坐上末班车。

按 **H** 随时翻开「怎么玩」。跟着金色精灵走，听不清时按 **R** 重听。按住 **J** 攻击，**方向键加空格** 闪避，**K** 先瞄准再释放。升级、点亮电站和开宝箱都会暂停战斗，慢慢挑一张卡，用 **1、2、3** 选择。按 **M** 改选目标，找不到路时在地图按 **J** 回到主线。

地图上的金星标着还没打开的宝箱。靠近发光的红漆宝箱，按 **E** 从三张卡里挑一张。竹箱装的是绷带、工具等物资。领过的箱子会一直敞开，金光消失，出门再回来也不会重复发放。

本游戏独立运行，存档放在自己的 `itjun/Xiangzhou` 目录，不读取也不迁移旧游戏和家庭存档。

## 打包与启动

安装 Python 3、Godot 4.8 和对应版本的导出模板后，在项目根目录运行：

```sh
python build.py             # 只打包本机版，安装并启动
python build.py --test      # 先跑游戏测试，再打包、安装和启动
python build.py --no-launch # 只打包和安装
python build.py --test-only # 只测试，不打包，不关游戏
```

脚本自动识别 macOS、Windows 或 Linux 及本机芯片，只在 `release/valley/` 生成当前系统的一份包，然后安装并启动。重复运行会先校验新包，再只关闭并替换已安装的《祥周镇》。启动默认全屏，按 F 切换窗口。引擎路径和安装位置见[打包说明](godot/README.md#开发与打包)。

打包脚本自身的测试：`python -m unittest tests.test_build`。

## 开源许可

游戏是开源的。代码和原创美术、音效、配音按 [MIT 许可证](LICENSE) 发布，可以自由使用、修改和分发。字体来自霞鹜文楷，按 SIL OFL 1.1 授权，见 [public/fonts/OFL.txt](public/fonts/OFL.txt) 和 [godot/art/OFL.txt](godot/art/OFL.txt)。Godot 引擎及其组件的许可见 [godot/art/GODOT.txt](godot/art/GODOT.txt)。
