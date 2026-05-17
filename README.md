# Fake Commit

## Overview
将包含此 commit 的仓库推送到 GitHub 后，由于时间戳的回溯，你的 GitHub 个人主页的 Contribution Graph最右侧将解锁一个隐藏的 `1970` 年份选项卡。


## Dependencies
运行此注入器前，需确保环境已安装以下依赖：
- `git`
- `ghc` / runghc


## Execution Modes
本脚本包含两种不同的注入策略，以适应全新仓库或已有的生产环境仓库。

### Payload
生成一个带有伪造系统特征码的 `.dat` 数据块。适合新建的空白实验仓库。
```bash
runghc epoch_injector.hs payload
```
特征：
- target: `epoch_blob.dat`
- payload: 54 bytes (kernel.time.override string)
- log_msg: `core: inject epoch anchor at genesis`

### Keep
生成一个体积为 0 bytes 的隐形配置文件。适合在已有项目中安静地留下 1970 年的痕迹，不产生垃圾代码。
```bash
runghc epoch_injector.hs keep
```
**特征：**
- target: `.gitkeep`
- payload: 0 bytes (empty)
- log_msg: `chore: track directory via 1970 phantom keep`


## Upload
为保证宿主仓库的安全，`epoch_injector` **不会**自动发起网络请求。
当脚本运行完毕且 `audit` 验证通过后，请手动执行以下命令，将时空锚点同步至远端：

```bash
git push origin main
```
*(注：若你的默认主分支为 master，请替换为 `git push origin master`)*


## Mechanism Disclosure
**它是如何工作的？**
Git 的底层逻辑将提交人的元数据（Author / Committer）与时间戳分离。脚本利用了 `GIT_AUTHOR_DATE` 和 `GIT_COMMITTER_DATE` 这两个隐藏的环境变量，在唤醒 `git commit` 子进程的瞬间完成了时间戳的覆盖操作。

