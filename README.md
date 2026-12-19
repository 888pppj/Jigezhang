# 记个账

基于 [BeeCount 4.1.1](https://github.com/TNT-Likely/BeeCount/tree/4.1.1) 的个人离线衍生版。原作 © 2024-2026 sunxiao (TNT-Likely)。遵循 [BeeCount 软件许可协议](LICENSE-BeeCount.txt)，保留署名、许可和修改版源码公开要求，商业使用须取得授权。

使用独立 Flutter 入口、Drift 数据库与 Android 构建模块。保留上游通用账单字段解析、账单解析接口、月度区间算法，见 lib/upstream。其余界面和离线功能为个人版实现。与上游数据库相互隔离，不能直接替换上游数据库文件。

## 使用

输入「咖啡9元」按回车。识别不确定时打开编辑表单，多笔逐项确认。点击记录编辑或删除，撤销入口在底部。首页切换月份，点击环形图进入统计。我的页面可维护分类规则、导入咔皮 Excel 或 UTF-8 CSV、导出明细与本地备份。备份未加密，请勿上传到公共仓库。卸载前另存 .jgz 完整备份。重复导入按来源行内容与出现次数去重。

## 应用内更新

v1.0.5 起，启动或解锁后每天最多自动检查一次，也可通过「我的 → 检查更新」手动查询。检查会向 GitHub 发送应用版本及常规网络请求信息。忽略只影响对应版本的自动提示。点「立即更新」后下载到应用私有目录，校验 SHA-256、包名、版本与签名，安装前自动生成本地备份。首次按系统提示允许此来源，返回后点「继续安装」。开启应用锁时，先解锁再从「检查更新」继续。请直接覆盖安装，勿卸载。

后续发布使用 v主.次.修订 标签、递增的 versionCode、同一签名及 Jigezhang-v主.次.修订-arm64.apk 文件名。发布前核实 GitHub 附件的 digest 为 sha256，并把新版本设置为 latest。

## 构建

Windows x64，Flutter 3.27.3，JDK 17，Gradle 8.13，Android SDK 36 和 Build Tools 35，Python 3.11+。将 Flutter 和 Gradle 的 bin 目录加入 PATH。设置 ANDROID_HOME、JAVA_HOME、JG_STORE（个人 PKCS12 文件绝对路径，别名 personal）、JG_PASS（从个人密钥库读取，勿提交）。在仓库根目录执行 `python build.py`。使用自有签名无法覆盖其他签名的安装包。

构建脚本按固定 Flutter 引擎版本编译 arm64-v8a AOT，将引擎、资源和 SQLite 随应用打包。AGP 和 Flutter 引擎依赖从 Maven 仓库获取。[SQLite 原生库](https://github.com/simolus3/sqlite3.dart/releases/tag/sqlite3-3.0.0) 由脚本下载并检查 SHA-256。输出位于 android/app/build/outputs/apk/release/。首次构建需联网，网络权限仅用于查询 GitHub Releases 和下载更新，账单和备份不上传。

## 验证

执行 `flutter test` 运行本地合成样本和小屏交互测试。Windows 主机需将 SQLite 的 sqlite3.dll 所在目录加入 PATH。请勿提交个人数据、密钥、私有文件路径或含真实账目的测试输出。
