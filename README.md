# EGO1 数字华容道

在 EGO1 开发板上运行的 3×3 数字华容道。棋盘、移动判定和步数统计在 FPGA 中处理，电脑可通过 USB 串口和浏览器控制棋局。

## 构建与烧录

在 Linux 上安装带 Artix-7 支持的 Vivado（项目使用 2025.2）、GNU Make 和 Python 3.10+。将下面的路径改为本机 Vivado 目录，然后在项目根目录运行：

```bash
export VIVADO_ROOT=/opt/amd/2025.2/Vivado
make sim
make build
```

连接 EGO1 的 USB 线，在另一终端启动 Vivado 的 `hw_server`，然后运行 `make program` 将 `output/puzzle.bit` 加载到板上。断电后需重新加载。

## 试玩

- 板上用 S6 复位，用四个输入拨码逐个输入 `123456708`，每个数字按 S0 确认。再输入 8 并按 S0，即可通关。
- 电脑端运行 `make gui`，打开 http://127.0.0.1:8765 ，选择开发板串口 B 并连接。方向键移动空格，Z 撤回，H 切换提示与统计，R 开新局。
- 安装 Node.js 后，运行 `make check-gui` 可检查前端语法并执行 Python 测试。
