# edgeone-games

个人原创 Web 游戏国内加速合集站聚合仓库，部署在腾讯云 EdgeOne Makers 中国大陆节点（只占 **1 个** EdgeOne 项目配额）。

- 线上地址：<https://games.androidftp.top/>

## 收录游戏

| 路径 | 游戏 | 上游仓库 | 说明 |
| --- | --- | --- | --- |
| `/` | 游戏大厅首页 | 本仓库 `portal/` | 聚合入口 + 同步版本展示 + 独立站游戏跳转 |
| `/last-line/` | 《最后防线》Last Line | [chenxuan520/last-line](https://github.com/chenxuan520/last-line) | 50 人大逃杀 FPS（纯单机模式 `VITE_MULTIPLAYER_ENABLED=false`） |
| `/seedcup/` | SeedCup 炸弹人竞技场 | [chenxuan520/seedcup-web](https://github.com/chenxuan520/seedcup-web) | 2–4 人机器人对战（含 6.5 MB 神经网络模型国内加速） |
| `/culture/` | 《文明：星火纪元》 | [chenxuan520/culture](https://github.com/chenxuan520/culture) | 六边形实时策略 RTS（纯静态） |
| `/gomoku/` | AlphaZero 五子棋 | [gitee: chenxuan520/game-old](https://gitee.com/chenxuan520/game-old) (`gobang-web/frontend`) | 10 档 AI（含 AlphaZero + 128×12 WebGPU 棋圣），模型与推理引擎已切至 `models.androidftp.top/azgomoku` |
| `/snake/` | 贪吃蛇大作战 | [gitee: chenxuan520/game-old](https://gitee.com/chenxuan520/game-old) (`snake/`) | 普通 / 地狱模式 + 技能点系统 + 浏览器端 DAgger 神经网络托管 AI |

## 自动同步机制

GitHub Actions（`.github/workflows/deploy.yml`）每天北京时间 **06:00** 自动检查 3 个上游仓库最新 `HEAD` SHA，并与线上 `https://games.androidftp.top/build-meta.json` 对比：

- **上游无变更**：2 秒内跳过构建，零 EdgeOne 构建额度消耗；
- **任一上游有新提交**（或本仓库 push `main` / 手动触发 `workflow_dispatch`）：自动拉取最新代码构建并部署至 EdgeOne Makers。

## 本地一键构建与发布

```bash
# 复用本机 ~/self/ 现成依赖快速构建（不污染上游仓库）
bash scripts/build.sh --local

# 或模拟 CI 完整从 GitHub 克隆构建
bash scripts/build.sh

# 部署至 EdgeOne Makers 中国大陆可用区
EDGEONE_PAGES_API_REGION=china EDGEONE_PAGES_ZONE_ID=zone-3yllcgojtew2 \
  edgeone makers deploy -n games -a chinese-mainland -e production --json
```
