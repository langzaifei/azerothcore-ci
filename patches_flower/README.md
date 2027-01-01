# Ubuntu 24.04 x86_64 上的 Flower、Playerbots 与祖阿曼再临

在 `main` 上选择 **build-linux** 发布 Ubuntu 24.04 x86_64 正式服，或选择 **build-macos** 发布 Apple Silicon 测试服。两者都包含 Flower、Playerbots 和祖阿曼再临。默认 `all` 应用全部补丁，手动选择 `server-only` 会省略 `patches/` 的优化并发布预发布包。下文的安装命令适用于 Ubuntu。

原门通向 70 级十人普通。80 级团队用门口独立传送门 956880 进入十人英雄，地图 568、难度 2。英雄基础周期 604800 秒，按核心的团队重置日管理。重启保留进度。建议两坦、两至三治疗，装等 264～277。

十人英雄首次开门时会出现 2 名守卫和 8 名野蛮人。开门后，这一波在同一份副本存档中不再刷新。救援倒计时结束、离开副本或重启服务器都不会重开这场伏击。

## 从源码构建

在全新的工作目录以普通用户运行。磁盘和内存不足时减少并发数。

```bash
sudo apt-get update
sudo apt-get install -y git python3 build-essential cmake ninja-build clang-18 ccache \
  libmysqlclient-dev libssl-dev libbz2-dev libreadline-dev libncurses-dev libboost-all-dev zlib1g-dev
mkdir flower-build && cd flower-build
git clone --branch main https://github.com/langzaifei/azerothcore-ci.git ci
JOBS=2 bash ci/scripts/ubuntu-playbot.sh all
cd dist
```

脚本为本次构建解析核心与六个模块的提交，执行与 Actions 相同的补丁、编译及打包脚本。产物在 `dist/`，安装树在 `stage/opt/azerothcore/`。改用 `server-only` 时另建工作目录。若中断在编译阶段，可在含 `src/` 的工作目录执行 `JOBS=2 bash ci/scripts/build-playbot.sh` 续编。打包时还需设置 `CORE_REPO=mod-playerbots/azerothcore-wotlk GITHUB_REPOSITORY=langzaifei/azerothcore-ci PATCH_SET=all` 后运行 `bash ci/scripts/package-playbot.sh stage/opt/azerothcore`，其中 `PATCH_SET` 须与首次选择一致。

## 安装新服

也可以下载同一次构建的压缩包、校验文件和 `BUILD-MANIFEST.txt`，解开 Actions 外层 ZIP 后从这里开始。以下示例仅用于全新目录。旧服请先停服，备份数据库、配置和程序，在独立目录解包对比，保留原有 `.conf` 和游戏数据。

```bash
sha256sum -c azerothcore-linux-x86_64.tar.gz.sha256
grep 'patches_flower/modules/mod-zulaman-reborn.patch' BUILD-MANIFEST.txt
sudo apt-get install -y mysql-server python3 libmysqlclient21 libssl3t64 libbz2-1.0 libreadline8t64 libncurses6 zlib1g libboost-all-dev
sudo mkdir /opt/azerothcore && sudo chown "$USER" /opt/azerothcore
# 确认目录为空并属于运行服务的普通用户后再解包
tar -xzf azerothcore-linux-x86_64.tar.gz -C /opt/azerothcore
cd /opt/azerothcore
bin/authserver --version && bin/worldserver --version
umask 077
for f in etc/*.conf.dist etc/modules/*.conf.dist; do cp -n "$f" "${f%.dist}"; done
```

1. 准备 MySQL 8.0。通过 `sudo mysql` 建立四个空库 `acore_auth`、`acore_world`、`acore_characters`、`acore_playerbots`，字符集 `utf8mb4`。为本地服务账号设置独立密码，授予这四个库的建表、读写和更新权限。可对每个库分别授予库级 `ALL PRIVILEGES`。再临安装需要建存储过程的权限。不要把数据库密码放进 Git。
2. 配置 `etc/authserver.conf` 和 `etc/worldserver.conf` 中的 `LoginDatabaseInfo`，以及后者的 `WorldDatabaseInfo`、`CharacterDatabaseInfo`。在 `etc/modules/playerbots.conf` 设置 `PlayerbotsDatabaseInfo`。两端的 `SourceDirectory` 均应指向 `/opt/azerothcore/sql-source`。用自己的 3.3.5a 12340 数据准备 `dbc`、`maps`、`vmaps`、`mmaps` 等目录，设置 `DataDir` 指向其父目录。确认 `etc/modules/zulaman_reborn.conf` 中 `ZulAmanReborn.Enable = 1`。
3. 世界库更新沿用 AzerothCore 的 `DatabaseLoader`。全新安装保留 `Updates.EnableDatabases = 7`。已有基础库需要启用世界库位 `4`，仅更新世界库时可设为 `4`。确认 `mysql` 在执行路径中，或把 `MySQLExecutable` 设成客户端绝对路径。该开关也会执行其他待处理的世界库更新。
4. 在 `/opt/azerothcore/bin` 下分两个终端依次执行 `./authserver`、`./worldserver`。核心完成基础库更新后，自动扫描 `sql-source/modules/mod-zulaman-reborn/data/sql/db-world/`。成功后会在 `acore_world.updates` 记录文件名、校验值和 `MODULE` 状态。下列命令只用于核对安装结果。

```bash
mysql -u acore -p acore_world -e "SELECT name,state,timestamp FROM updates WHERE name LIKE '%zulaman%.sql';"
mysql -u acore -p acore_world -e 'SELECT ID,MapID,Difficulty,MaxPlayers,RaidDuration FROM mapdifficulty_dbc WHERE MapID=568; SELECT kind,COUNT(*) FROM za25_registry GROUP BY kind;'
```

预期英雄记录为 `9568 / 568 / 2 / 10 / 604800`，登记中有 36 件装备、45 种难度模板、一个传送门和一条 `kidnapper` 记录。检查启动日志 `ZA25: enabled=`。新服在 World 控制台用 `account create` 创建自己的账号。跨机器登录还要配置 `acore_auth.realmlist` 的地址及相应网络访问。测试原门、英雄传送门和在副本内重新登录，重启后核对进度。

10H 埃基尔松每分钟第 11、41 秒尝试召唤阿曼尼劫持者（`956882`），抓起一名非坦克玩家。劫持者每 2 秒对人质造成 4,850 点基础自然伤害，不叠加首领法术伤害倍率。击杀劫持者、满 10 秒、暴雨预警或战斗结束都会释放人质。`ZA10 kidnapper` 日志记录抓取和释放原因。劫持者使用已有雄鹰模型和载具座位，原先的俯冲雄鹰仍然保留。

## 旧服与客户端

启用前备份世界库和角色库。`ZulAmanReborn.Enable = 0` 跳过该模块的 SQL 并保留已安装数据。设为 `1` 后重启 World，核心会执行尚未应用的更新。首次安装需要建登记表、临时表和创建、执行、删除存储过程的权限。数据库冲突会回滚游戏数据并按核心规则中止启动，修复冲突后重试。不要使用 `--dry-run` 测试在线数据库。后续改动按日期新增唯一文件名，避免修改已经发布的 SQL。

首次接入更新器时会校验已有十人英雄数据，并处理旧引路人和 264/271 装备。旧版 25 人难度迁移还会同步原存档与重置时间，只适用于同一 MySQL 实例中的 `acore_world` 和 `acore_characters`，世界库用户需能读写对应存档。自定义库名的旧 25 人传送门版本请先停服，核对并调整 `sql/mod-zulaman-reborn/upgrade_10h.sql` 的角色库名后离线迁移。`uninstall.sql` 仅供关闭模块并停服后明确卸载，默认保留装备。两个维护脚本均不在自动扫描目录内。

客户端须使用匹配的再临补丁，包含十人英雄难度、遭遇和 36 件物品。服务端包不含客户端文件。已有配套 MPQ 时无需重新生成。自行准备时，可从自有客户端提取 `MapDifficulty.dbc` 和 `DungeonEncounter.dbc` 到同一输入目录，用以下命令输出到尚不存在的新目录，再将两表放回客户端补丁的 `DBFilesClient/`。工具保持同地图记录相邻，避免角色在副本内重登崩溃。它只处理这两表，不生成物品表或 MPQ。保留原有配套 `Item.dbc`，勿覆盖其他自定义记录。服务端采用 SQL 注册难度。

```bash
python3 /opt/azerothcore/sql/mod-zulaman-reborn/client_dbc.py ./input-dbc ./output-dbc
```

## 补丁加载顺序

`all` 先在各自的仓库应用 `patches/` 和 `patches/module/` 的优化。`server-only` 跳过这些优化。两种模式都按以下顺序加载再临相关文件，哈希分别写入 `BUILD-MANIFEST.txt`。

| 顺序 | 相对 `patches_flower/` 的路径 | 应用位置和作用 |
|---|---|---|
| 0049 | `0049-playbot-server.patch` | 核心仓库，原有 Flower 服务端定制 |
| 0050 | `0050-azerothcore-zulaman-reborn.patch` | 核心仓库，SmartAI 英雄事件、骑兵坐骑、双坦横扫、军刀猛击和模块 SQL 开关 |
| 0051 | `0051-zulaman-reborn-scripts.patch` | 核心仓库，祖阿曼六王、实例、路线、救援和灭团重开，共 8 个文件 |
| 0052 | `0052-playerbots-zulaman-reborn.patch` | `modules/mod-playerbots` 仓库，站位、避让、治疗、驱散和集火劫持者，共 5 个文件 |
| 模块安装 | `modules/mod-zulaman-reborn.patch` | 新建 `modules/mod-zulaman-reborn/`，只安装模块源文件、配置模板、SQL、客户端表工具和 CMake 文件 |

`patches_flower/` 根目录按四位数字编号。`apply-playbot.sh` 将核心补丁按文件名应用到核心仓库，跳过 `NNNN-playerbots-*.patch`。`checkout-playbot-modules.sh` 下载机器人模块，先处理已有优化，再把根目录的 `NNNN-playerbots-*.patch` 按编号应用到 `mod-playerbots` 仓库。每份补丁只记录一次哈希。

`patches_flower/modules/` 统一存放以模块名命名的补丁。已有远程模块在各自仓库中打补丁。`mod-zulaman-reborn.patch` 直接创建独立模块，无需额外的远程仓库。核心尚使用坐标接口且 ALE 已使用单参数接口时，额外加载 `compat/mod-ale-summon.patch`。

所有修改都在新的构建副本进行。模块 CMake 仅提供头文件路径和机器人编译选项，不再包含或二次应用补丁。更新时请修改对应编号文件，勿将 `.patch` 文件嵌入模块补丁。重新构建请使用新的工作目录，避免在已打补丁的源码上重复应用。
