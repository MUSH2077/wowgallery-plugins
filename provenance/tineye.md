# TinEye 0.1.2 · 源码来源

0.1.2 在发送请求前拒绝包含空白或控制字符的个人密钥，不改写用户输入。首次提交与用户确认的翻页提交使用同一检查。域名、权限与请求格式保持不变。

使用用户自己的 API 密钥和 REST 搜索接口，按偏移量翻页时会再次提交图片。

参考了[官方 Python 客户端](https://github.com/TinEye/pytineye/blob/0d88c94b61257d8382637151080689cbd7924ace/pytineye/api.py) 和 [鉴权文档](https://help.tineye.com/article/278-transitioning-authentication-methods)。Python 客户端采用 [MIT 许可](https://github.com/TinEye/pytineye/blob/0d88c94b61257d8382637151080689cbd7924ace/LICENSE)。Dart 只对照字段、分页与鉴权协议，未引入上游库或付费账号。

分发前应核对账号适用条件、付费额度及重投告知。官方沙箱和生产验证应分开记录。当前为待验证服务。

源码许可与服务使用范围分别适用。参见 [NOTICE](../NOTICE)。
