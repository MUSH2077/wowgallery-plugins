# Yandex 0.1.2 · 源码来源

0.1.2 在发送请求前拒绝包含空白或控制字符的个人密钥，不改写用户输入。首次上传与使用结果 ID 续页使用同一检查。域名、权限与请求格式保持不变。

使用用户自己的云项目和凭据。首次传图，后续以结果 ID 和页码请求。

参考了[官方接口定义](https://github.com/yandex-cloud/cloudapi/blob/71c75c48fc70563bef881d3df7c86f624c00ac5c/yandex/cloud/searchapi/v2/img_search_service.proto) 与 [官方 SDK 续页行为](https://github.com/yandex-cloud/yandex-ai-studio-sdk/blob/56fc475c99d92190c112caf8e805c8edcdb999d1/src/yandex_ai_studio_sdk/_search_api/by_image/result.py)。对照材料分别使用 MIT 和 Apache-2.0。此处通过宿主桥接独立实现 JSON 请求，无生成的协议绑定、Python SDK 或项目凭据。

开通条件、地区、过滤设置、结果展示、费用和授权测试项目须在分发前确认。当前为待验证服务。

源码许可与服务使用范围分别适用。参见 [NOTICE](../NOTICE)。
